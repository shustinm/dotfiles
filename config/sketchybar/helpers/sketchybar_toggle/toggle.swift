// Local sketchybar-toggle: brew 0.5.0 plus two hide paths the upstream
// binary misses.
//
// Upstream only hides when distanceFromTop < trigger-zone, and drops the
// poll when NSEvent.mouseLocation sits a few px outside NSScreen.frame
// (half-open contains + 1px slop). Slamming the Apple-menu corner does
// both: macOS reveals the 30pt menu bar, coords go to y=maxY+1 / x<0,
// screen lookup returns nil, SketchyBar stays up.
//
// Extra hide triggers (same state machine, so cover_fullscreen can still
// bootout this agent):
// 1. Clamp the cursor onto the nearest screen instead of skipping the poll.
// 2. Hide while the native menu bar is actually on-screen (Tahoe
//    MenuBarAgent / Window Server "Menubar"), even if the cursor is below
//    the 2px strip (Apple menu hit target).
import AppKit
import CoreGraphics
import Darwin
import Dispatch
import Foundation

let version = "0.5.0-local"
let sketchybarPath: String = {
  for p in ["/opt/homebrew/bin/sketchybar", "/usr/local/bin/sketchybar"] {
    if FileManager.default.isExecutableFile(atPath: p) { return p }
  }
  return "sketchybar"
}()

struct Config {
  var triggerZone: CGFloat = 10
  var menuBarHeight: CGFloat = 50
  var debounce: TimeInterval = 0.15
  var debug = false
  var showHelp = false
  var showVersion = false
}

func parseArgs(_ args: [String]) -> Config {
  var c = Config()
  var i = 0
  while i < args.count {
    switch args[i] {
    case "--trigger-zone":
      i += 1
      if i < args.count, let v = Double(args[i]) { c.triggerZone = CGFloat(v) }
    case "--menu-bar-height":
      i += 1
      if i < args.count, let v = Double(args[i]) { c.menuBarHeight = CGFloat(v) }
    case "--debounce":
      i += 1
      if i < args.count, let v = Double(args[i]) { c.debounce = v / 1000.0 }
    case "--debug":
      c.debug = true
    case "--version":
      c.showVersion = true
    case "--help", "-h":
      c.showHelp = true
    case "--check-permissions", "--setup":
      break
    default:
      fputs("Unknown argument: \(args[i])\n", stderr)
    }
    i += 1
  }
  return c
}

func runSketchybar(_ args: [String], wait: Bool) {
  let p = Process()
  p.executableURL = URL(fileURLWithPath: sketchybarPath)
  p.arguments = args
  p.standardOutput = FileHandle.nullDevice
  p.standardError = FileHandle.nullDevice
  do {
    try p.run()
    if wait { p.waitUntilExit() }
  } catch {}
}

func hideBar() {
  runSketchybar(["--bar", "hidden=on", "y_offset=0"], wait: true)
}

func showBar() {
  runSketchybar(["--bar", "hidden=off", "y_offset=-50"], wait: true)
  runSketchybar(["--animate", "sin", "12", "--bar", "y_offset=0"], wait: false)
}

func distToRect(_ p: NSPoint, _ f: NSRect) -> CGFloat {
  let dx: CGFloat
  if p.x < f.minX { dx = f.minX - p.x }
  else if p.x > f.maxX { dx = p.x - f.maxX }
  else { dx = 0 }
  let dy: CGFloat
  if p.y < f.minY { dy = f.minY - p.y }
  else if p.y > f.maxY { dy = p.y - f.maxY }
  else { dy = 0 }
  return hypot(dx, dy)
}

func screenFor(_ p: NSPoint) -> NSScreen? {
  let screens = NSScreen.screens
  for s in screens {
    if s.frame.insetBy(dx: -1, dy: -1).contains(p) { return s }
  }
  return screens.min { distToRect(p, $0.frame) < distToRect(p, $1.frame) }
}

// Native auto-hidden menu bar is parked off-screen (Window Server Menubar
// y=-30, MenuBarAgent onscreen=false). When shown it is on-screen, ~30pt
// tall, display-wide, layer 24 (kCGMainMenuWindowLevel).
func nativeMenuBarVisible() -> Bool {
  guard let list = CGWindowListCopyWindowInfo(
    [.optionOnScreenOnly, .excludeDesktopElements],
    kCGNullWindowID
  ) as? [[String: Any]] else { return false }
  for w in list {
    let owner = w[kCGWindowOwnerName as String] as? String ?? ""
    let name = w[kCGWindowName as String] as? String ?? ""
    let layer = w[kCGWindowLayer as String] as? Int ?? -1
    guard let b = w[kCGWindowBounds as String] as? [String: CGFloat],
          let y = b["Y"], let h = b["Height"], let width = b["Width"]
    else { continue }
    guard y > -8, y < 8, h >= 20, h <= 40, width >= 400 else { continue }
    if owner == "Window Server" && name == "Menubar" { return true }
    if owner == "MenuBarAgent" && layer == 24 { return true }
  }
  return false
}

enum BarState { case visible, hidden }

let config = parseArgs(Array(CommandLine.arguments.dropFirst()))
if config.showHelp {
  print("""
  Usage: sketchybar-toggle [options]
    --trigger-zone <px>     Hide when cursor is this close to the top (default: 10)
    --menu-bar-height <px>  Stay hidden until cursor is below this (default: 50)
    --debounce <ms>         Delay before restore (default: 150)
    --debug                 Log to /tmp/sketchybar-toggle-debug.log
    --version
  """)
  exit(0)
}
if config.showVersion {
  print("sketchybar-toggle \(version)")
  exit(0)
}

let debug: ((String) -> Void)? = {
  guard config.debug || ProcessInfo.processInfo.environment["SKETCHYBAR_TOGGLE_DEBUG"] != nil
  else { return nil }
  let path = "/tmp/sketchybar-toggle-debug.log"
  FileManager.default.createFile(atPath: path, contents: nil)
  let fh = FileHandle(forWritingAtPath: path)
  return { msg in
    let line = "\(ISO8601DateFormatter().string(from: Date())) \(msg)\n"
    fh?.write(line.data(using: .utf8) ?? Data())
  }
}()

var state: BarState = .visible
var debounceTimer: DispatchSourceTimer?
var wasMouseDown = false
var pollCount = 0
var menuShownCached = false
let timerQueue = DispatchQueue.main

func cancelDebounce() {
  debounceTimer?.cancel()
  debounceTimer = nil
}

func startDebounce() {
  guard debounceTimer == nil else { return }
  let t = DispatchSource.makeTimerSource(queue: timerQueue)
  t.schedule(deadline: .now() + config.debounce)
  t.setEventHandler {
    state = .visible
    showBar()
    debounceTimer = nil
    debug?("show")
  }
  debounceTimer = t
  t.resume()
}

func forceVisible() {
  cancelDebounce()
  state = .visible
  showBar()
}

showBar()

signal(SIGINT, SIG_IGN)
signal(SIGTERM, SIG_IGN)
let sigQ = DispatchQueue(label: "sketchybar-toggle.exit")
for sig in [SIGINT, SIGTERM] {
  let src = DispatchSource.makeSignalSource(signal: sig, queue: sigQ)
  src.setEventHandler {
    showBar()
    Darwin.exit(0)
  }
  src.resume()
}

let poll = DispatchSource.makeTimerSource(queue: .main)
poll.schedule(deadline: .now(), repeating: 0.016)
poll.setEventHandler {
  let mouse = NSEvent.mouseLocation
  guard let screen = screenFor(mouse) else { return }
  let top = screen.frame.origin.y + screen.frame.height
  let dist = top - mouse.y
  // Window list is heavier than mouse polls; 15Hz is enough for a 30pt slide-in.
  if pollCount % 4 == 0 { menuShownCached = nativeMenuBarVisible() }
  let menuShown = menuShownCached
  let wantHide = dist < config.triggerZone || menuShown

  pollCount += 1
  if dist < 60 || menuShown || pollCount <= 3 {
    debug?("poll#\(pollCount) dist=\(Int(dist)) menu=\(menuShown) state=\(state)")
  }

  let isMouseDown = NSEvent.pressedMouseButtons & 0x1 != 0
  if isMouseDown && !wasMouseDown {
    if state == .hidden && dist >= config.triggerZone && !menuShown {
      cancelDebounce()
      state = .visible
      showBar()
    }
  }
  wasMouseDown = isMouseDown

  switch state {
  case .visible:
    if wantHide {
      state = .hidden
      cancelDebounce()
      hideBar()
      debug?("hide dist=\(Int(dist)) menu=\(menuShown)")
    }
  case .hidden:
    if wantHide {
      cancelDebounce()
    } else if dist > config.menuBarHeight {
      startDebounce()
    } else {
      cancelDebounce()
    }
  }
}
poll.resume()

print(
  "sketchybar-toggle \(version) running (trigger: \(Int(config.triggerZone))px, menu bar: \(Int(config.menuBarHeight))px, debounce: \(Int(config.debounce * 1000))ms)"
)
if config.debug { print("Debug logging to /tmp/sketchybar-toggle-debug.log") }
fflush(stdout)

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
app.run()
