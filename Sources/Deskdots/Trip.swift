struct Trip {
  static let pace = 0.15
  static let reportDelay = 0.3

  let displayID: String
  var goal: Int
  private(set) var expected: Int
  private var steppedAt = -Double.infinity

  init(displayID: String, from start: Int, to goal: Int) {
    self.displayID = displayID
    self.goal = goal
    expected = start
  }

  mutating func step(from index: Int, reported: Int, count: Int, at time: Double)
    -> MoveDestination?
  {
    expected = index
    guard goal != index else { return nil }
    let isForward = goal > index
    guard reported != (isForward ? count - 1 : 0) else { return nil }
    expected += isForward ? 1 : -1
    steppedAt = time
    return isForward ? .next : .previous
  }

  func delay(at index: Int, isMoving: Bool, time: Double) -> Double? {
    let elapsed = time - steppedAt
    if index == expected { return index == goal ? nil : max(Self.pace - elapsed, 0) }
    return isMoving || elapsed < Self.pace ? nil : Self.pace
  }

  func isLate(at time: Double) -> Bool { time - steppedAt > Self.reportDelay }
}
