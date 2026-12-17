#if TUNING
  import AppKit
  import SwiftUI

  struct DotsPreview: NSViewRepresentable {
    static let zoom: CGFloat = 2

    let looks: [DotLook]
    let capsule: CapsuleLook
    let diameter: Double
    let spacing: CGFloat

    func makeNSView(context: Context) -> PreviewView { PreviewView() }

    func updateNSView(_ view: PreviewView, context: Context) {
      view.looks = looks
      view.look = capsule
      view.diameter = diameter
      view.spacing = spacing
      view.needsLayout = true
    }

    final class PreviewView: NSView {
      var looks: [DotLook] = []
      var look = CapsuleLook()
      var diameter = 0.0
      var spacing: CGFloat = 0
      private let capsule = CapsuleLayer()
      private var dots: [DotLayer] = []

      override func makeBackingLayer() -> CALayer { CALayer() }

      override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.addSublayer(capsule)
      }

      @available(*, unavailable)
      required init?(coder: NSCoder) { fatalError() }

      override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let scale = (window?.backingScaleFactor ?? 2) * DotsPreview.zoom
        let size = CGSize(
          width: bounds.width / DotsPreview.zoom - look.height / 2, height: look.height)
        capsule.render(look, size: size, scale: scale)
        capsule.position = CGPoint(x: bounds.midX, y: bounds.midY)
        capsule.transform = CATransform3DMakeScale(DotsPreview.zoom, DotsPreview.zoom, 1)
        while dots.count < looks.count {
          let dot = DotLayer()
          layer?.addSublayer(dot)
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
