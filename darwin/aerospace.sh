#!/usr/bin/env bash

# ===============================
# ======= Begin Aerospace =======
# ===============================

# Disable windows opening animations
# https://nikitabobko.github.io/AeroSpace/goodies#disable-open-animations
# defaults write -g NSAutomaticWindowAnimationsEnabled -bool false
# echo "Disabled window opening animation"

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


# ===============================
# ======   End Aerospace   ======
# ===============================
