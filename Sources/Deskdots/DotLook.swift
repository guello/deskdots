import AppKit

struct DotColor: Equatable {
  var red = 1.0
  var green = 1.0
  var blue = 1.0
  var opacity = 1.0

  var nsColor: NSColor { NSColor(srgbRed: red, green: green, blue: blue, alpha: opacity) }

  static func gray(_ white: Double, _ opacity: Double) -> DotColor {
    DotColor(red: white, green: white, blue: white, opacity: opacity)
  }
}

struct DotLook: Equatable {
  var fill: DotColor
  var size = 1.0
  var border: DotColor
  var borderWidth = 0.5
  var shadow: DotColor
  var shadowBlur = 0.5
  var glass = 0.0
  var glassBlur = 0.5
  var rim = 0.0

  func reach(diameter: Double) -> Double {
    diameter * size / 2 + (shadow.opacity > 0 ? shadowBlur * 3 : 0)
  }
}
