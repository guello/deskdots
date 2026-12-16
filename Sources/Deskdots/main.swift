import AppKit
import SkyLight

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
guard SkyLightIsAvailable() else {
  let alert = NSAlert()
  alert.messageText = "Deskdots does not work with this version of macOS"
  alert.informativeText =
    "macOS no longer has a function that Deskdots needs. Look for a newer version of Deskdots."
  alert.addButton(withTitle: "Quit")
  app.activate()
  alert.runModal()
  exit(1)
}
let delegate = AppDelegate()
app.delegate = delegate
app.run()
