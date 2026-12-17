import AppKit
import QuartzCore
import SkyLight

@MainActor struct OverlayFrame {
  let screenTop: CGFloat
  private var transaction: CFTypeRef?

  init(screenTop: CGFloat) { self.screenTop = screenTop }

  fileprivate mutating func move(_ window: NSWindow, to frame: CGRect) {
    let corner = CGPoint(x: frame.minX, y: screenTop - frame.maxY)
    SLSTransactionMoveWindowWithGroup(open(), UInt32(window.windowNumber), corner)
  }

  fileprivate mutating func fade(_ window: NSWindow, to alpha: CGFloat) {
    SLSTransactionSetWindowAlpha(open(), UInt32(window.windowNumber), Float(alpha))
  }

  func commit() {
    if let transaction { SLSTransactionCommit(transaction, 0) }
  }

  private mutating func open() -> CFTypeRef? {
    if transaction == nil { transaction = SLSTransactionCreate(CGSMainConnectionID()) }
    return transaction
  }
}

@MainActor final class OverlayWindow<Content: CALayer> {
  private static var invisible: CGFloat { 0.001 }

  let panel: NSPanel
  let content: Content
  private var rest = CGRect.zero
  private var drop: CGFloat?
  private var alpha: CGFloat = 0

  init(_ content: Content, level: NSWindow.Level) {
    self.content = content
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
    root.addSublayer(content)
    panel.contentView = view
    panel.orderFrontRegardless()
  }

  func setFrame(size: CGSize, anchor: CGPoint) {
    let corner = CGPoint(
      x: (anchor.x - size.width / 2).rounded(.down), y: (anchor.y - size.height / 2).rounded(.down))
    rest = CGRect(origin: corner, size: size)
    if panel.frame != rest { panel.setFrame(rest, display: false) }
    drop = nil
  }

  func layOut(anchor: CGPoint, shift: CGFloat, scale: CGFloat, spring: CASpringAnimation? = nil) {
    let start = content.presentation() ?? content
    let changes = [
      ("position", start.position as Any),
      ("transform", start.transform as Any),
    ]
    content.position = CGPoint(x: anchor.x - rest.minX + shift, y: anchor.y - rest.minY)
    content.transform = CATransform3DMakeScale(scale, scale, 1)
    for (key, value) in changes {
      guard let animation = spring?.copy() as? CASpringAnimation else {
        content.removeAnimation(forKey: key)
        continue
      }
      animation.keyPath = key
      animation.fromValue = value
      content.add(animation, forKey: key)
    }
  }

  func place(drop: CGFloat, alpha: Double, in frame: inout OverlayFrame) {
    let visible = alpha > Self.invisible ? min(alpha, 1) : 0
    guard visible > 0 || self.alpha > 0 else { return }
    let drop = drop.rounded()
    if drop != self.drop {
      frame.move(panel, to: rest.offsetBy(dx: 0, dy: drop))
      self.drop = drop
    }
    if visible == 0 || self.alpha == 0 {
      panel.alphaValue = visible
    } else if visible != self.alpha {
      frame.fade(panel, to: visible)
    }
    self.alpha = visible
  }

  func forgetDrop() { drop = nil }

  func close() {
    panel.orderOut(nil)
    panel.close()
  }
}
