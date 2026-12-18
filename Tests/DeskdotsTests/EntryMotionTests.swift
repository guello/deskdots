import Foundation
import Testing

@testable import Deskdots

@MainActor struct EntryMotionTests {
  private func spring(duration: Double, bounce: Double) -> (stiffness: Double, damping: Double) {
    (pow(2 * .pi / duration, 2), 4 * .pi * (1 - bounce) / duration)
  }

  @Test func popoverMatchesTheSpringsOfMacOS() throws {
    let curve = try #require(EntryMotion.popover.preset)
    let appear = spring(duration: curve.appearDuration, bounce: curve.appearBounce)
    let hide = spring(duration: curve.hideDuration, bounce: curve.hideBounce)
    #expect(abs(appear.stiffness - 385.53142) < 0.01)
    #expect(abs(appear.damping - 31.41593) < 0.01)
    #expect(abs(hide.stiffness - 322.2728) < 0.01)
    #expect(abs(hide.damping - 30.51833) < 0.01)
    #expect(curve.drop == 0)
  }

  @Test func onlyCustomUsesTheTunedValues() {
    #expect(EntryMotion.allCases.filter { $0.preset == nil } == [.custom])
  }

  @Test func eachPresetFieldHasATunable() throws {
    let names = try #require(
      TunableSection.shared.first { $0.id == TunableSection.entryTitle }?.items.map(\.name))
    #expect(names.allSatisfy { EntryCurve.field(named: $0) != nil })
  }
}
