import AppKit
import QuartzCore

struct PressGlow: Equatable {
  static let system = PressGlow(capsule: 1, pointer: 1, pointerSize: 1)
  private static let maskReach = 1000.0

  var capsule: Double
  var pointer: Double
  var pointerSize: Double

  @MainActor func apply(to glass: NSGlassEffectView) -> Bool {
    CATransaction.setDisableActions(true)
    if let glow = glass.layer?.descendant(named: "FlexInteraction.BigGlow") {
      fade(glow, to: capsule)
    }
    guard let glow = glass.layer?.descendant(named: "FlexInteraction.LittleGlow") else {
      return false
    }
    fade(glow, to: pointer)
    return resize(glow)
  }

  @MainActor private func fade(_ glow: CALayer, to opacity: Double) {
    guard let holder = glow.superlayer else { return }
    guard opacity < 1 else {
      if holder.mask != nil { holder.mask = nil }
      return
    }
    let mask = holder.mask ?? CALayer()
    mask.frame = holder.bounds.insetBy(dx: -Self.maskReach, dy: -Self.maskReach)
    mask.backgroundColor = CGColor(gray: 0, alpha: opacity)
    if holder.mask == nil { holder.mask = mask }
  }

  @MainActor private func resize(_ glow: CALayer) -> Bool {
    guard let holder = glow.superlayer else { return false }
    let center = CGPoint(x: glow.frame.midX, y: glow.frame.midY)
    let transform = CATransform3D.scale(pointerSize, pointerSize, around: center, in: holder)
    guard !CATransform3DEqualToTransform(holder.sublayerTransform, transform) else { return false }
    holder.sublayerTransform = transform
    return true
  }
}

extension CATransform3D {
  static func scale(
    _ x: CGFloat, _ y: CGFloat, around center: CGPoint, shift: CGPoint = .zero, in layer: CALayer
  ) -> CATransform3D {
    let bounds = layer.bounds
    let origin = CGPoint(
      x: center.x - bounds.minX - bounds.width * layer.anchorPoint.x,
      y: center.y - bounds.minY - bounds.height * layer.anchorPoint.y)
    let move = CATransform3DMakeTranslation(
      origin.x * (1 - x) + shift.x, origin.y * (1 - y) + shift.y, 0)
    return CATransform3DScale(move, x, y, 1)
  }
}

extension CALayer {
  fileprivate func descendant(named name: String) -> CALayer? {
    if self.name == name { return self }
    for layer in sublayers ?? [] {
      if let match = layer.descendant(named: name) { return match }
    }
    return nil
  }
}
