import AppKit
import SwiftUI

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
        Text("The dots stay visible while this window is open. The values are kept after the app quits. Reset returns to the built-in values, and Copy Values copies the current values as Swift code for PageDotsStyle.swift.")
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
    style.reset()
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
