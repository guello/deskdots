@MainActor struct Tunable: Identifiable {
  let name: String
  let label: String
  let range: ClosedRange<Double>
  let step: Double
  let keyPath: ReferenceWritableKeyPath<DotsStyle, Double>

  nonisolated var id: String { name }

  static var all: [Tunable] {
    TunableSection.all.flatMap(\.items)
      + DotState.allCases.flatMap { state in LookTunable.all.map { $0.tunable(for: state) } }
  }
}

@MainActor struct LookTunable {
  let name: String
  let label: String
  let range: ClosedRange<Double>
  let step: Double
  let keyPath: WritableKeyPath<DotLook, Double>

  func tunable(for state: DotState) -> Tunable {
    Tunable(
      name: "\(state.rawValue.lowercased()).\(name)", label: label, range: range, step: step,
      keyPath: state.look.appending(path: keyPath))
  }

  static let fillOpacity = LookTunable(
    name: "fill.opacity", label: "Opacity", range: 0...1, step: 0.01, keyPath: \.fill.opacity)
  static let size = LookTunable(
    name: "size", label: "Size", range: 0.5...1.5, step: 0.05, keyPath: \.size)
  static let borderOpacity = LookTunable(
    name: "border.opacity", label: "Border opacity", range: 0...1, step: 0.01,
    keyPath: \.border.opacity)
  static let borderWidth = LookTunable(
    name: "borderWidth", label: "Border width", range: 0...3, step: 0.25, keyPath: \.borderWidth)
  static let shadowOpacity = LookTunable(
    name: "shadow.opacity", label: "Shadow opacity", range: 0...1, step: 0.01,
    keyPath: \.shadow.opacity)
  static let shadowBlur = LookTunable(
    name: "shadowBlur", label: "Shadow blur", range: 0...8, step: 0.5, keyPath: \.shadowBlur)

  static var all: [LookTunable] {
    [
      fillOpacity, size, borderOpacity, borderWidth, shadowOpacity, shadowBlur,
    ] + LookColor.all.flatMap(\.channels)
  }
}

@MainActor struct LookColor: Identifiable {
  let name: String
  let label: String
  let keyPath: WritableKeyPath<DotLook, DotColor>

  nonisolated var id: String { name }

  var channels: [LookTunable] {
    let channels: [(String, WritableKeyPath<DotColor, Double>)] = [
      ("red", \.red), ("green", \.green), ("blue", \.blue),
    ]
    return channels.map {
      LookTunable(
        name: "\(name).\($0)", label: "\(label) \($0)", range: 0...1, step: 0.01,
        keyPath: keyPath.appending(path: $1))
    }
  }

  static let fill = LookColor(name: "fill", label: "Color", keyPath: \.fill)
  static let border = LookColor(name: "border", label: "Border color", keyPath: \.border)
  static let shadow = LookColor(name: "shadow", label: "Shadow color", keyPath: \.shadow)
  static var all: [LookColor] { [fill, border, shadow] }
}

@MainActor struct TunableSection: Identifiable {
  let title: String
  let items: [Tunable]

  nonisolated var id: String { title }

  static var all: [TunableSection] {
    [
      TunableSection(
        title: "Layout",
        items: [
          Tunable(name: "dot", label: "Dot size", range: 3...16, step: 0.5, keyPath: \.dot),
          Tunable(name: "spacing", label: "Spacing", range: 2...24, step: 0.5, keyPath: \.spacing),
          Tunable(
            name: "notchGap", label: "Distance from notch", range: 2...40, step: 0.5,
            keyPath: \.notchGap),
        ]),
      TunableSection(
        title: "Capsule",
        items: [
          Tunable(
            name: "capsule.height", label: "Height", range: 12...48, step: 1,
            keyPath: \.capsule.height),
          Tunable(
            name: "capsule.padding", label: "Side padding", range: 4...40, step: 1,
            keyPath: \.capsule.padding),
          Tunable(
            name: "capsule.transparency", label: "Transparency", range: 0...1, step: 0.01,
            keyPath: \.capsule.transparency),
          Tunable(
            name: "capsule.tint", label: "Tint (black to white)", range: 0...1, step: 0.01,
            keyPath: \.capsule.tint),
          Tunable(
            name: "capsule.saturation", label: "Saturation", range: 0...3, step: 0.05,
            keyPath: \.capsule.saturation),
          Tunable(
            name: "capsule.blur", label: "Blur", range: 0...12, step: 0.25, keyPath: \.capsule.blur),
          Tunable(
            name: "capsule.refraction", label: "Refraction", range: 0...1, step: 0.01,
            keyPath: \.capsule.refraction),
          Tunable(
            name: "capsule.edgeLight", label: "Edge light", range: 0...1, step: 0.01,
            keyPath: \.capsule.edgeLight),
          Tunable(
            name: "capsule.brightnessLimit", label: "Brightness limit", range: 0.4...1, step: 0.01,
            keyPath: \.capsule.brightnessLimit),
        ]),
      TunableSection(
        title: "Motion",
        items: [
          Tunable(
            name: "changeDuration", label: "Fade duration (s)", range: 0.05...1, step: 0.01,
            keyPath: \.changeDuration),
          Tunable(
            name: "appearDuration", label: "Appear duration (s)", range: 0.1...1.2, step: 0.01,
            keyPath: \.appearDuration),
          Tunable(
            name: "appearBounce", label: "Appear bounce", range: 0...0.6, step: 0.01,
            keyPath: \.appearBounce),
          Tunable(
            name: "drop", label: "Drop from notch", range: 0...24, step: 0.5, keyPath: \.drop),
          Tunable(
            name: "hideDuration", label: "Hide duration (s)", range: 0.1...1.2, step: 0.01,
            keyPath: \.hideDuration),
          Tunable(
            name: "linger", label: "Visible for (s)", range: 0.5...6, step: 0.1, keyPath: \.linger),
        ]),
      TunableSection(
        title: "Hover zoom",
        items: [
          Tunable(
            name: "hoverScale", label: "Zoom", range: 1...1.6, step: 0.01, keyPath: \.hoverScale),
          Tunable(
            name: "hoverDuration", label: "Zoom duration (s)", range: 0.1...1, step: 0.01,
            keyPath: \.hoverDuration),
          Tunable(
            name: "hoverBounce", label: "Zoom bounce", range: 0...0.6, step: 0.01,
            keyPath: \.hoverBounce),
        ]),
    ]
  }
}
