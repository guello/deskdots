import Foundation
import Observation

@MainActor enum DotState: String, CaseIterable, Identifiable {
  case inactive = "Inactive"
  case hovered = "Hovered"
  case active = "Active"

  nonisolated var id: String { rawValue }

  var look: WritableKeyPath<ThemeLook, DotLook> {
    switch self {
    case .inactive: \.inactive
    case .hovered: \.hovered
    case .active: \.active
    }
  }
}

extension Theme {
  @MainActor var look: ReferenceWritableKeyPath<DotsStyle, ThemeLook> {
    self == .light ? \.light : \.dark
  }
}

@MainActor @Observable final class DotsStyle {
  private static let defaultsKey = "style"
  private static let entryKey = "entry"

  var theme = Theme.light
  var light = ThemeLook.light
  var dark = ThemeLook.dark
  var dot: Double = 6.5
  var spacing: Double = 7.5
  var notchGap: Double = 21
  var capsuleHeight: Double = 30
  var capsulePadding: Double = 16
  var appearDuration: Double = 0.3
  var appearBounce: Double = 0.3
  var drop: Double = 21
  var changeDuration: Double = 0.15
  var hideDuration: Double = 0.35
  var hideBounce: Double = 0
  var linger: Double = 2
  var hoverScale: Double = 1.05
  var hoverDuration: Double = 0.25
  var hoverBounce: Double = 0.35
  var pressGrowth: Double = 1
  var pressGlow: Double = 1
  var pressPointerGlow: Double = 1
  var pressPointerGlowSize: Double = 1
  var entry = EntryMotion.custom

  var look: ThemeLook { self[keyPath: theme.look] }

  var curve: EntryCurve {
    entry.preset
      ?? EntryCurve(
        appearDuration: appearDuration, appearBounce: appearBounce, drop: drop,
        hideDuration: hideDuration, hideBounce: hideBounce)
  }

  var glow: PressGlow {
    PressGlow(capsule: pressGlow, pointer: pressPointerGlow, pointerSize: pressPointerGlowSize)
  }

  func capsuleSize(count: Int) -> CGSize {
    let row = Double(count) * dot + Double(max(count - 1, 0)) * spacing
    return CGSize(width: max(row + 2 * capsulePadding, capsuleHeight), height: capsuleHeight)
  }

  func load() {
    guard
      let saved = UserDefaults.standard.dictionary(forKey: Self.defaultsKey) as? [String: Double]
    else { return }
    if let raw = saved[Self.entryKey], let entry = EntryMotion(rawValue: raw) { self.entry = entry }
    for item in Tunable.all {
      guard let value = saved[item.name] else { continue }
      self[keyPath: item.keyPath] = min(max(value, item.range.lowerBound), item.range.upperBound)
    }
  }

  func save() {
    let defaults = DotsStyle()
    var changed: [String: Double] = [:]
    for item in Tunable.all where self[keyPath: item.keyPath] != defaults[keyPath: item.keyPath] {
      changed[item.name] = self[keyPath: item.keyPath]
    }
    if entry != defaults.entry { changed[Self.entryKey] = entry.rawValue }
    if changed.isEmpty {
      UserDefaults.standard.removeObject(forKey: Self.defaultsKey)
    } else {
      UserDefaults.standard.set(changed, forKey: Self.defaultsKey)
    }
  }

  func reset() {
    let defaults = DotsStyle()
    entry = defaults.entry
    for item in Tunable.all {
      self[keyPath: item.keyPath] = defaults[keyPath: item.keyPath]
    }
  }
}
