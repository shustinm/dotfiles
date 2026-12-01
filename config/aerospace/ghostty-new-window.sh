#!/bin/bash
# alt-enter: a real extra Ghostty window, not a native tab.
# on-window-detected floats every Ghostty AXWindow so cmd+t never
# takes a tile; this creates the window then tiles it.
set -euo pipefail
AS=/opt/homebrew/bin/aerospace
osascript -e 'tell application "Ghostty" to new window' >/dev/null
for _ in 1 2 3 4 5 6 7 8; do
  id="" bundle=""
  read -r id bundle < <(
    "$AS" list-windows --focused --format '%{window-id} %{app-bundle-id}' 2>/dev/null || true
  ) || true
  if [ "${bundle:-}" = "com.mitchellh.ghostty" ] && [ -n "$id" ]; then
    "$AS" layout tiling --window-id "$id" >/dev/null || true
    exit 0
  fi
  sleep 0.08
done
