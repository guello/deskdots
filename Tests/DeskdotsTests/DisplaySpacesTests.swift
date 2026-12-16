import Testing

@testable import Deskdots

private func display(_ id: String, _ spaces: [Int], fullScreen: Set<Int> = [], current: Int)
  -> DisplaySpaces
{
  DisplaySpaces(
    id: id, spaces: spaces.map { Space(id: $0, isFullScreen: fullScreen.contains($0)) },
    currentID: current)
}

struct DisplaySpacesTests {
  private let first = display("A", [1, 2, 3], fullScreen: [2], current: 1)
  private let second = display("B", [4, 5], current: 5)
  private var displays: [DisplaySpaces] { [first, second] }

  @Test func numbersCountOverAllDisplaysWithoutFullScreenSpaces() {
    #expect(displays.desktopNumber(of: 1) == 0)
    #expect(displays.desktopNumber(of: 2) == nil)
    #expect(displays.desktopNumber(of: 3) == 1)
    #expect(displays.desktopNumber(of: 4) == 2)
    #expect(displays.desktopNumber(of: 5) == 3)
  }

  @Test func arrowsStopAtTheEnds() {
    #expect(displays.target(of: .previous, on: first) == nil)
    #expect(displays.target(of: .next, on: first)?.id == 2)
    #expect(displays.target(of: .previous, on: second)?.id == 4)
    #expect(displays.target(of: .next, on: second) == nil)
  }

  @Test func numberedMovesStayOnTheirDisplay() {
    #expect(displays.target(of: .desktop(0), on: first) == nil)
    #expect(displays.target(of: .desktop(1), on: first)?.id == 3)
    #expect(displays.target(of: .desktop(2), on: first) == nil)
    #expect(displays.target(of: .desktop(2), on: second)?.id == 4)
    #expect(displays.target(of: .desktop(8), on: second) == nil)
  }
}
