import Foundation
import Observation

@MainActor @Observable final class PageDotsStyle {
  var dot: Double = 7
  var spacing: Double = 8
  var notchGap: Double = 6
  var hoverScale: Double = 1.15
  var currentOpacity: Double = 0.95
  var otherOpacity: Double = 0.42
  var shade: Double = 0.14
  var edge: Double = 0.1
  var currentEdge: Double = 0.28
  var shadow: Double = 0.15
  var appearDuration: Double = 0.42
  var appearBounce: Double = 0.22
  var drop: Double = 8
  var stagger: Double = 0.025
  var changeDuration: Double = 0.3
  var hideDuration: Double = 0.35
  var linger: Double = 2

  func rowWidth(count: Int) -> Double {
    Double(count) * dot + Double(max(count - 1, 0)) * spacing
  }
}
