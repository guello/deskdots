import AppKit
import QuartzCore

@MainActor final class DotWindow {
  let panel: NSPanel
  private let dot = DotLayer()
  private var alpha: CGFloat = -1

  init(level: NSWindow.Level) {
    panel = NSPanel(
      contentRect: NSRect(x: 0, y: 0, width: 1, height: 1),
      styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = false
    panel.ignoresMouseEvents = true
    panel.level = level
    panel.collectionBehavior = [.ignoresCycle, .fullScreenAuxiliary]
    panel.animationBehavior = .none
    panel.alphaValue = 0
    panel.setAccessibilityElement(false)
    let view = NSView()
    let root = CALayer()
    view.layer = root
    view.wantsLayer = true
    root.addSublayer(dot)
    panel.contentView = view
    panel.orderFrontRegardless()
  }

  func render(_ look: DotLook, diameter: Double, size: CGSize, scale: CGFloat) {
    if panel.frame.size != size {
      panel.setContentSize(size)
    }
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    dot.render(look, diameter: diameter, scale: scale)
    CATransaction.commit()
  }

  func place(anchor: CGPoint, drop: CGFloat, shift: CGFloat, scale: CGFloat, alpha: Double) {
    let alpha = CGFloat(min(max(alpha, 0), 1))
    guard alpha > 0.001 || self.alpha > 0.001 else { return }
    let size = panel.frame.size
    let corner = CGPoint(
      x: (anchor.x - size.width / 2).rounded(.down), y: (anchor.y - size.height / 2).rounded(.down))
    let origin = NSPoint(x: corner.x, y: corner.y + drop.rounded())
    if origin != panel.frame.origin { panel.setFrameOrigin(origin) }
    let position = CGPoint(x: anchor.x - corner.x + shift, y: anchor.y - corner.y)
    let transform = CATransform3DMakeScale(scale, scale, 1)
    if dot.position != position || !CATransform3DEqualToTransform(dot.transform, transform) {
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      dot.position = position
      dot.transform = transform
      CATransaction.commit()
    }
    if abs(alpha - self.alpha) > 0.001 || (alpha == 0 && self.alpha != 0) {
      panel.alphaValue = alpha
      self.alpha = alpha
    }
  }

  func close() {
    panel.orderOut(nil)
    panel.close()
  }
}
