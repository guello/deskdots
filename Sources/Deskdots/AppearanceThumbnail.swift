import SwiftUI

struct AppearanceThumbnail: View {
  static let size = CGSize(width: 67, height: 44)
  static let cornerRadius: CGFloat = 5

  private static let lights = [
    Theme.light: [0xF57C73, 0xF8C916, 0x26CE3E], .dark: [0xE76157, 0xDFB201, 0x0CB424],
  ]

  let theme: Theme

  var body: some View {
    ZStack(alignment: .topLeading) {
      ThumbnailWallpaper(theme: theme)
      Image(systemName: "apple.logo")
        .font(.system(size: 3.6))
        .foregroundStyle(.white)
        .frame(width: 7, height: 5.5)
        .background(.white.opacity(0.22), in: .capsule)
        .offset(x: 1.5, y: 1.5)
      dots.offset(x: 1.5, y: 8)
      window.offset(x: 16, y: 23.5)
    }
    .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
    .clipShape(shape)
    .overlay { shape.strokeBorder(.black.opacity(0.12), lineWidth: 0.5) }
  }

  private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Self.cornerRadius) }

  private var dots: some View {
    HStack(spacing: 3.5) {
      ForEach([0.35, 1, 0.35], id: \.self) { opacity in
        Circle()
          .fill(theme == .light ? .black : .white)
          .opacity(opacity)
          .frame(width: 4, height: 4)
      }
    }
    .frame(width: 30, height: 12)
    .background(Color(hex: theme == .light ? 0xABCCEC : 0x131E7E), in: .capsule)
    .overlay {
      Capsule().strokeBorder(.white.opacity(theme == .light ? 0.45 : 0.15), lineWidth: 0.5)
    }
    .compositingGroup()
    .shadow(color: .black.opacity(0.3), radius: 1, y: 0.5)
  }

  private var window: some View {
    let isLight = theme == .light
    return UnevenRoundedRectangle(topLeadingRadius: 8)
      .fill(
        LinearGradient(
          colors: isLight ? [Color(hex: 0xE4E4E4), .white] : [Color(hex: 0x0C0C0C)],
          startPoint: .topLeading, endPoint: .center)
      )
      .overlay(alignment: .topLeading) {
        UnevenRoundedRectangle(topLeadingRadius: 6)
          .fill(
            LinearGradient(
              colors: (isLight ? [0xDEE1E4, 0xF5F7F9] : [0x061030, 0x050A18]).map(Color.init(hex:)),
              startPoint: .topLeading, endPoint: .center)
          )
          .stroke(.black.opacity(isLight ? 0.08 : 0.8), lineWidth: 0.5)
          .padding([.top, .leading], 2.5)
      }
      .overlay(alignment: .topLeading) {
        HStack(spacing: 4) {
          ForEach(Self.lights[theme] ?? [], id: \.self) { color in
            Circle().fill(Color(hex: color)).frame(width: 6, height: 6)
          }
        }
        .offset(x: 9, y: 9)
      }
      .frame(width: 60, height: 30)
      .compositingGroup()
      .shadow(color: .black.opacity(0.25), radius: 1.5)
  }
}

private struct ThumbnailWallpaper: View {
  private struct Palette {
    let sky: [Int]
    let line: Int
    let fold: [Int]
    let band: [Int]
    let sheet: [Int]
    let shore: [Int]
  }

  private static let light = Palette(
    sky: [0xC8C4C2, 0xD3CAB0, 0xD6CCAA, 0xA9ABB5], line: 0x7FA0CC, fold: [0x9DB9BF, 0x8DB5B4],
    band: [0x0A4FC0, 0x002BA2, 0x0059B5, 0x0045BA, 0x017ECB, 0x0050C4],
    sheet: [0x7ABAD3, 0x5BA0D1, 0x3577C8], shore: [0x5E98CA, 0x2474C4, 0x7CA5BE])
  private static let dark = Palette(
    sky: [0x3E2EAA, 0x5440BA, 0x5A58C2, 0x404CA4], line: 0x7C86C4, fold: [0x666CCB, 0x4A5BCC],
    band: [0x0A1C70, 0x00064C, 0x0A256C, 0x000752, 0x042C9C, 0x001C80],
    sheet: [0x5E7DB4, 0x3D65B9, 0x0141AD], shore: [0x2A4CA4, 0x0137A5, 0x5266BA])

  let theme: Theme

  var body: some View {
    let palette = theme == .light ? Self.light : Self.dark
    Canvas { context, size in
      let bounds = Path(CGRect(origin: .zero, size: size))
      context.fill(bounds, with: gradient(palette.sky, from: (0, 0), to: (0, 26)))
      context.fill(
        Self.path([(33, -1), (25, 7), (11, 21), (0, 30), (67, 30), (67, -1)]),
        with: gradient(palette.fold, from: (20, 0), to: (50, 0)))
      context.drawLayer { layer in
        layer.addFilter(.blur(radius: 0.8))
        layer.fill(
          Self.path([
            (-4, 24), (0, 22.5), (15, 17), (26, 12.5), (42, 6), (56, 1), (60, -4), (72, -4),
            (72, 50), (-4, 50),
          ]), with: gradient(palette.band, from: (0, 28), to: (64, 2)))
        layer.fill(
          Self.path([
            (30, 24), (37, 20), (40, 14), (43, 12), (54, 9), (72, 6.5), (72, 50), (30, 50),
          ]), with: gradient(palette.sheet, from: (44, 10), to: (62, 27)))
        layer.fill(
          Self.path([(-4, 32), (0, 31), (16, 25.5), (30, 23), (30, 50), (-4, 50)]),
          with: gradient(palette.shore, from: (8, 28), to: (4, 43)))
      }
      context.stroke(
        Self.path([(33, -1), (25, 7), (11, 21), (0, 30)], isClosed: false),
        with: .color(Color(hex: palette.line)), lineWidth: 0.5)
    }
  }

  private func gradient(
    _ colors: [Int], from start: (CGFloat, CGFloat), to end: (CGFloat, CGFloat)
  ) -> GraphicsContext.Shading {
    .linearGradient(
      Gradient(colors: colors.map(Color.init(hex:))), startPoint: CGPoint(x: start.0, y: start.1),
      endPoint: CGPoint(x: end.0, y: end.1))
  }

  private static func path(_ points: [(CGFloat, CGFloat)], isClosed: Bool = true) -> Path {
    let points = points.map { CGPoint(x: $0.0, y: $0.1) }
    return Path { path in
      path.move(to: points[0])
      for (point, next) in zip(points.dropFirst(), points.dropFirst(2)) {
        path.addQuadCurve(
          to: CGPoint(x: (point.x + next.x) / 2, y: (point.y + next.y) / 2), control: point)
      }
      path.addLine(to: points[points.count - 1])
      if isClosed { path.closeSubpath() }
    }
  }
}

extension Color {
  fileprivate init(hex: Int) {
    let channel = { (shift: Int) in Double((hex >> shift) & 0xFF) / 255 }
    self.init(.sRGB, red: channel(16), green: channel(8), blue: channel(0))
  }
}
