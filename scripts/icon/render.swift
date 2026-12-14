import AppKit

let size: CGFloat = 1024
let body = CGRect(x: 100, y: 100, width: 824, height: 824)
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func gray(_ level: CGFloat, _ alpha: CGFloat = 1) -> CGColor {
  CGColor(srgbRed: level / 255, green: level / 255, blue: level / 255, alpha: alpha)
}

func fill(_ context: CGContext, _ path: CGPath, top: CGFloat, bottom: CGFloat, from topY: CGFloat, to bottomY: CGFloat) {
  context.saveGState()
  context.addPath(path)
  context.clip(using: .evenOdd)
  let gradient = CGGradient(colorsSpace: space, colors: [gray(top), gray(bottom)] as CFArray, locations: nil)!
  context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: size - topY), end: CGPoint(x: 0, y: size - bottomY), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
  context.restoreGState()
}

func rect(_ minX: CGFloat, _ minY: CGFloat, _ maxX: CGFloat, _ maxY: CGFloat) -> CGRect {
  CGRect(x: minX, y: size - maxY, width: maxX - minX, height: maxY - minY)
}

let context = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
let zoom = size / body.width
context.translateBy(x: size / 2, y: size / 2)
context.scaleBy(x: zoom, y: zoom)
context.translateBy(x: -size / 2, y: -size / 2)

fill(context, CGPath(rect: body.insetBy(dx: -40, dy: -40), transform: nil), top: 10, bottom: 2, from: body.minY, to: body.maxY)

let stroke: CGFloat = 36
let outer = rect(243, 302, 781, 722)
let inner = outer.insetBy(dx: stroke, dy: stroke)
let frame = CGMutablePath()
frame.addRoundedRect(in: outer, cornerWidth: 87, cornerHeight: 87)
frame.addRoundedRect(in: inner, cornerWidth: 87 - stroke, cornerHeight: 87 - stroke)
frame.addRect(rect(inner.minX, 379, inner.maxX, 411))
frame.addRoundedRect(in: rect(342, 575, 683, 649), cornerWidth: 16, cornerHeight: 16)
fill(context, frame, top: 255, bottom: 199, from: 302, to: 722)

let dot: CGFloat = 38
let pitch: CGFloat = 68
let dotY: CGFloat = 470
for index in -1...1 {
  let center = 512 + CGFloat(index) * pitch
  let path = CGPath(ellipseIn: rect(center - dot / 2, dotY - dot / 2, center + dot / 2, dotY + dot / 2), transform: nil)
  if index == 0 {
    fill(context, path, top: 255, bottom: 236, from: dotY - dot / 2, to: dotY + dot / 2)
  } else {
    context.addPath(path)
    context.setFillColor(gray(255, 0.34))
    context.fillPath()
  }
}

let image = context.makeImage()!
let rep = NSBitmapImageRep(cgImage: image)
try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
