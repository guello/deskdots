import SwiftUI

struct SettingsView: View {
  private static let version =
    "v\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")"
  private static let numberedDesktopHelp =
    "Moving to a numbered desktop needs the “Switch to Desktop” shortcut turned on in Keyboard Shortcuts › Mission Control"

  @Bindable var store: DesktopStore
  let onTune: () -> Void
  let onAbout: () -> Void

  var body: some View {
    Form {
      Section {
        Toggle("Show dots when switching desktop", isOn: $store.showsDots)
          .tint(.logo)
        if store.showsDots {
          AppearancePicker(store: store)
          LabeledContent("Liquid Glass") {
            HStack(spacing: 14) {
              Toggle("Auto", isOn: $store.isGlassAuto)
                .toggleStyle(.checkbox)
                .tint(.logo)
                .help("Automatically adjusts Liquid Glass to match System Settings.")
              glassSlider
            }
          }
          #if TUNING
            LabeledContent("Dots style") {
              Button("Tune…") { onTune() }
            }
          #endif
        }
        Toggle(
          "Open at login",
          isOn: Binding(get: { store.opensAtLogin }, set: { store.setOpensAtLogin($0) })
        )
        .tint(.logo)
      }

      Section {
        Picker("Modifier keys", selection: $store.moveKeys) {
          ForEach(moveKeys, id: \.self) { Text($0.symbols).accessibilityLabel($0.spokenName) }
          Divider()
          Text("Off").tag(MoveKeys.off)
        }
        if store.moveKeys != .off {
          LabeledContent("Previous desktop", value: "\(store.moveKeys.symbols)←")
          LabeledContent("Next desktop", value: "\(store.moveKeys.symbols)→")
          LabeledContent {
            Text("\(store.moveKeys.symbols)1 to \(store.moveKeys.symbols)9")
          } label: {
            HStack(spacing: 5) {
              Text("Desktop 1 to 9")
              Image(systemName: "info.circle")
                .foregroundStyle(.secondary)
                .contentShape(.rect)
                .onHover { store.showsNumberedDesktopHelp = $0 }
                .popover(isPresented: $store.showsNumberedDesktopHelp, arrowEdge: .top) {
                  Text(Self.numberedDesktopHelp)
                    .font(.callout)
                    .frame(width: 250, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(12)
                }
                .accessibilityLabel(Self.numberedDesktopHelp)
            }
          }
        }
        if !store.isTrusted {
          LabeledContent("Accessibility access is off") {
            Button("Open Privacy Settings…") { WindowMover.requestTrust() }
          }
        }
      } header: {
        Text("Move to Desktop")
      }

      Section {
        HStack {
          Text(Self.version)
            .font(.system(.callout, design: .monospaced))
            .foregroundStyle(.secondary)
          Spacer()
          Button("About") { onAbout() }
          Button("Quit", role: .destructive) { NSApp.terminate(nil) }
            .tint(.red)
        }
      }
    }
    .formStyle(.grouped)
    .frame(width: 500)
    .fixedSize(horizontal: false, vertical: true)
  }

  private var glassSlider: some View {
    Slider(value: $store.glassTint, in: 0...1) {
      Text("Liquid Glass Tint Amount")
    } minimumValueLabel: {
      Image(systemName: "capsule.on.rectangle.liquid.glass")
        .environment(\.symbolVariants, .none)
    } maximumValueLabel: {
      Image(systemName: "capsule.on.rectangle")
        .environment(\.symbolVariants, .fill)
    } ticks: {
      SliderTick(0)
      SliderTick(0.5)
      SliderTick(1)
    }
    .labelsHidden()
    .tint(.logo)
    .foregroundStyle(.secondary)
    .frame(width: 268)
  }

  private var moveKeys: [MoveKeys] {
    let available = store.availableMoveKeys
    return store.moveKeys == .off || available.contains(store.moveKeys)
      ? available : [store.moveKeys] + available
  }
}
