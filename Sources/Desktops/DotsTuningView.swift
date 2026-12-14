import AppKit
import SwiftUI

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

struct DotsTuningView: View {
  let style: PageDotsStyle
  let onPreview: (Int) -> Void

  var body: some View {
    Form {
      ForEach(TunableSection.all) { section in
        Section(section.title) {
          ForEach(section.items) { item in
            LabeledContent(item.label) {
              HStack {
                Slider(value: binding(for: item), in: item.range, step: item.step)
                Text(Self.format(style[keyPath: item.keyPath]))
                  .monospacedDigit()
                  .foregroundStyle(.secondary)
                  .frame(width: 44, alignment: .trailing)
              }
              .frame(width: 220)
            }
          }
        }
      }

      Section {
        HStack {
          Button("Replay") { onPreview(0) }
          Button("Previous") { onPreview(-1) }
          Button("Next") { onPreview(1) }
          Spacer()
          Button("Reset") { reset() }
          Button("Copy Values") { copyValues() }
        }
      } footer: {
        Text("The dots stay visible while this window is open. Copy Values copies the settings as Swift code for PageDotsStyle.swift.")
          .foregroundStyle(.secondary)
      }
    }
    .formStyle(.grouped)
    .frame(width: 500, height: 720)
  }

  private func binding(for item: Tunable) -> Binding<Double> {
    Binding(get: { style[keyPath: item.keyPath] }, set: { style[keyPath: item.keyPath] = $0 })
  }

  private func reset() {
    let defaults = PageDotsStyle()
    for item in TunableSection.all.flatMap(\.items) {
      style[keyPath: item.keyPath] = defaults[keyPath: item.keyPath]
    }
  }

  private func copyValues() {
    let lines = TunableSection.all.flatMap(\.items).map { "  var \($0.name): Double = \(Self.format(style[keyPath: $0.keyPath]))" }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(lines.joined(separator: "\n"), forType: .string)
  }

  private static func format(_ value: Double) -> String {
    String(format: "%g", (value * 1000).rounded() / 1000)
  }
}
