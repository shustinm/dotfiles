import Carbon
import Foundation

func stringProp(_ source: TISInputSource, _ key: CFString) -> String? {
  guard let raw = TISGetInputSourceProperty(source, key) else { return nil }
  return Unmanaged<CFString>.fromOpaque(raw).takeUnretainedValue() as String
}

func boolProp(_ source: TISInputSource, _ key: CFString) -> Bool {
  guard let raw = TISGetInputSourceProperty(source, key) else { return false }
  return CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(raw).takeUnretainedValue())
}

guard let list = TISCreateInputSourceList(nil, false)?.takeRetainedValue() as? [TISInputSource] else {
  exit(1)
}

let layouts = [kTISTypeKeyboardLayout as String, kTISTypeKeyboardInputMode as String]
let sources = list.filter { src in
  boolProp(src, kTISPropertyInputSourceIsSelectCapable)
    && stringProp(src, kTISPropertyInputSourceCategory) == (kTISCategoryKeyboardInputSource as String)
    && layouts.contains(stringProp(src, kTISPropertyInputSourceType) ?? "")
}

guard !sources.isEmpty else { exit(1) }

let currentID = TISCopyCurrentKeyboardInputSource()
  .map { $0.takeRetainedValue() }
  .flatMap { stringProp($0, kTISPropertyInputSourceID) }

let idx = sources.firstIndex { stringProp($0, kTISPropertyInputSourceID) == currentID } ?? -1
TISSelectInputSource(sources[(idx + 1) % sources.count])
