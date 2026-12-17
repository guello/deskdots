import Testing

@testable import Deskdots

struct SlideTests {
  private let all = Set(0..<Slide.slots)

  @Test func desktopThatComesIntoViewIsTheTarget() {
    let fromTheRight = Slide(from: [0], to: [0, 1], on: 2)
    #expect(fromTheRight == Slide(position: 1.25, isForward: true))
    #expect(fromTheRight?.target == 2)
    let fromTheLeft = Slide(from: [], to: [6, 7], on: 1)
    #expect(fromTheLeft == Slide(position: 1.75, isForward: false))
    #expect(fromTheLeft?.target == 1)
  }

  @Test func desktopThatLeavesGivesItsNeighbor() {
    #expect(Slide(from: all, to: Set(2..<8), on: 1)?.target == 2)
    #expect(Slide(from: all, to: Set(0..<6), on: 1)?.target == 0)
  }

  @Test func slideThatGoesBackEndsAtItsStart() {
    let back = Slide(from: [0], to: [], on: 2)
    #expect(back == Slide(position: 1, isForward: false))
    #expect(back?.isBetweenDesktops == false)
  }

  @Test func lastDesktopInViewEndsTheSlide() {
    let end = Slide(from: Set(0..<7), to: all, on: 2)
    #expect(end == Slide(position: 2, isForward: true))
    #expect(end?.isBetweenDesktops == false)
  }

  @Test func restAndCoveredWindowsAreNoSlide() {
    #expect(Slide(from: all, to: [], on: 1) == nil)
    #expect(Slide(from: [], to: all, on: 1) == nil)
    #expect(Slide(from: all, to: all.subtracting([3]), on: 1) == nil)
    #expect(Slide(from: [0, 1], to: [0, 1], on: 1) == nil)
  }

  @Test func heldSlideChangesTheDotPastTheMiddle() {
    #expect(Slide(position: 1.375, isForward: true).target(from: 1, isHeld: true) == 1)
    #expect(Slide(position: 1.625, isForward: true).target(from: 1, isHeld: true) == 2)
    #expect(Slide(position: 1.625, isForward: false).target(from: 2, isHeld: true) == 2)
    #expect(Slide(position: 1.375, isForward: false).target(from: 2, isHeld: true) == 1)
  }

  @Test func heldSlideKeepsTheDotThatIsAhead() {
    #expect(Slide(position: 1.25, isForward: true).target(from: 2, isHeld: true) == 2)
    #expect(Slide(position: 1.75, isForward: false).target(from: 1, isHeld: true) == 1)
  }

  @Test func freeSlideGoesWhereItMoves() {
    #expect(Slide(position: 1.125, isForward: true).target(from: 1, isHeld: false) == 2)
    #expect(Slide(position: 1.875, isForward: false).target(from: 2, isHeld: false) == 1)
  }
}
