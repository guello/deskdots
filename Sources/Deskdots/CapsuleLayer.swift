import AppKit
import QuartzCore

struct CapsuleLook: Equatable {
  var height = 30.0
  var padding = 29.0
  var transparency = 0.8
  var tint = 1.0
  var saturation = 1.2
  var blur = 5.0
  var refraction = 1.0
  var edgeLight = 0.5
  var brightnessLimit = 0.77
}

final class CapsuleLayer: CALayer {
  private struct Shape {
    let field: CALayer
    let element: CALayer

    init?() {
      guard let field = CapsuleLayer.make("CASDFLayer"),
        let element = CapsuleLayer.make("CASDFElementLayer")
      else { return nil }
      self.field = field
      self.element = element
      let holder = CALayer()
      holder.addSublayer(element)
      field.addSublayer(holder)
    }

    func fit(_ bounds: CGRect, scale: CGFloat) {
      for layer in [field, element] {
        layer.frame = bounds
        layer.contentsScale = scale
      }
      element.cornerRadius = bounds.height / 2
    }
  }

  private static let shapeName = "shape"
  private static let depth = 0.3
  private static let maxBend = 0.12
  private static let sideWidth = 0.5
  private static let sideColor = CGColor(gray: 0, alpha: 0.5)
  private static let edgeHeight = 1.25
  private static let edgeSpread = 1.3
  private static let edgeMatrix: [Float] = [
    1.319, -0.048, -0.005, 0, 0.2,
    -0.014, 1.286, -0.005, 0, 0.2,
    -0.014, -0.048, 1.328, 0, 0.2,
    0, 0, 0, 1, 0,
  ]

  private let backdrop = CapsuleLayer.make("CABackdropLayer")
  private let glass = Shape()
  private let limitLayer = CALayer()
  private let sideLayer = CALayer()
  private let edge = Shape()

  override init() {
    super.init()
    masksToBounds = true
    guard let backdrop, let glass, let edge else {
      backgroundColor = CGColor(gray: 0, alpha: 0.4)
      return
    }
    backdrop.setValue(UUID().uuidString, forKey: "groupName")
    backdrop.setValue(true, forKey: "windowServerAware")
    backdrop.setValue(1, forKey: "scale")
    glass.field.name = Self.shapeName
    backdrop.addSublayer(glass.field)
    limitLayer.compositingFilter = "darkenBlendMode"
    sideLayer.borderWidth = Self.sideWidth
    sideLayer.borderColor = Self.sideColor
    edge.field.filters = Self.makeEdgeFilter().map { [$0] }
    for layer in [backdrop, limitLayer, sideLayer, edge.field] { addSublayer(layer) }
  }

  override init(layer: Any) { super.init(layer: layer) }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  func render(_ look: CapsuleLook, size: CGSize, scale: CGFloat) {
    bounds = CGRect(origin: .zero, size: size)
    cornerRadius = size.height / 2
    guard let backdrop, let glass, let edge else { return }
    for layer in [backdrop, limitLayer, sideLayer] {
      layer.frame = bounds
      layer.contentsScale = scale
    }
    glass.fit(bounds, scale: scale)
    edge.fit(bounds, scale: scale)
    sideLayer.cornerRadius = cornerRadius
    limitLayer.backgroundColor = CGColor(gray: look.brightnessLimit, alpha: 1)
    backdrop.filters = Self.makeGlassFilter(look, height: size.height).map { [$0] }
    edge.field.isHidden = edge.field.filters == nil || look.edgeLight == 0
    edge.field.setValue(Self.makeEdgeEffect(amount: look.edgeLight), forKey: "effect")
  }

  private static func makeGlassFilter(_ look: CapsuleLook, height: Double) -> NSObject? {
    guard let filter = makeFilter("glassBackground") else { return nil }
    let black = (1 - look.transparency) * look.tint
    let values: [String: Any] = [
      "inputSourceSublayerName": shapeName,
      "inputInnerRefractionAmount": -height * maxBend * look.refraction,
      "inputInnerRefractionHeight": height * depth,
      "inputRefractionDistance0": -1,
      "inputRefractionDistance1": 0,
      "inputOuterRefractionAmount": 0,
      "inputBleedOpacity": 0,
      "inputBlurRadius": look.blur,
      "inputBlurOpacity0": 1,
      "inputBlurOpacity1": 1,
      "inputBlurOpacity2": 1,
      "inputBlurOpacity3": 1,
      "inputFaceOpacity": 1,
      "inputFaceColorMatrixWhite": look.transparency + black,
      "inputFaceColorMatrixBlack": black,
      "inputFaceColorMatrixSaturation": look.saturation,
      "inputFaceColorMatrixFillColor": CGColor(gray: 0, alpha: 0),
      "inputFaceColorMatrixMaxLuma": 1,
      "inputFaceColorMatrixMaxLumaSDR": 1,
      "inputMaxHeadroom": 1,
      "inputClamp": 1,
    ]
    for (key, value) in values { filter.setValue(value, forKey: key) }
    return filter
  }

  private static func makeEdgeFilter() -> NSObject? {
    let filter = makeFilter("vibrantColorMatrix")
    filter?.setValue(
      NSValue(bytes: edgeMatrix, objCType: "{CAColorMatrix=ffffffffffffffffffff}"),
      forKey: "inputColorMatrix")
    return filter
  }

  private static func makeEdgeEffect(amount: Double) -> NSObject? {
    guard let type = NSClassFromString("CASDFKeyFillHighlightEffect") as? NSObject.Type
    else { return nil }
    let effect = type.init()
    let values: [String: Any] = [
      "keyColor": CGColor(gray: 1, alpha: 1),
      "keyHeight": edgeHeight,
      "keyAngle": 0,
      "keySpread": edgeSpread,
      "keyAmount": amount,
      "fillColor": CGColor(gray: 1, alpha: 1),
      "fillHeight": edgeHeight,
      "fillAngle": Double.pi,
      "fillSpread": edgeSpread,
      "fillAmount": amount,
      "diffuseHeightScale": 8,
      "diffuseAmountScale": 0.15,
      "diffuseSpreadScale": 0.65,
      "curvature": 0.75,
    ]
    for (key, value) in values {
      let setter = "set\(key.prefix(1).uppercased())\(key.dropFirst()):"
      guard effect.responds(to: NSSelectorFromString(setter)) else { return nil }
      effect.setValue(value, forKey: key)
    }
    return effect
  }

  private static func make(_ name: String) -> CALayer? {
    (NSClassFromString(name) as? CALayer.Type)?.init()
  }

  private static func makeFilter(_ name: String) -> NSObject? {
    let selector = NSSelectorFromString("filterWithType:")
    guard let type = NSClassFromString("CAFilter") as? NSObject.Type, type.responds(to: selector)
    else { return nil }
    return type.perform(selector, with: name)?.takeUnretainedValue() as? NSObject
  }
}
