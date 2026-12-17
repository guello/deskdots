import Foundation

struct Spring {
  private static let substep = 1.0 / 480
  private static let threshold = 0.002
  private static let speedThreshold = 0.05

  private(set) var value: Double
  private(set) var target: Double
  private var velocity: Double = 0
  private var duration: Double = 0.3
  private var bounce: Double = 0

  init(_ value: Double) {
    self.value = value
    target = value
  }

  var isSettled: Bool { value == target && velocity == 0 }

  private mutating func set(_ value: Double) {
    self.value = value
    target = value
    velocity = 0
  }

  mutating func animate(to target: Double, duration: Double, bounce: Double = 0) {
    guard duration > 0 else { return set(target) }
    self.target = target
    self.duration = duration
    self.bounce = bounce
  }

  mutating func step(_ interval: Double) {
    guard interval > 0, !isSettled else { return }
    var remaining = interval
    let stiffness = pow(2 * .pi / duration, 2)
    let damping = 4 * .pi * (1 - bounce) / duration
    while remaining > 0 {
      let step = min(remaining, Self.substep)
      velocity += (-stiffness * (value - target) - damping * velocity) * step
      value += velocity * step
      remaining -= step
    }
    if abs(value - target) < Self.threshold && abs(velocity) < Self.speedThreshold {
      value = target
      velocity = 0
    }
  }
}
