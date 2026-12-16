import AppKit
import Carbon.HIToolbox

struct MissionControlShortcut {
  static let previousDesktop = 79
  static let nextDesktop = 81
  static let firstDesktop = 118

  let keyCode: CGKeyCode
  let flags: CGEventFlags

  func post() {
    let source = CGEventSource(stateID: .privateState)
    for isDown in [true, false] {
      let event = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: isDown)
      event?.flags = flags
      event?.post(tap: .cghidEventTap)
    }
  }

  static func read(_ id: Int) -> MissionControlShortcut? {
    read(all: loadTable(), id: id)
  }

  static func triggers() -> Set<ShortcutKey> {
    let table = loadTable()
    let ids = [previousDesktop, nextDesktop] + (0..<9).map { firstDesktop + $0 }
    return Set(
      ids.compactMap { id in
        read(all: table, id: id).map { ShortcutKey(keyCode: $0.keyCode, flags: $0.flags) }
      })
  }

  private static func loadTable() -> [String: Any]? {
    let domain = "com.apple.symbolichotkeys" as CFString
    CFPreferencesAppSynchronize(domain)
    return CFPreferencesCopyAppValue("AppleSymbolicHotKeys" as CFString, domain) as? [String: Any]
  }

  static func read(all: [String: Any]?, id: Int) -> MissionControlShortcut? {
    guard let entry = all?[String(id)] as? [String: Any] else {
      switch id {
      case previousDesktop:
        return MissionControlShortcut(
          keyCode: CGKeyCode(kVK_LeftArrow), flags: [.maskControl, .maskSecondaryFn])
      case nextDesktop:
        return MissionControlShortcut(
          keyCode: CGKeyCode(kVK_RightArrow), flags: [.maskControl, .maskSecondaryFn])
      default: return nil
      }
    }
    guard (entry["enabled"] as? Bool) == true,
      let value = entry["value"] as? [String: Any],
      let parameters = value["parameters"] as? [Int], parameters.count == 3,
      let keyCode = CGKeyCode(exactly: parameters[1]), let flags = UInt64(exactly: parameters[2])
    else { return nil }
    return MissionControlShortcut(keyCode: keyCode, flags: CGEventFlags(rawValue: flags))
  }
}

struct ShortcutKey: Hashable {
  private static let modifiers: CGEventFlags = [
    .maskControl, .maskAlternate, .maskCommand, .maskShift,
  ]

  let keyCode: CGKeyCode
  let modifierBits: UInt64

  init(keyCode: CGKeyCode, flags: CGEventFlags) {
    self.keyCode = keyCode
    modifierBits = flags.intersection(Self.modifiers).rawValue
  }
}
