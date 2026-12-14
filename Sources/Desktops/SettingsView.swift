import SwiftUI

struct SettingsView: View {
  @Bindable var store: DesktopStore
  let onTune: () -> Void

  var body: some View {
    Form {
      Section {
        Toggle("Show page dots when switching desktops", isOn: $store.showsDots)
        LabeledContent("Dot style") {
          Button("Tune…") { onTune() }
        }
        Toggle("Open at login", isOn: Binding(get: { store.opensAtLogin }, set: { store.setOpensAtLogin($0) }))
      }

      Section {
        LabeledContent("Previous or next desktop", value: "⌃⌥← ⌃⌥→")
        LabeledContent("Desktop 1 to 9", value: "⌃⌥1 to ⌃⌥9")
        if !store.isTrusted {
          LabeledContent("Accessibility access is off") {
            Button("Open Privacy Settings…") { WindowMover.requestTrust() }
          }
        }
      } header: {
        Text("Move Focused Window")
      } footer: {
        Text("Moving to a numbered desktop needs its “Switch to Desktop” shortcut turned on in Keyboard Shortcuts › Mission Control.")
          .foregroundStyle(.secondary)
      }

      Section {
        HStack {
          Spacer()
          Button("Quit Desktops") { NSApp.terminate(nil) }
        }
      }
    }
    .formStyle(.grouped)
    .frame(width: 440)
    .fixedSize(horizontal: false, vertical: true)
  }
}
