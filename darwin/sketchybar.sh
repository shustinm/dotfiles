#!/usr/bin/env bash
# Felix SketchyBar Lua runtime: SbarLua .so + SF Mono if the cask was skipped.
# https://github.com/FelixKratz/SbarLua
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
mkdir -p "${HOME}/.cursor"
ln -sfn "${repo}/cursor/hooks.json" "${HOME}/.cursor/hooks.json"
ln -sfn "${repo}/cursor/hooks" "${HOME}/.cursor/hooks"

so="${HOME}/.local/share/sketchybar_lua/sketchybar.so"
if [[ ! -f "$so" ]]; then
  tmp="$(mktemp -d)"
  git clone --depth 1 https://github.com/FelixKratz/SbarLua.git "$tmp/SbarLua"
  make -C "$tmp/SbarLua" install
  rm -rf "$tmp"
fi

# font-sf-mono uses a pkg installer (sudo). Terminal.app already ships the family.
if [[ ! -f "${HOME}/Library/Fonts/SF-Mono-Regular.otf" ]]; then
  src="/System/Applications/Utilities/Terminal.app/Contents/Resources/Fonts"
  if [[ -d "$src" ]]; then
    mkdir -p "${HOME}/Library/Fonts"
    cp "$src"/SF-Mono-*.otf "${HOME}/Library/Fonts/"
  fi
fi

# Keep sketchybar-toggle alive across SketchyBar config reloads (init.lua must
# not pkill it). LaunchAgent owns the process with KeepAlive.
plist_src="${repo}/config/sketchybar/com.sketchybar-toggle.agent.plist"
plist_dst="${HOME}/Library/LaunchAgents/com.sketchybar-toggle.agent.plist"
if [[ -f "$plist_src" ]]; then
  mkdir -p "${HOME}/Library/LaunchAgents"
  ln -sfn "$plist_src" "$plist_dst"
  launchctl bootout "gui/$(id -u)/com.sketchybar-toggle.agent" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$plist_dst"
  launchctl enable "gui/$(id -u)/com.sketchybar-toggle.agent" 2>/dev/null || true
  launchctl kickstart -k "gui/$(id -u)/com.sketchybar-toggle.agent" 2>/dev/null || true
fi
