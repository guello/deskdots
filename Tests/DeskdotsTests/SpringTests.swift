import Testing

@testable import Deskdots

struct SpringTests {
  private func run(_ spring: inout Spring, seconds: Double, fps: Double) -> Double {
    var peak = spring.value
    for _ in 0..<Int(seconds * fps) {
      spring.step(1 / fps)
      peak = max(peak, spring.value)
    }
    return peak
  }

  @Test(arguments: [0.05, 0.3, 1.5], [0, 0.6]) func settlesOnTheTarget(
    duration: Double, bounce: Double
  ) {
    var spring = Spring(0)
    spring.animate(to: 1, duration: duration, bounce: bounce)
    let peak = run(&spring, seconds: 12, fps: 30)
    #expect(spring.isSettled)
    #expect(spring.value == 1)
    #expect(peak < 1.5)
  }

  @Test func waitsForTheDelay() {
    var spring = Spring(0)
    spring.animate(to: 1, duration: 0.3, delay: 0.2)
    _ = run(&spring, seconds: 0.1, fps: 120)
    #expect(spring.value == 0)
    #expect(!spring.isSettled)
    _ = run(&spring, seconds: 3, fps: 120)
    #expect(spring.isSettled)
  }

  @Test func noDurationJumps() {
    var spring = Spring(0)
    spring.animate(to: 1, duration: 0)
    #expect(spring.isSettled)
    #expect(spring.value == 1)
  }
}
