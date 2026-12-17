import QuartzCore
import Testing

@testable import Deskdots

struct GlassFlexTests {
  private let rest = CGRect(x: 0, y: 0, width: 100, height: 30)

  @Test func glassAtRestMovesNoDot() {
    let transform = GlassFlex(rest: rest, flexed: rest).transform(at: 20)
    #expect(CATransform3DIsIdentity(transform))
  }

  @Test func dotKeepsItsPlaceInTheStretchedGlass() {
    let flexed = CGRect(x: -4, y: -3, width: 110, height: 36)
    let transform = GlassFlex(rest: rest, flexed: flexed).transform(at: 20)
    #expect(abs(transform.m11 - 1.1) < 1e-9)
    #expect(abs(transform.m22 - 1.2) < 1e-9)
    #expect(abs(transform.m41 - 3) < 1e-9)
    #expect(abs(transform.m42) < 1e-9)
  }

  @Test func growthOfOneKeepsTheGlassOfMacOS() {
    let flex = GlassFlex(rest: rest, flexed: CGRect(x: -4, y: -3, width: 110, height: 36))
    let layer = CALayer()
    layer.bounds = rest
    let correction = flex.grown(by: 1).correction(of: flex, in: layer)
    #expect(abs(correction.m11 - 1) < 1e-9)
    #expect(abs(correction.m41) < 1e-9)
  }

  @Test(arguments: [CGPoint.zero, CGPoint(x: 0.5, y: 0.5)])
  func correctedGlassHasTheWantedFrame(anchor: CGPoint) {
    let flexed = CGRect(x: -4, y: -3, width: 110, height: 36)
    let flex = GlassFlex(rest: rest, flexed: flexed)
    let layer = CALayer()
    layer.bounds = rest
    layer.anchorPoint = anchor
    let correction = flex.grown(by: 3).correction(of: flex, in: layer)
    let origin = CGPoint(x: anchor.x * rest.width, y: anchor.y * rest.height)
    let frame = flexed.offsetBy(dx: -origin.x, dy: -origin.y)
      .applying(CATransform3DGetAffineTransform(correction))
      .offsetBy(dx: origin.x, dy: origin.y)
    #expect(abs(frame.width - 130) < 1e-9)
    #expect(abs(frame.height - 48) < 1e-9)
    #expect(abs(frame.midX - 53) < 1e-9)
    #expect(abs(frame.midY - 15) < 1e-9)
  }

  @Test func emptyGlassMovesNoDot() {
    #expect(CATransform3DIsIdentity(GlassFlex(rest: .zero, flexed: rest).transform(at: 20)))
  }
}
