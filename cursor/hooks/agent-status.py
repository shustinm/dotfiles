#!/usr/bin/python3
"""Map Cursor IDE agent hooks to a SketchyBar item. Fail-open, never block."""
from __future__ import annotations

import json
import os
import subprocess
import sys
import time
from pathlib import Path

RUNNING_EVENTS = {
    "beforeSubmitPrompt",
    "preToolUse",
    "afterAgentThought",
}
READY_EVENTS = {"stop", "sessionEnd"}
STATE_DIR = Path.home() / ".cache" / "cursor-agent-status"
HOLD_FILE = STATE_DIR / ".hold"
# Keep "running" briefly after stop so the bar does not flicker between tools.
MIN_READY_DELAY_SECS = 3
# Drop markers with no running-event activity (missed stop/sessionEnd).
MARKER_TTL_SECS = 15 * 60
SKETCHYBAR = (
    "/opt/homebrew/bin/sketchybar"
    if os.path.isfile("/opt/homebrew/bin/sketchybar")
    else "/usr/local/bin/sketchybar"
)


def respond(event: str) -> None:
    if event == "beforeSubmitPrompt":
        sys.stdout.write('{"continue": true}\n')
    else:
        sys.stdout.write("{}\n")
    sys.stdout.flush()


def safe_key(value: str) -> str:
    cleaned = "".join(c if c.isalnum() or c in "-_." else "_" for c in value)
    return (cleaned or "anon")[:80]


def trigger(status: str, count: int) -> None:
    if not os.path.isfile(SKETCHYBAR):
        return
    subprocess.Popen(
        [
            SKETCHYBAR,
            "--trigger",
            "cursor_agent",
            f"STATUS={status}",
            f"COUNT={count}",
        ],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )


def expire_stale_markers() -> int:
    """Remove markers not touched within MARKER_TTL_SECS. Returns removed count."""
    if not STATE_DIR.is_dir():
        return 0
    now = time.time()
    removed = 0
    for path in list(STATE_DIR.iterdir()):
        if not path.is_file() or path.name.startswith("."):
            continue
        try:
            if now - path.stat().st_mtime > MARKER_TTL_SECS:
                path.unlink(missing_ok=True)
                removed += 1
        except OSError:
            continue
    return removed


def running_count() -> int:
    if not STATE_DIR.is_dir():
        return 0
    return sum(
        1
        for path in STATE_DIR.iterdir()
        if path.is_file() and not path.name.startswith(".")
    )


def hold_active() -> bool:
    try:
        until = float(HOLD_FILE.read_text().strip())
    except (OSError, ValueError):
        return False
    if time.time() >= until:
        HOLD_FILE.unlink(missing_ok=True)
        return False
    return True


def set_hold() -> None:
    until = time.time() + MIN_READY_DELAY_SECS
    try:
        until = max(until, float(HOLD_FILE.read_text().strip()))
    except (OSError, ValueError):
        pass
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    HOLD_FILE.write_text(f"{until}\n")


def display_count() -> int:
    n = running_count()
    if n > 0:
        return n
    return 1 if hold_active() else 0


def is_subagent(payload: dict) -> bool:
    # Documented field; also present on parent-context subagentStart/Stop (often
    # equal to conversation_id — still means "this event is not a user chat").
    if payload.get("parent_conversation_id"):
        return True
    for key in ("transcript_path", "agent_transcript_path"):
        path = payload.get(key) or ""
        if "/subagents/" in str(path):
            return True
    return False


def drop_subagent_markers() -> None:
    """Remove markers that match a Task-subagent transcript.

    Child preToolUse/afterAgentThought omit parent_conversation_id (Cursor bug),
    so a leftover file is identified by .../subagents/<id>.jsonl instead.
    """
    if not STATE_DIR.is_dir():
        return
    projects = Path.home() / ".cursor" / "projects"
    if not projects.is_dir():
        return
    for marker in list(STATE_DIR.iterdir()):
        if not marker.is_file():
            continue
        pattern = f"*/agent-transcripts/*/subagents/{marker.name}.jsonl"
        try:
            if next(projects.glob(pattern), None) is not None:
                marker.unlink(missing_ok=True)
        except OSError:
            continue


def main() -> None:
    event = ""
    try:
        payload = json.loads(sys.stdin.read() or "{}")
    except Exception:
        respond("")
        return

    event = payload.get("hook_event_name") or ""
    if is_subagent(payload):
        respond(event)
        return

    conv = payload.get("conversation_id") or payload.get("session_id") or ""
    if event not in RUNNING_EVENTS and event not in READY_EVENTS:
        respond(event)
        return

    try:
        STATE_DIR.mkdir(parents=True, exist_ok=True)
        marker = STATE_DIR / safe_key(conv)
        before = display_count()
        expire_stale_markers()
        drop_subagent_markers()
        if event == "beforeSubmitPrompt":
            # User-submitted chats only. Task subagents never fire this, so they
            # never get a marker — their stop/subagentStop also never clears one.
            marker.touch()
        elif event in RUNNING_EVENTS:
            HOLD_FILE.unlink(missing_ok=True)
            if marker.is_file():
                marker.touch()
        else:
            marker.unlink(missing_ok=True)
            session_id = payload.get("session_id")
            if session_id:
                extra = STATE_DIR / safe_key(session_id)
                if extra != marker:
                    extra.unlink(missing_ok=True)
            if running_count() == 0:
                set_hold()
        after = display_count()
        status = "running" if after > 0 else "ready"
        if status != ("running" if before > 0 else "ready") or after != before:
            trigger(status, after)
    except Exception:
        pass

    respond(event)


if __name__ == "__main__":
    try:
        main()
    except Exception:
        respond("")
        sys.exit(0)
