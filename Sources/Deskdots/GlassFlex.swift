import AppKit
import QuartzCore

struct GlassFlex: Equatable {
  private var scale = CGSize(width: 1, height: 1)
  private var shift = CGPoint.zero

  init(rest: CGRect, flexed: CGRect) {
    guard rest.width > 0, rest.height > 0 else { return }
    scale = CGSize(width: flexed.width / rest.width, height: flexed.height / rest.height)
    shift = CGPoint(x: flexed.midX - rest.midX, y: flexed.midY - rest.midY)
  }

  @MainActor init(_ glass: NSGlassEffectView) {
    let holder = glass.contentView?.superview
    let layer = holder?.layer
    self.init(
      rest: holder?.frame ?? .zero, flexed: (layer?.presentation() ?? layer)?.frame ?? .zero)
  }

  func grown(by factor: Double) -> GlassFlex {
    var flex = self
    flex.scale = CGSize(
      width: 1 + (scale.width - 1) * factor, height: 1 + (scale.height - 1) * factor)
    flex.shift = CGPoint(x: shift.x * factor, y: shift.y * factor)
    return flex
  }

  func correction(of flex: GlassFlex, in layer: CALayer) -> CATransform3D {
    let x = scale.width / flex.scale.width
    let y = scale.height / flex.scale.height
    return .scale(
      x, y, around: CGPoint(x: layer.bounds.midX, y: layer.bounds.midY),
      shift: CGPoint(x: shift.x - flex.shift.x * x, y: shift.y - flex.shift.y * y), in: layer)
  }

  func transform(at offset: CGFloat) -> CATransform3D {
    let move = CATransform3DMakeTranslation(offset * (scale.width - 1) + shift.x, shift.y, 0)
    return CATransform3DScale(move, scale.width, scale.height, 1)
  }
}
