import Testing

@testable import Deskdots

@MainActor struct TunableTests {
  @Test func eachTunableHasItsOwnName() {
    let names = Tunable.all.map(\.name)
    #expect(Set(names).count == names.count)
  }

  @Test func aThemeKeepsItsOwnValues() throws {
    let style = DotsStyle()
    let opacity = try #require(Tunable.all.first { $0.name == "dark.active.fill.opacity" })
    style[keyPath: opacity.keyPath] = 0.25
    #expect(style.dark.active.fill.opacity == 0.25)
    #expect(style.light == .light)
  }
}
