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
  private static let defaultsKey = "dotStyle"

  var dot: Double = 12
  var spacing: Double = 12
  var notchGap: Double = 18
  var inactive = DotLook(fill: .gray(0.838, 0.501), border: .gray(0, 0.1), shadow: .gray(0, 0.15))
  var hovered = DotLook(fill: .gray(0.919, 0.667), border: .gray(0, 0.2), shadow: .gray(0, 0.15))
  var active = DotLook(fill: .gray(0.996, 0.975), border: .gray(0, 0.3), shadow: .gray(0, 0.15))
  var appearDuration: Double = 0.3
  var appearBounce: Double = 0.3
  var drop: Double = 21
  var stagger: Double = 0.025
  var changeDuration: Double = 0.3
  var hideDuration: Double = 0.35
  var linger: Double = 2
  var hoverScale: Double = 1.1
  var hoverDuration: Double = 0.25
  var hoverBounce: Double = 0.35

  func rowWidth(count: Int) -> Double {
    Double(count) * dot + Double(max(count - 1, 0)) * spacing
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
