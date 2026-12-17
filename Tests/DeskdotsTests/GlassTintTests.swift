import Foundation
import Testing

@testable import Deskdots

@MainActor struct GlassTintTests {
  @Test func aChosenValueWinsUntilAutoReturns() {
    GlassTint.use(nil)
    let system = UserDefaults.standard.glassTintAmount
    let chosen = system < 0.5 ? 0.9 : 0.1
    #expect(GlassTint.isAuto)
    GlassTint.use(chosen)
    #expect(!GlassTint.isAuto)
    #expect(UserDefaults.standard.glassTintAmount == chosen)
    GlassTint.use(nil)
    #expect(GlassTint.isAuto)
    #expect(UserDefaults.standard.glassTintAmount == system)
  }
}
