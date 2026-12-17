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

@MainActor final class OverlayWindow<Content: NSView> {
  private static var invisible: CGFloat { 0.001 }

  let panel: NSPanel
  let content: Content
  private var rest = CGRect.zero
  private var drop: CGFloat?
  private var alpha: CGFloat = 0

  init(_ content: Content, level: NSWindow.Level) {
    self.content = content
    panel = OverlayPanel(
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
    view.wantsLayer = true
    view.addSubview(content)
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
    guard let root = panel.contentView?.layer else { return }
    let center = CGPoint(x: anchor.x - rest.minX, y: anchor.y - rest.minY)
    let size = content.frame.size
    content.setFrameOrigin(
      CGPoint(x: center.x - size.width / 2, y: center.y - size.height / 2))
    var zoom = CATransform3DMakeTranslation(center.x + shift, center.y, 0)
    zoom = CATransform3DScale(zoom, scale, scale, 1)
    zoom = CATransform3DTranslate(zoom, -center.x, -center.y, 0)
    let key = "sublayerTransform"
    if let spring = spring?.copy() as? CASpringAnimation {
      spring.keyPath = key
      spring.fromValue = (root.presentation() ?? root).sublayerTransform
      root.add(spring, forKey: key)
    } else {
      root.removeAnimation(forKey: key)
    }
    root.sublayerTransform = zoom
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

  func send(_ type: NSEvent.EventType, at point: CGPoint) {
    let event = NSEvent.mouseEvent(
      with: type, location: CGPoint(x: point.x - rest.minX, y: point.y - rest.minY),
      modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
      windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
      pressure: type == .leftMouseUp ? 0 : 1)
    if let event { panel.sendEvent(event) }
  }

  func forgetDrop() { drop = nil }

  func close() {
    panel.orderOut(nil)
    panel.close()
  }
}
