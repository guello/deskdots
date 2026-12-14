import Foundation
import Observation

@MainActor @Observable final class PageDotsStyle {
  var dot: Double = 7
  var spacing: Double = 8
  var notchGap: Double = 6
  var hoverScale: Double = 1.15
  var currentOpacity: Double = 0.95
  var otherOpacity: Double = 0.42
  var shade: Double = 0.14
  var edge: Double = 0.1
  var currentEdge: Double = 0.28
  var shadow: Double = 0.15
  var appearDuration: Double = 0.42
  var appearBounce: Double = 0.22
  var drop: Double = 8
  var stagger: Double = 0.025
  var changeDuration: Double = 0.3
  var hideDuration: Double = 0.35
  var linger: Double = 2

  func rowWidth(count: Int) -> Double {
    Double(count) * dot + Double(max(count - 1, 0)) * spacing
  }

  private static let defaultsKey = "dotStyle"

  func load() {
    guard let saved = UserDefaults.standard.dictionary(forKey: Self.defaultsKey) as? [String: Double] else { return }
    for item in TunableSection.all.flatMap(\.items) {
      guard let value = saved[item.name] else { continue }
      self[keyPath: item.keyPath] = min(max(value, item.range.lowerBound), item.range.upperBound)
    }
  }

  func save() {
    let defaults = PageDotsStyle()
    var changed: [String: Double] = [:]
    for item in TunableSection.all.flatMap(\.items) where self[keyPath: item.keyPath] != defaults[keyPath: item.keyPath] {
      changed[item.name] = self[keyPath: item.keyPath]
    }
    if changed.isEmpty {
      UserDefaults.standard.removeObject(forKey: Self.defaultsKey)
    } else {
      UserDefaults.standard.set(changed, forKey: Self.defaultsKey)
    }
  }

  func reset() {
    let defaults = PageDotsStyle()
    for item in TunableSection.all.flatMap(\.items) {
      self[keyPath: item.keyPath] = defaults[keyPath: item.keyPath]
    }
  }
}

struct Tunable: Identifiable {
  let name: String
  let label: String
  let range: ClosedRange<Double>
  let step: Double
  let keyPath: ReferenceWritableKeyPath<PageDotsStyle, Double>

  var id: String { name }
}

struct TunableSection: Identifiable {
  let title: String
  let items: [Tunable]

  var id: String { title }

  @MainActor static var all: [TunableSection] {
    [
      TunableSection(title: "Layout", items: [
        Tunable(name: "dot", label: "Dot size", range: 3...16, step: 0.5, keyPath: \.dot),
        Tunable(name: "spacing", label: "Spacing", range: 2...24, step: 0.5, keyPath: \.spacing),
        Tunable(name: "notchGap", label: "Distance from notch", range: 2...40, step: 0.5, keyPath: \.notchGap),
        Tunable(name: "hoverScale", label: "Hover zoom", range: 1...1.6, step: 0.01, keyPath: \.hoverScale),
      ]),
      TunableSection(title: "Look", items: [
        Tunable(name: "currentOpacity", label: "Current dot", range: 0...1, step: 0.01, keyPath: \.currentOpacity),
        Tunable(name: "otherOpacity", label: "Other dots", range: 0...1, step: 0.01, keyPath: \.otherOpacity),
        Tunable(name: "shade", label: "Dark base", range: 0...0.6, step: 0.01, keyPath: \.shade),
        Tunable(name: "edge", label: "Edge", range: 0...0.6, step: 0.01, keyPath: \.edge),
        Tunable(name: "currentEdge", label: "Current dot edge", range: 0...0.8, step: 0.01, keyPath: \.currentEdge),
        Tunable(name: "shadow", label: "Shadow", range: 0...0.6, step: 0.01, keyPath: \.shadow),
      ]),
      TunableSection(title: "Motion", items: [
        Tunable(name: "appearDuration", label: "Appear duration (s)", range: 0.1...1.2, step: 0.01, keyPath: \.appearDuration),
        Tunable(name: "appearBounce", label: "Appear bounce", range: 0...0.6, step: 0.01, keyPath: \.appearBounce),
        Tunable(name: "drop", label: "Drop from notch", range: 0...24, step: 0.5, keyPath: \.drop),
        Tunable(name: "stagger", label: "Stagger (s)", range: 0...0.1, step: 0.005, keyPath: \.stagger),
        Tunable(name: "changeDuration", label: "Change duration (s)", range: 0.05...1, step: 0.01, keyPath: \.changeDuration),
        Tunable(name: "hideDuration", label: "Hide duration (s)", range: 0.1...1.2, step: 0.01, keyPath: \.hideDuration),
        Tunable(name: "linger", label: "Visible for (s)", range: 0.5...6, step: 0.1, keyPath: \.linger),
      ]),
    ]
  }
}
