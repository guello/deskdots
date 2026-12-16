import AppKit
import QuartzCore

final class DotLayer: CALayer {
  private static let rimWidth = 0.75
  private static let bleed = 1.0

  private let shadowLayer = CALayer()
  private let disc = CALayer()
  private let glassLayer = GlassLayer()
  private let fillLayer = CALayer()
  private let borderLayer = CALayer()
  private let rimLayer = CAGradientLayer()

  override init() {
    super.init()
    disc.masksToBounds = true
    rimLayer.startPoint = CGPoint(x: 0.35, y: 1)
    rimLayer.endPoint = CGPoint(x: 0.65, y: 0)
    rimLayer.colors = [1, 0.25, 0.12, 0.6].map { CGColor(gray: 1, alpha: $0) }
    rimLayer.locations = [0, 0.35, 0.65, 1]
    for layer in [glassLayer, fillLayer, borderLayer, rimLayer] { disc.addSublayer(layer) }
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
    for layer in [glassLayer, fillLayer, borderLayer, rimLayer] {
      layer.frame = beyond
      layer.contentsScale = scale
    }
    fillLayer.backgroundColor = look.fill.nsColor.cgColor
    borderLayer.isHidden = look.borderWidth == 0 || look.border.opacity == 0
    borderLayer.cornerRadius = beyond.height / 2
    borderLayer.borderColor = look.border.nsColor.cgColor
    borderLayer.borderWidth = look.borderWidth + Self.bleed
    glassLayer.isHidden = look.glass == 0
    if !glassLayer.isHidden {
      glassLayer.opacity = Float(look.glass)
      glassLayer.render(side: side, blur: look.glassBlur, scale: scale)
    }
    renderRim(look.rim, scale: scale)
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

  private func renderRim(_ opacity: Double, scale: CGFloat) {
    rimLayer.isHidden = opacity == 0
    guard !rimLayer.isHidden else { return }
    rimLayer.opacity = Float(opacity)
    let width = Self.rimWidth + Self.bleed
    let ring = CAShapeLayer()
    ring.frame = rimLayer.bounds
    ring.path = CGPath(
      ellipseIn: rimLayer.bounds.insetBy(dx: width / 2, dy: width / 2), transform: nil)
    ring.fillColor = nil
    ring.strokeColor = CGColor(gray: 0, alpha: 1)
    ring.lineWidth = width
    ring.contentsScale = scale
    rimLayer.mask = ring
  }
}
