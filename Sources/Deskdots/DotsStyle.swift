import Foundation
import Observation

@MainActor enum DotState: String, CaseIterable, Identifiable {
  case inactive = "Inactive"
  case hovered = "Hovered"
  case active = "Active"

  nonisolated var id: String { rawValue }

  var look: ReferenceWritableKeyPath<DotsStyle, DotLook> {
    switch self {
    case .inactive: \.inactive
    case .hovered: \.hovered
    case .active: \.active
    }
  }
}

@MainActor @Observable final class DotsStyle {
  private static let defaultsKey = "style"

  var dot: Double = 6.5
  var spacing: Double = 7.5
  var notchGap: Double = 21
  var capsule = CapsuleLook()
  var inactive = DotLook(fill: .gray(1, 0.44))
  var hovered = DotLook(fill: .gray(1, 0.7))
  var active = DotLook(fill: .gray(1, 1))
  var appearDuration: Double = 0.3
  var appearBounce: Double = 0.3
  var drop: Double = 21
  var changeDuration: Double = 0.15
  var hideDuration: Double = 0.35
  var linger: Double = 2
  var hoverScale: Double = 1.05
  var hoverDuration: Double = 0.25
  var hoverBounce: Double = 0.35

  func capsuleSize(count: Int) -> CGSize {
    let row = Double(count) * dot + Double(max(count - 1, 0)) * spacing
    return CGSize(width: max(row + 2 * capsule.padding, capsule.height), height: capsule.height)
  }

  func load() {
    guard
      let saved = UserDefaults.standard.dictionary(forKey: Self.defaultsKey) as? [String: Double]
    else { return }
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
    if changed.isEmpty {
      UserDefaults.standard.removeObject(forKey: Self.defaultsKey)
    } else {
      UserDefaults.standard.set(changed, forKey: Self.defaultsKey)
    }
  }

  func reset() {
    let defaults = DotsStyle()
    for item in Tunable.all {
      self[keyPath: item.keyPath] = defaults[keyPath: item.keyPath]
    }
  }
}
