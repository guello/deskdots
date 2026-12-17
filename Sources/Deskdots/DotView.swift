import AppKit

final class DotView: NSView {
  let dot = DotLayer()

  init() {
    super.init(frame: .zero)
    wantsLayer = true
    layer?.addSublayer(dot)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }
}
