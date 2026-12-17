import AppKit

final class OverlayPanel: NSPanel {
  @objc(hasKeyAppearance) func hasKeyAppearance() -> Bool { true }
  @objc(hasMainAppearance) func hasMainAppearance() -> Bool { true }
}
