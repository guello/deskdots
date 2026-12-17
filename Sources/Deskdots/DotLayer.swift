import AppKit
import QuartzCore

final class DotLayer: CALayer {
  private static let bleed = 1.0

  private let shadowLayer = CALayer()
  private let disc = CALayer()
  private let fillLayer = CALayer()
  private let borderLayer = CALayer()

  override init() {
    super.init()
    disc.masksToBounds = true
    for layer in [fillLayer, borderLayer] { disc.addSublayer(layer) }
    for layer in [shadowLayer, disc] { addSublayer(layer) }
  }

  override init(layer: Any) { super.init(layer: layer) }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  func render(_ look: DotLook, diameter: Double, scale: CGFloat) {
    let side = diameter * look.size
    let circle = CGRect(x: -side / 2, y: -side / 2, width: side, height: side)
    disc.frame = circle
    disc.cornerRadius = side / 2
    let beyond = disc.bounds.insetBy(dx: -Self.bleed, dy: -Self.bleed)
    for layer in [fillLayer, borderLayer] {
      layer.frame = beyond
      layer.contentsScale = scale
    }
    fillLayer.backgroundColor = look.fill.nsColor.cgColor
    borderLayer.isHidden = look.borderWidth == 0 || look.border.opacity == 0
    borderLayer.cornerRadius = beyond.height / 2
    borderLayer.borderColor = look.border.nsColor.cgColor
    borderLayer.borderWidth = look.borderWidth + Self.bleed
    shadowLayer.isHidden = look.shadow.opacity == 0
    guard !shadowLayer.isHidden else { return }
    shadowLayer.shadowPath = CGPath(ellipseIn: circle, transform: nil)
    shadowLayer.shadowColor = look.shadow.nsColor.withAlphaComponent(1).cgColor
    shadowLayer.shadowOpacity = Float(look.shadow.opacity)
    shadowLayer.shadowRadius = look.shadowBlur
    shadowLayer.shadowOffset = .zero
    let outside = CGMutablePath()
    outside.addRect(circle.insetBy(dx: -look.shadowBlur * 3 - 1, dy: -look.shadowBlur * 3 - 1))
    outside.addEllipse(in: circle)
    let mask = CAShapeLayer()
    mask.path = outside
    mask.fillRule = .evenOdd
    mask.contentsScale = scale
    shadowLayer.mask = mask
  }
}
