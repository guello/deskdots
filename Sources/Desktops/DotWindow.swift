import AppKit
import QuartzCore

@MainActor final class DotWindow {
  enum Kind {
    case base
    case highlight
  }

  static let side: CGFloat = 36

  let panel: NSPanel
  private let kind: Kind
  private let dot = CALayer()
  private let shade = CALayer()
  private let fill = CALayer()
  private var origin: NSPoint?
  private var alpha: CGFloat = -1

  init(kind: Kind, level: NSWindow.Level) {
    self.kind = kind
    panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: Self.side, height: Self.side), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = false
    panel.ignoresMouseEvents = true
    panel.level = level
    panel.collectionBehavior = [.ignoresCycle, .fullScreenAuxiliary]
    panel.animationBehavior = .none
    panel.alphaValue = 0
    let view = NSView(frame: NSRect(x: 0, y: 0, width: Self.side, height: Self.side))
    let root = CALayer()
    view.layer = root
    view.wantsLayer = true
    dot.addSublayer(shade)
    dot.addSublayer(fill)
    root.addSublayer(dot)
    panel.contentView = view
    panel.orderFrontRegardless()
  }

  func render(_ style: PageDotsStyle, scale: Double) {
    let size = style.dot
    let bounds = CGRect(x: 0, y: 0, width: size, height: size)
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    dot.bounds = bounds
    dot.position = CGPoint(x: Self.side / 2, y: Self.side / 2)
    dot.transform = CATransform3DMakeScale(scale, scale, 1)
    for layer in [shade, fill] {
      layer.frame = bounds
      layer.cornerRadius = size / 2
    }
    fill.borderWidth = 0.5
    switch kind {
    case .base:
      shade.backgroundColor = NSColor.black.withAlphaComponent(style.shade).cgColor
      fill.backgroundColor = NSColor.white.withAlphaComponent(style.otherOpacity).cgColor
      fill.borderColor = NSColor.black.withAlphaComponent(style.edge).cgColor
      dot.shadowPath = CGPath(ellipseIn: bounds, transform: nil)
      dot.shadowColor = NSColor.black.cgColor
      dot.shadowOpacity = Float(style.shadow)
      dot.shadowRadius = 0.5
      dot.shadowOffset = CGSize(width: 0, height: -0.3)
    case .highlight:
      shade.backgroundColor = nil
      fill.backgroundColor = NSColor.white.withAlphaComponent(style.currentOpacity).cgColor
      fill.borderColor = NSColor.black.withAlphaComponent(style.currentEdge).cgColor
    }
    CATransaction.commit()
  }

  func place(center: CGPoint, alpha: Double, scaleFactor: CGFloat) {
    let half = Self.side / 2
    let origin = NSPoint(x: ((center.x - half) * scaleFactor).rounded() / scaleFactor, y: ((center.y - half) * scaleFactor).rounded() / scaleFactor)
    if origin != self.origin {
      panel.setFrameOrigin(origin)
      self.origin = origin
    }
    let alpha = CGFloat(min(max(alpha, 0), 1))
    if abs(alpha - self.alpha) > 0.001 {
      panel.alphaValue = alpha
      self.alpha = alpha
    }
  }

  func close() {
    panel.orderOut(nil)
    panel.close()
  }
}
