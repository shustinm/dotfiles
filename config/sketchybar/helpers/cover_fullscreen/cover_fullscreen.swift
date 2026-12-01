// Hide SketchyBar over Minecraft/GLFW fullscreen.
//
// Native Mission Control fullscreen is space type 4 — SketchyBar already
// drops itself there. Minecraft F11 is a normal window that covers a
// display, and bar.lua sets topmost=window (kCGFloatingWindowLevel) so
// sketchybar-toggle can sit above the auto-hidden menu bar. That same
// level draws the bar ON TOP of the game.
//
// Only java/Minecraft is a hide target: AeroSpace tiles already cover ~98%
// of a display, so a generic "window fills the screen" check false-positives.
// sketchybar-toggle writes hidden=off on mouse-away, so boot that agent out
// while covering and bootstrap it on the way back.
//
// This process is a KeepAlive LaunchAgent (com.cover-fullscreen.agent). Do
// not attach it to SketchyBar: a child of sketchybar dies on reload/quit
// and leaves the bar hidden with toggle unloaded. SIGTERM restore runs on
// a side queue so a blocked main-queue waitUntilExit cannot swallow the
// signal (the previous SIG_IGN + main-queue handler did).
import AppKit
import Darwin
import Dispatch
import Foundation

let sketchybarPath: String = {
  for p in ["/opt/homebrew/bin/sketchybar", "/usr/local/bin/sketchybar"] {
    if FileManager.default.isExecutableFile(atPath: p) { return p }
  }
  return "sketchybar"
}()

let toggleLabel = "com.sketchybar-toggle.agent"
let togglePlist = NSHomeDirectory() + "/Library/LaunchAgents/\(toggleLabel).plist"
let uid = getuid()
let gui = "gui/\(uid)"
let debug = ProcessInfo.processInfo.environment["COVER_FULLSCREEN_DEBUG"] != nil

func log(_ msg: String) {
  guard debug else { return }
  if let data = (msg + "\n").data(using: .utf8) {
    FileHandle.standardError.write(data)
  }
}

func run(_ path: String, _ args: [String]) -> Int32 {
  let p = Process()
  p.executableURL = URL(fileURLWithPath: path)
  p.arguments = args
  p.standardOutput = FileHandle.nullDevice
  p.standardError = FileHandle.nullDevice
  do {
    try p.run()
    p.waitUntilExit()
    return p.terminationStatus
  } catch {
    return 1
  }
}

func cgFrame(of screen: NSScreen) -> CGRect {
  let f = screen.frame
  let primary = NSScreen.screens.first { $0.frame.origin == .zero } ?? NSScreen.main ?? screen
  return CGRect(
    x: f.origin.x,
    y: primary.frame.height - f.origin.y - f.height,
    width: f.width,
    height: f.height
  )
}

func isMinecraft(app: NSRunningApplication, windowName: String) -> Bool {
  let name = (app.localizedName ?? "").lowercased()
  let bid = (app.bundleIdentifier ?? "").lowercased()
  let win = windowName.lowercased()
  return name == "java"
    || name.contains("minecraft")
    || bid.contains("minecraft")
    || win.contains("minecraft")
}

func coversDisplay(_ win: CGRect, _ screen: CGRect) -> Bool {
  let inter = win.intersection(screen)
  guard !inter.isNull, !inter.isEmpty else { return false }
  let area = screen.width * screen.height
  guard area > 0 else { return false }
  return (inter.width * inter.height) / area >= 0.90
}

func minecraftCoversDisplay() -> Bool {
  guard let app = NSWorkspace.shared.frontmostApplication,
        app.activationPolicy == .regular else { return false }
  let pid = app.processIdentifier
  guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
          as? [[String: Any]] else { return false }
  let screens = NSScreen.screens.map(cgFrame(of:))
  for w in list {
    guard (w[kCGWindowOwnerPID as String] as? pid_t) == pid else { continue }
    let windowName = w[kCGWindowName as String] as? String ?? ""
    guard isMinecraft(app: app, windowName: windowName) else { continue }
    guard let b = w[kCGWindowBounds as String] as? [String: CGFloat],
          let x = b["X"], let y = b["Y"],
          let width = b["Width"], let height = b["Height"] else { continue }
    let rect = CGRect(x: x, y: y, width: width, height: height)
    if screens.contains(where: { coversDisplay(rect, $0) }) {
      log("cover \(app.localizedName ?? "?") '\(windowName)' \(Int(rect.width))x\(Int(rect.height))")
      return true
    }
  }
  return false
}

func pauseToggle() {
  _ = run("/bin/launchctl", ["bootout", "\(gui)/\(toggleLabel)"])
}

func resumeToggle() {
  guard FileManager.default.fileExists(atPath: togglePlist) else { return }
  _ = run("/bin/launchctl", ["enable", "\(gui)/\(toggleLabel)"])
  _ = run("/bin/launchctl", ["bootstrap", gui, togglePlist])
  _ = run("/bin/launchctl", ["kickstart", "\(gui)/\(toggleLabel)"])
}

func apply(_ covering: Bool) -> Bool {
  log("apply covering=\(covering)")
  if covering {
    pauseToggle()
    return run(sketchybarPath, ["--bar", "hidden=on", "y_offset=0"]) == 0
  }
  let ok = run(sketchybarPath, ["--bar", "hidden=off", "y_offset=0"]) == 0
  resumeToggle()
  return ok
}

// Restore must not sit on the main queue: apply() waitUntilExit blocks it.
signal(SIGTERM, SIG_IGN)
signal(SIGINT, SIG_IGN)
let sigQ = DispatchQueue(label: "cover-fullscreen.exit")
for sig in [SIGTERM, SIGINT] {
  let src = DispatchSource.makeSignalSource(signal: sig, queue: sigQ)
  src.setEventHandler {
    _ = apply(false)
    Darwin.exit(0)
  }
  src.resume()
}

var last: Bool?
var pendingCoverTicks = 0
let timer = DispatchSource.makeTimerSource(queue: .main)
timer.schedule(deadline: .now(), repeating: 0.25)
timer.setEventHandler {
  let now = minecraftCoversDisplay()
  if now {
    pendingCoverTicks += 1
  } else {
    pendingCoverTicks = 0
  }
  // First tick uses `now` so a restart after quit unhides leftover
  // hidden=on, and a restart mid-game hides immediately. Later ticks
  // need two samples before hide so a focus flicker cannot stick.
  let covering = last == nil ? now : pendingCoverTicks >= 2
  if last != covering, apply(covering) { last = covering }
}
timer.resume()
RunLoop.main.run()
