import Testing

@testable import Deskdots

@MainActor struct SlideTrackerTests {
  private let all = Set(0..<8)

  @Test func fullEdgeIsTheDesktopItself() {
    #expect(SlideTracker.position(of: all, changed: 3, on: 1) == 1)
  }

  @Test func leftPartMeansThatTheDesktopIsOnTheRight() {
    #expect(SlideTracker.position(of: [0, 1], changed: 1, on: 1) == 0.1875)
    #expect(SlideTracker.position(of: [0, 1], changed: 2, on: 1) == 0.3125)
  }

  @Test func rightPartMeansThatTheDesktopIsOnTheLeft() {
    #expect(SlideTracker.position(of: [6, 7], changed: 6, on: 1) == 1.8125)
    #expect(SlideTracker.position(of: [6, 7], changed: 5, on: 1) == 1.6875)
  }

  @Test func coveredWindowsGiveNoPosition() {
    #expect(SlideTracker.position(of: [], changed: 0, on: 1) == nil)
    #expect(SlideTracker.position(of: all.subtracting([3]), changed: 3, on: 1) == nil)
    #expect(SlideTracker.position(of: [0, 1], changed: 6, on: 1) == nil)
  }
}
