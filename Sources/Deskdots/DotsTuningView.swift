#if TUNING
  import AppKit
  import SwiftUI

  struct DotsTuningView: View {
    private static let labelWidth: CGFloat = 100
    private static let columnWidth: CGFloat = 150
    private static let columnSpacing: CGFloat = 12

    let style: DotsStyle
    let onPreview: (Int) -> Void

    var body: some View {
      Form {
        Section("States") { states }

        ForEach(TunableSection.all) { section in
          Section(section.title) {
            ForEach(section.items) { item in
              LabeledContent(item.label) { slider(item).frame(width: 260) }
            }
          }
        }

        Section {
          HStack {
            Button("Replay") { onPreview(0) }
            Button("Previous") { onPreview(-1) }
            Button("Next") { onPreview(1) }
            Spacer()
            Button("Reset") { style.reset() }
            Button("Copy Values") { copyValues() }
          }
        }
      }
      .formStyle(.grouped)
      .frame(width: 640, height: 760)
    }

    private var states: some View {
      Grid(alignment: .leading, horizontalSpacing: Self.columnSpacing, verticalSpacing: 10) {
        GridRow {
          Color.clear.frame(width: Self.labelWidth, height: 1)
          ForEach(DotState.allCases) { state in
            Text(state.rawValue)
              .font(.headline)
              .frame(width: Self.columnWidth)
          }
        }
        preview("On light", background: Color(white: 0.96))
        preview("On dark", background: Color(white: 0.12))
        color(.fill)
        number(.fillOpacity)
        number(.size)
        Divider()
        color(.border)
        number(.borderOpacity)
        number(.borderWidth)
        Divider()
        color(.shadow)
        number(.shadowOpacity)
        number(.shadowBlur)
      }
      .padding(.vertical, 4)
    }

    private func preview(_ label: String, background: Color) -> some View {
      GridRow {
        Text(label)
        DotsPreview(
          looks: DotState.allCases.map { style[keyPath: $0.look] }, capsule: style.capsule,
          diameter: style.dot, spacing: Self.columnSpacing
        )
        .frame(height: style.capsule.height * DotsPreview.zoom + 16)
        .background(background, in: .rect(cornerRadius: 8))
        .gridCellColumns(DotState.allCases.count)
        .accessibilityHidden(true)
      }
    }

    private func color(_ item: LookColor) -> some View {
      GridRow {
        Text(item.label)
        ForEach(DotState.allCases) { state in
          ColorPicker(
            "\(state.rawValue) \(item.label)",
            selection: binding(for: state.look.appending(path: item.keyPath)),
            supportsOpacity: false
          )
          .labelsHidden()
          .frame(width: Self.columnWidth)
        }
      }
    }

    private func number(_ item: LookTunable) -> some View {
      GridRow {
        Text(item.label)
        ForEach(DotState.allCases) { state in
          slider(item.tunable(for: state))
            .frame(width: Self.columnWidth)
        }
      }
    }

    private func slider(_ item: Tunable) -> some View {
      HStack {
        Slider(
          value: Binding(
            get: { style[keyPath: item.keyPath] },
            set: { style[keyPath: item.keyPath] = ($0 / item.step).rounded() * item.step }),
          in: item.range
        ) { Text(item.label) }
        .labelsHidden()
        .tint(.logo)
        Text(style[keyPath: item.keyPath], format: .number.precision(.fractionLength(0...3)))
          .monospacedDigit()
          .foregroundStyle(.secondary)
          .frame(width: 44, alignment: .trailing)
      }
    }

    private func binding(for keyPath: ReferenceWritableKeyPath<DotsStyle, DotColor>) -> Binding<
      Color
    > {
      Binding {
        let color = style[keyPath: keyPath]
        return Color(.sRGB, red: color.red, green: color.green, blue: color.blue)
      } set: {
        guard let color = NSColor($0).usingColorSpace(.sRGB) else { return }
        let parts = [color.redComponent, color.greenComponent, color.blueComponent].map {
          min(max(Double($0), 0), 1)
        }
        style[keyPath: keyPath] = DotColor(
          red: parts[0], green: parts[1], blue: parts[2], opacity: style[keyPath: keyPath].opacity)
      }
    }

    private func copyValues() {
      let items = TunableSection.all.flatMap(\.items)
      let numbers = items.filter { !$0.name.contains(".") }.map {
        "  var \($0.name): Double = \(Self.format(style[keyPath: $0.keyPath]))"
      }
      let capsule = items.filter { $0.name.contains(".") }.map {
        "\($0.name.split(separator: ".")[1]): \(Self.format(style[keyPath: $0.keyPath]))"
      }
      let looks = DotState.allCases.map { state in
        let look = style[keyPath: state.look]
        let fields = [
          "fill: \(Self.code(look.fill))",
          "size: \(Self.format(look.size))",
          "border: \(Self.code(look.border))",
          "borderWidth: \(Self.format(look.borderWidth))",
          "shadow: \(Self.code(look.shadow))",
          "shadowBlur: \(Self.format(look.shadowBlur))",
        ]
        return "  var \(state.rawValue.lowercased()) = DotLook(\(fields.joined(separator: ", ")))"
      }
      NSPasteboard.general.clearContents()
      let lines =
        numbers + ["  var capsule = CapsuleLook(\(capsule.joined(separator: ", ")))"] + looks
      NSPasteboard.general.setString(lines.joined(separator: "\n"), forType: .string)
    }

    private static func code(_ color: DotColor) -> String {
      let fields = [
        "red: \(format(color.red))",
        "green: \(format(color.green))",
        "blue: \(format(color.blue))",
        "opacity: \(format(color.opacity))",
      ]
      return "DotColor(\(fields.joined(separator: ", ")))"
    }

    private static func format(_ value: Double) -> String {
      String(format: "%g", (value * 1000).rounded() / 1000)
    }
  }
#endif
