import Carbon.HIToolbox
import Foundation

struct MoveKeys: Hashable {
  static let digits = [
    kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5, kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8,
    kVK_ANSI_9,
  ]
  static let standard = MoveKeys(modifiers: controlKey | optionKey)
  static let off = MoveKeys(modifiers: 0)

  private static let defaultsKey = "moveKeys"
  private static let names = [
    (controlKey, "⌃", "Control"), (optionKey, "⌥", "Option"), (shiftKey, "⇧", "Shift"),
    (cmdKey, "⌘", "Command"),
  ]
  private static let candidates = [
    standard,
    MoveKeys(modifiers: controlKey | cmdKey),
    MoveKeys(modifiers: optionKey | cmdKey),
    MoveKeys(modifiers: controlKey | shiftKey),
    MoveKeys(modifiers: controlKey | optionKey | shiftKey),
    MoveKeys(modifiers: controlKey | optionKey | cmdKey),
    MoveKeys(modifiers: controlKey | shiftKey | cmdKey),
    MoveKeys(modifiers: optionKey | shiftKey | cmdKey),
    MoveKeys(modifiers: controlKey | optionKey | shiftKey | cmdKey),
  ]

  let modifiers: Int

  var symbols: String {
    Self.names.filter { modifiers & $0.0 != 0 }.map(\.1).joined()
  }

  var spokenName: String {
    Self.names.filter { modifiers & $0.0 != 0 }.map(\.2).joined(separator: " ")
  }

  static func available() -> [MoveKeys] {
    let used = systemShortcuts()
    return candidates.filter { !used.contains($0.modifiers) }
  }

  static func load() -> MoveKeys {
    guard let modifiers = UserDefaults.standard.object(forKey: defaultsKey) as? Int else {
      return standard
    }
    let saved = MoveKeys(modifiers: modifiers)
    return saved == off || candidates.contains(saved) ? saved : standard
  }

  func save() {
    UserDefaults.standard.set(modifiers, forKey: Self.defaultsKey)
  }

  private static func systemShortcuts() -> Set<Int> {
    var result: Unmanaged<CFArray>?
    guard CopySymbolicHotKeys(&result) == noErr,
      let entries = result?.takeRetainedValue() as? [[String: Any]]
    else { return [] }
    let keyCodes = Set(digits + [kVK_LeftArrow, kVK_RightArrow])
    let mask = names.reduce(0) { $0 | $1.0 }
    return Set(
      entries.compactMap { entry in
        guard entry[kHISymbolicHotKeyEnabled as String] as? Bool == true,
          let keyCode = entry[kHISymbolicHotKeyCode as String] as? Int, keyCodes.contains(keyCode),
          let modifiers = entry[kHISymbolicHotKeyModifiers as String] as? Int
        else { return nil }
        return modifiers & mask
      })
  }
}
