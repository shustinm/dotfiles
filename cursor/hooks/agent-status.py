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
        if not path.is_file():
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
    return sum(1 for path in STATE_DIR.iterdir() if path.is_file())


def main() -> None:
    event = ""
    try:
        payload = json.loads(sys.stdin.read() or "{}")
    except Exception:
        respond("")
        return

    event = payload.get("hook_event_name") or ""
    if payload.get("parent_conversation_id"):
        respond(event)
        return

    conv = payload.get("conversation_id") or payload.get("session_id") or ""
    if event not in RUNNING_EVENTS and event not in READY_EVENTS:
        respond(event)
        return

    try:
        STATE_DIR.mkdir(parents=True, exist_ok=True)
        marker = STATE_DIR / safe_key(conv)
        before = running_count()
        expire_stale_markers()
        if event in RUNNING_EVENTS:
            marker.touch()
        else:
            marker.unlink(missing_ok=True)
            session_id = payload.get("session_id")
            if session_id:
                extra = STATE_DIR / safe_key(session_id)
                if extra != marker:
                    extra.unlink(missing_ok=True)
        after = running_count()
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
