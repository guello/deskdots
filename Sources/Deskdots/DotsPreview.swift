#if TUNING
  import AppKit
  import SwiftUI

  struct DotsPreview: NSViewRepresentable {
    static let zoom: CGFloat = 2

    let looks: [DotLook]
    let height: Double
    let diameter: Double
    let spacing: CGFloat

    func makeNSView(context: Context) -> PreviewView { PreviewView() }

    func updateNSView(_ view: PreviewView, context: Context) {
      view.looks = looks
      view.height = height
      view.diameter = diameter
      view.spacing = spacing
      view.needsLayout = true
    }

    final class PreviewView: NSView {
      var looks: [DotLook] = []
      var height = 0.0
      var diameter = 0.0
      var spacing: CGFloat = 0
      private let capsule = NSGlassEffectView()
      private let row = NSView()
      private var dots: [DotLayer] = []

      override func makeBackingLayer() -> CALayer { CALayer() }

      override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        row.wantsLayer = true
        for view in [capsule, row] { addSubview(view) }
      }

      @available(*, unavailable)
      required init?(coder: NSCoder) { fatalError() }

      override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let scale = (window?.backingScaleFactor ?? 2) * DotsPreview.zoom
        let glassHeight = height * DotsPreview.zoom
        capsule.frame = bounds.insetBy(dx: glassHeight / 4, dy: (bounds.height - glassHeight) / 2)
        capsule.cornerRadius = glassHeight / 2
        row.frame = bounds
        while dots.count < looks.count {
          let dot = DotLayer()
          row.layer?.addSublayer(dot)
          dots.append(dot)
        }
        let pitch = (bounds.width + spacing) / CGFloat(max(looks.count, 1))
        for (index, look) in looks.enumerated() {
          dots[index].render(look, diameter: diameter, scale: scale)
          dots[index].position = CGPoint(
            x: pitch * (CGFloat(index) + 0.5) - spacing / 2, y: bounds.midY)
          dots[index].transform = CATransform3DMakeScale(DotsPreview.zoom, DotsPreview.zoom, 1)
        }
        CATransaction.commit()
      }
    }
  }
#endif
