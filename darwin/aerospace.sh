#!/usr/bin/env bash

# ===============================
# ======= Begin Aerospace =======
# ===============================

# Native-look trial (macOS 27): keep AppKit open/close/zoom and resize
# animations. Uncomment the writes and drop the deletes to snap them off.
# https://nikitabobko.github.io/AeroSpace/goodies#disable-windows-opening-animations
# defaults write -g NSAutomaticWindowAnimationsEnabled -bool false
# defaults write -g NSWindowResizeTime -float 0.001
defaults delete -g NSAutomaticWindowAnimationsEnabled 2>/dev/null || true
defaults delete -g NSWindowResizeTime 2>/dev/null || true
echo "Left AppKit window animations at macOS defaults"

# For some reason, mission control doesn’t like that AeroSpace puts a lot of windows in the bottom right corner of the screen.
# Mission control shows windows too small even there is enough space to show them bigger.
#
# There is a workaround. You can enable Group windows by application setting:
#
# https://nikitabobko.github.io/AeroSpace/guide#a-note-on-mission-control
# defaults write com.apple.dock expose-group-apps -bool true && killall Dock
# echo "Enbaled group windows by application in expose (System Settings → Desktop & Dock → Group windows by application)"

# SketchyBar requires "Displays have separate Spaces" ON (macOS default).
# That is spans-displays = false. Do not set true: AeroSpace docs prefer
# spanning for WM stability, but it breaks SketchyBar.
# https://felixkratz.github.io/SketchyBar/setup
# https://nikitabobko.github.io/AeroSpace/guide#a-note-on-displays-have-separate-spaces
defaults write com.apple.spaces spans-displays -bool false
echo "Kept Displays have separate Spaces on (SketchyBar)"

# "Always" is both keys. _HIHideMenuBar alone is not enough on Tahoe.
# https://www.alansiu.net/2025/06/30/managing-hiding-the-menu-bar-in-macos/
defaults write NSGlobalDomain _HIHideMenuBar -bool true
defaults write NSGlobalDomain AppleMenuBarVisibleInFullscreen -bool false
echo "Hid the macOS menu bar (SketchyBar)"

# Poke AeroSpace when an app quits (Cmd+Q, Dock quit, kill). Backstop for
# the last-window case where on-focus-changed never fires.
# https://github.com/nikitabobko/AeroSpace/issues/1615
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
"$SCRIPT_DIR/../config/aerospace/retile-on-quit-watcher.sh"
echo "Installed retile-on-quit LaunchAgent"

# JankyBorders: after-startup-command only runs when AeroSpace itself starts,
# and a Cursor-spawned `borders` dies with that shell. launchd owns the
# process. No KeepAlive: a second `borders` invocation only updates the
# first and exits; KeepAlive would restart that updater in a loop.
# Do not `brew services start borders` — that plist is a bare `borders`.
borders_bin="/opt/homebrew/bin/borders"
borders_label="com.michaelshustin.borders"
borders_plist="$HOME/Library/LaunchAgents/${borders_label}.plist"
if [[ -x "$borders_bin" ]]; then
  mkdir -p "$HOME/Library/LaunchAgents"
  cat > "$borders_plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>${borders_label}</string>
	<key>ProgramArguments</key>
	<array>
		<string>${borders_bin}</string>
		<string>active_color=0xffe1e3e4</string>
		<string>inactive_color=0xff494d64</string>
		<string>width=3.0</string>
		<string>style=round</string>
		<string>hidpi=on</string>
	</array>
	<key>RunAtLoad</key>
	<true/>
	<key>StandardOutPath</key>
	<string>/tmp/borders.log</string>
	<key>StandardErrorPath</key>
	<string>/tmp/borders.log</string>
</dict>
</plist>
EOF
  launchctl bootout "gui/$(id -u)/${borders_label}" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$borders_plist"
  launchctl enable "gui/$(id -u)/${borders_label}" 2>/dev/null || true
  launchctl kickstart -k "gui/$(id -u)/${borders_label}" 2>/dev/null || true
  echo "Installed JankyBorders LaunchAgent"
fi


# ===============================
# ======   End Aerospace   ======
# ===============================
