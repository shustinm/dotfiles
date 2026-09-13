#!/bin/bash
# Sync fullscreen cues: JankyBorders active color + SketchyBar workspace chip.
# Queried via %{window-is-fullscreen} (AeroSpace fullscreen, not macOS native).
set -uo pipefail

aero=/opt/homebrew/bin/aerospace
borders=/opt/homebrew/bin/borders
sketchybar=/opt/homebrew/bin/sketchybar

normal_active=0xffe1e3e4
fullscreen_active=0xffe7c664

fs="$("$aero" list-windows --focused --format '%{window-is-fullscreen}' 2>/dev/null | head -1 | tr -d '[:space:]')"
if [[ "$fs" == "true" ]]; then
  "$borders" active_color="$fullscreen_active" 2>/dev/null || true
else
  fs=false
  "$borders" active_color="$normal_active" 2>/dev/null || true
fi

"$sketchybar" --trigger aerospace_fullscreen_change IS_FULLSCREEN="$fs" 2>/dev/null || true
