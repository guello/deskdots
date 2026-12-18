import Testing

@testable import Deskdots

@MainActor struct DotsStyleTests {
  @Test func customUsesTheTunedValues() {
    let style = DotsStyle()
    style.drop = 12
    style.hideBounce = 0.1
    #expect(style.curve.drop == 12)
    #expect(style.curve.hideBounce == 0.1)
  }

  @Test func aPresetIgnoresTheTunedValues() {
    let style = DotsStyle()
    style.drop = 12
    style.entry = .popover
    #expect(style.curve == EntryMotion.popover.preset)
  }
}
