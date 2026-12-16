import AppKit
import QuartzCore

final class GlassLayer: CALayer {
  private static let shapeName = "shape"
  private static let refraction = 0.8
  private static let depth = 0.45
  private static let white = 0.78
  private static let black = 0.2
  private static let saturation = 1.4

  private let backdrop = GlassLayer.make("CABackdropLayer")
  private let field = GlassLayer.make("CASDFLayer")
  private let shape = GlassLayer.make("CASDFElementLayer")

  override init() {
    super.init()
    guard let backdrop, let field, let shape else { return }
    backdrop.setValue(UUID().uuidString, forKey: "groupName")
    backdrop.setValue(true, forKey: "windowServerAware")
    backdrop.setValue(1, forKey: "scale")
    field.name = Self.shapeName
    let holder = CALayer()
    holder.addSublayer(shape)
    field.addSublayer(holder)
    backdrop.addSublayer(field)
    addSublayer(backdrop)
  }

  override init(layer: Any) { super.init(layer: layer) }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  func render(side: Double, blur: Double, scale: CGFloat) {
    guard let backdrop, let field, let shape, let filter = Self.makeFilter() else { return }
    for layer in [backdrop, field, shape] {
      layer.frame = bounds
      layer.contentsScale = scale
    }
    shape.cornerRadius = bounds.height / 2
    let values: [String: Any] = [
      "inputSourceSublayerName": Self.shapeName,
      "inputInnerRefractionAmount": -side * Self.refraction,
      "inputInnerRefractionHeight": side * Self.depth,
      "inputRefractionDistance0": -1,
      "inputRefractionDistance1": 0,
      "inputBlurRadius": blur,
      "inputBlurOpacity0": 1,
      "inputBlurOpacity1": 1,
      "inputBlurOpacity2": 1,
      "inputBlurOpacity3": 1,
      "inputFaceOpacity": 1,
      "inputFaceColorMatrixWhite": Self.white,
      "inputFaceColorMatrixBlack": Self.black,
      "inputFaceColorMatrixSaturation": Self.saturation,
      "inputFaceColorMatrixFillColor": CGColor(gray: 0, alpha: 0),
      "inputFaceColorMatrixMaxLuma": 1,
      "inputFaceColorMatrixMaxLumaSDR": 1,
      "inputMaxHeadroom": 1,
      "inputClamp": 1,
    ]
    for (key, value) in values { filter.setValue(value, forKey: key) }
    backdrop.filters = [filter]
  }

  private static func make(_ name: String) -> CALayer? {
    (NSClassFromString(name) as? CALayer.Type)?.init()
  }

  private static func makeFilter() -> NSObject? {
    let selector = NSSelectorFromString("filterWithType:")
    guard let type = NSClassFromString("CAFilter") as? NSObject.Type, type.responds(to: selector)
    else { return nil }
    return type.perform(selector, with: "glassBackground")?.takeUnretainedValue() as? NSObject
  }
}
