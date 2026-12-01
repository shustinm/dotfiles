#!/bin/bash
# Sync fullscreen cues: JankyBorders active color + SketchyBar workspace chip.
# Queried via %{window-is-fullscreen} (AeroSpace fullscreen, not macOS native).
# Do not invoke `borders` unless it is already running: that binary starts
# the daemon, which brought the ring back after the native-look trial
# commented it out of after-startup-command.
set -uo pipefail

aero=/opt/homebrew/bin/aerospace
borders=/opt/homebrew/bin/borders
sketchybar=/opt/homebrew/bin/sketchybar

normal_active=0xffe1e3e4
fullscreen_active=0xffe7c664

fs="$("$aero" list-windows --focused --format '%{window-is-fullscreen}' 2>/dev/null | head -1 | tr -d '[:space:]')"
if [[ "$fs" != "true" ]]; then
  fs=false
fi

if pgrep -qx borders; then
  if [[ "$fs" == "true" ]]; then
    "$borders" active_color="$fullscreen_active" 2>/dev/null || true
  else
    "$borders" active_color="$normal_active" 2>/dev/null || true
  fi
fi

"$sketchybar" --trigger aerospace_fullscreen_change IS_FULLSCREEN="$fs" 2>/dev/null || true
