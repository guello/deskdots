import AppKit
import Carbon.HIToolbox

enum SwitchTrigger: Equatable {
  case step(Int)
  case desktop(Int)
}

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

  static func triggers() -> [ShortcutKey: SwitchTrigger] {
    let table = loadTable()
    var result: [ShortcutKey: SwitchTrigger] = [:]
    let entries = [(previousDesktop, SwitchTrigger.step(-1)), (nextDesktop, .step(1))]
      + (1...9).map { (firstDesktop + $0 - 1, SwitchTrigger.desktop($0)) }
    for (id, trigger) in entries {
      if let shortcut = read(all: table, id: id) {
        result[ShortcutKey(keyCode: shortcut.keyCode, flags: shortcut.flags)] = trigger
      }
    }
    return result
  }

  private static func loadTable() -> [String: Any]? {
    let domain = "com.apple.symbolichotkeys" as CFString
    CFPreferencesAppSynchronize(domain)
    return CFPreferencesCopyAppValue("AppleSymbolicHotKeys" as CFString, domain) as? [String: Any]
  }

  private static func read(all: [String: Any]?, id: Int) -> MissionControlShortcut? {
    guard let entry = all?[String(id)] as? [String: Any] else {
      switch id {
      case previousDesktop: return MissionControlShortcut(keyCode: CGKeyCode(kVK_LeftArrow), flags: [.maskControl, .maskSecondaryFn])
      case nextDesktop: return MissionControlShortcut(keyCode: CGKeyCode(kVK_RightArrow), flags: [.maskControl, .maskSecondaryFn])
      default: return nil
      }
    }
    guard (entry["enabled"] as? Bool) == true,
      let value = entry["value"] as? [String: Any],
      let parameters = value["parameters"] as? [Int], parameters.count == 3
    else { return nil }
    return MissionControlShortcut(keyCode: CGKeyCode(parameters[1]), flags: CGEventFlags(rawValue: UInt64(parameters[2])))
  }
}

struct ShortcutKey: Hashable {
  private static let modifiers: CGEventFlags = [.maskControl, .maskAlternate, .maskCommand, .maskShift]

  let keyCode: CGKeyCode
  let modifierBits: UInt64

  init(keyCode: CGKeyCode, flags: CGEventFlags) {
    self.keyCode = keyCode
    modifierBits = flags.intersection(Self.modifiers).rawValue
  }
}
