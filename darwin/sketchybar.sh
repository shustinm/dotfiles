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

# Wi-Fi SSID is redacted without Location Services. macOS will not let a
# script grant TCC; this helper is an .app so the system prompt can appear.
# Allow "SketchyBar Wi-Fi" under Privacy & Security → Location Services.
make -C "${repo}/config/sketchybar/helpers/wifi_ssid"
wifi_ssid="${repo}/config/sketchybar/helpers/wifi_ssid/bin/WiFiSSID.app/Contents/MacOS/wifi_ssid"
if [[ -x "$wifi_ssid" ]]; then
  "$wifi_ssid" --request >/dev/null 2>&1 &
fi
echo "Allow SketchyBar Wi-Fi in System Settings → Privacy & Security → Location Services"

# Keep sketchybar-toggle alive across SketchyBar config reloads (init.lua must
# not pkill it). LaunchAgent owns the process with KeepAlive.
# Local binary: brew 0.5.0 drops corner polls and ignores the native menu
# bar window, so the Apple-menu corner can reveal the menu bar with
# SketchyBar still up. helpers/sketchybar_toggle clamps those coords and
# hides while MenuBarAgent / Window Server Menubar is on-screen.
make -C "${repo}/config/sketchybar/helpers/sketchybar_toggle"
toggle_bin="${repo}/config/sketchybar/helpers/sketchybar_toggle/bin/sketchybar-toggle"
plist_src="${repo}/config/sketchybar/com.sketchybar-toggle.agent.plist"
plist_dst="${HOME}/Library/LaunchAgents/com.sketchybar-toggle.agent.plist"
if [[ -x "$toggle_bin" && -f "$plist_src" ]]; then
  mkdir -p "${HOME}/Library/LaunchAgents"
  rm -f "$plist_dst"
  sed "s|/opt/homebrew/bin/sketchybar-toggle|${toggle_bin}|" "$plist_src" > "$plist_dst"
  launchctl bootout "gui/$(id -u)/com.sketchybar-toggle.agent" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$plist_dst"
  launchctl enable "gui/$(id -u)/com.sketchybar-toggle.agent" 2>/dev/null || true
  launchctl kickstart -k "gui/$(id -u)/com.sketchybar-toggle.agent" 2>/dev/null || true
fi

# Hide SketchyBar over Minecraft/GLFW fullscreen. Must be a LaunchAgent —
# a SketchyBar child dies on reload and leaves hidden=on with toggle gone.
make -C "${repo}/config/sketchybar/helpers/cover_fullscreen"
cover_bin="${repo}/config/sketchybar/helpers/cover_fullscreen/bin/cover_fullscreen"
cover_label="com.cover-fullscreen.agent"
cover_plist="${HOME}/Library/LaunchAgents/${cover_label}.plist"
if [[ -x "$cover_bin" ]]; then
  mkdir -p "${HOME}/Library/LaunchAgents"
  cat > "$cover_plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>${cover_label}</string>
	<key>ProgramArguments</key>
	<array>
		<string>${cover_bin}</string>
	</array>
	<key>RunAtLoad</key>
	<true/>
	<key>KeepAlive</key>
	<true/>
	<key>ThrottleInterval</key>
	<integer>2</integer>
	<key>StandardOutPath</key>
	<string>/tmp/cover-fullscreen.log</string>
	<key>StandardErrorPath</key>
	<string>/tmp/cover-fullscreen.log</string>
</dict>
</plist>
EOF
  launchctl bootout "gui/$(id -u)/${cover_label}" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$cover_plist"
  launchctl enable "gui/$(id -u)/${cover_label}" 2>/dev/null || true
  launchctl kickstart -k "gui/$(id -u)/${cover_label}" 2>/dev/null || true
fi
