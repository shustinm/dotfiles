-- Hide SketchyBar over borderless/game fullscreen (Minecraft F11).
-- Native Mission Control fullscreen already hides the bar; GLFW windows
-- do not. LaunchAgent com.cover-fullscreen.agent owns the helper — do not
-- pkill it. A SketchyBar child died on reload and left hidden=on with
-- sketchybar-toggle unloaded.
sbar.exec("launchctl kickstart gui/$(id -u)/com.cover-fullscreen.agent >/dev/null 2>&1")
