import Testing

@testable import Deskdots

struct TripTests {
  private func arrow(_ step: MoveDestination?) -> Int? {
    switch step {
    case .next: 1
    case .previous: -1
    default: nil
    }
  }

  @Test func nextStepWaitsForTheMeasuredDesktop() {
    var trip = Trip(displayID: "A", from: 1, to: 3)
    #expect(arrow(trip.step(from: 1, reported: 1, count: 4, at: 0)) == 1)
    #expect(trip.delay(at: 1, isMoving: true, time: 0.05) == nil)
    #expect(trip.delay(at: 2, isMoving: true, time: 0.05) == Trip.pace - 0.05)
    #expect(arrow(trip.step(from: 2, reported: 1, count: 4, at: 0.15)) == 1)
    #expect(trip.delay(at: 2, isMoving: true, time: 0.2) == nil)
    #expect(trip.delay(at: 3, isMoving: true, time: 0.25) == nil)
    #expect(trip.step(from: 3, reported: 1, count: 4, at: 0.3) == nil)
  }

  @Test func ignoredPressIsPostedAgain() {
    var trip = Trip(displayID: "A", from: 0, to: 2)
    _ = trip.step(from: 0, reported: 0, count: 3, at: 0)
    _ = trip.step(from: 1, reported: 0, count: 3, at: 0.15)
    #expect(trip.delay(at: 1, isMoving: false, time: 0.2) == nil)
    #expect(trip.delay(at: 1, isMoving: false, time: 0.5) == Trip.pace)
    #expect(arrow(trip.step(from: 1, reported: 0, count: 3, at: 0.65)) == 1)
  }

  @Test func newGoalTurnsTheTripAround() {
    var trip = Trip(displayID: "A", from: 1, to: 3)
    _ = trip.step(from: 1, reported: 1, count: 4, at: 0)
    trip.goal = 1
    #expect(trip.delay(at: 2, isMoving: true, time: 0.1) != nil)
    #expect(arrow(trip.step(from: 2, reported: 1, count: 4, at: 0.15)) == -1)
  }

  @Test func reportedEndBlocksTheStep() {
    var back = Trip(displayID: "A", from: 1, to: 0)
    #expect(back.step(from: 1, reported: 0, count: 4, at: 0) == nil)
    #expect(arrow(back.step(from: 1, reported: 1, count: 4, at: 1)) == -1)
    var forward = Trip(displayID: "A", from: 2, to: 3)
    #expect(forward.step(from: 2, reported: 3, count: 4, at: 0) == nil)
  }
}
