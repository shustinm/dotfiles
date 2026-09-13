#!/bin/bash
# Little Arc shares Arc's bundle ID. AXIdentifier is the discriminator
# (title becomes the page name after load).
# https://github.com/Hammerspoon/hammerspoon/issues/3535
# exec-and-forget is async: the window is already inserted as a tile before
# this runs, so layout floating keeps the tile size. Resize back to a popup.
set -uo pipefail

id="${AEROSPACE_WINDOW_ID:?}"
aero=/opt/homebrew/bin/aerospace
log=/tmp/aerospace-arc-window.log

ident=""
title=""
for _ in 1 2 3 4 5 6 7 8; do
  title="$("$aero" echo --window-id "$id" -- '%{window-title}' 2>/dev/null || true)"
  ident="$(osascript -l AppleScript - "$title" <<'APPLESCRIPT'
on run argv
  set winTitle to item 1 of argv
  tell application "System Events"
    tell process "Arc"
      if winTitle is not "" then
        repeat with w in windows
          try
            if (name of w as text) is winTitle then
              return value of attribute "AXIdentifier" of w
            end if
          end try
        end repeat
      end if
      try
        return value of attribute "AXIdentifier" of window 1
      end try
    end tell
  end tell
  return ""
end run
APPLESCRIPT
)" || ident=""
  if [[ "$ident" == *BrowserWindow* ]]; then
    break
  fi
  sleep 0.08
done

echo "$(date +%H:%M:%S) id=$id title=$title ident=$ident" >>"$log"

if [[ "$ident" == littleBrowserWindow* || "$ident" == littleIncognitoBrowserWindow* ]]; then
  "$aero" layout floating --window-id "$id" >/dev/null || true
  osascript -l AppleScript - "$title" <<'APPLESCRIPT' >/dev/null
on run argv
  set winTitle to item 1 of argv
  tell application "Finder" to set desk to bounds of window of desktop
  set deskW to (item 3 of desk) - (item 1 of desk)
  set deskH to (item 4 of desk) - (item 2 of desk)
  set w to 840
  set h to 620
  if w > deskW - 40 then set w to deskW - 40
  if h > deskH - 80 then set h to deskH - 80
  set x to (deskW - w) div 2
  set y to 80
  tell application "System Events"
    tell process "Arc"
      repeat with win in windows
        try
          if (name of win as text) is winTitle then
            set position of win to {x, y}
            set size of win to {w, h}
            return
          end if
        end try
      end repeat
    end tell
  end tell
end run
APPLESCRIPT
  exit 0
fi

"$aero" layout tiling --window-id "$id" >/dev/null || true
"$aero" move-node-to-workspace --window-id "$id" 2 >/dev/null || true
