import Carbon.HIToolbox
import CoreGraphics
import Testing

@testable import Deskdots

struct MissionControlShortcutTests {
  private func table(_ id: Int, enabled: Bool = true, _ parameters: [Int]) -> [String: Any] {
    [String(id): ["enabled": enabled, "value": ["parameters": parameters]] as [String: Any]]
  }

  @Test func missingArrowsUseTheDefaults() {
    #expect(
      MissionControlShortcut.read(all: nil, id: MissionControlShortcut.nextDesktop)?.keyCode
        == CGKeyCode(kVK_RightArrow))
    #expect(
      MissionControlShortcut.read(all: [:], id: MissionControlShortcut.previousDesktop)?.keyCode
        == CGKeyCode(kVK_LeftArrow))
  }

  @Test func missingOrDisabledNumbersAreOff() {
    let id = MissionControlShortcut.firstDesktop
    #expect(MissionControlShortcut.read(all: [:], id: id) == nil)
    #expect(
      MissionControlShortcut.read(all: table(id, enabled: false, [65535, 18, 262144]), id: id)
        == nil)
  }

  @Test func changedShortcutsAreRead() {
    let id = MissionControlShortcut.firstDesktop
    let shortcut = MissionControlShortcut.read(all: table(id, [65535, 18, 262144]), id: id)
    #expect(shortcut?.keyCode == 18)
    #expect(shortcut?.flags == .maskControl)
  }

  @Test func damagedEntriesAreOff() {
    let id = MissionControlShortcut.firstDesktop
    #expect(MissionControlShortcut.read(all: table(id, [65535, 18]), id: id) == nil)
    #expect(MissionControlShortcut.read(all: table(id, [65535, -1, 262144]), id: id) == nil)
    #expect(MissionControlShortcut.read(all: table(id, [65535, 70000, 262144]), id: id) == nil)
    #expect(MissionControlShortcut.read(all: table(id, [65535, 18, -1]), id: id) == nil)
  }
}
