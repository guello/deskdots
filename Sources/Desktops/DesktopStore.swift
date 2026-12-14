import AppKit
import Observation
import ServiceManagement
import SkyLight

@MainActor @Observable final class DesktopStore {
  private(set) var displays: [DisplaySpaces] = SpaceReader.read()

  var showsDots: Bool {
    didSet { UserDefaults.standard.set(showsDots, forKey: "showsDots") }
  }

  private(set) var opensAtLogin = SMAppService.mainApp.status == .enabled
  private(set) var isTrusted = WindowMover.isTrusted

  @ObservationIgnored private var lastCurrent: [String: Int] = [:]

  init() {
    showsDots = UserDefaults.standard.object(forKey: "showsDots") as? Bool ?? true
    lastCurrent = Dictionary(displays.map { ($0.id, $0.currentID) }, uniquingKeysWith: { first, _ in first })
  }

  var activeDisplay: DisplaySpaces? {
    let identifier = SLSCopyActiveMenuBarDisplayIdentifier(CGSMainConnectionID()) as String?
    return displays.first { $0.id == identifier } ?? displays.first
  }

  func reload() {
    let fresh = SpaceReader.read()
    if fresh != displays { displays = fresh }
  }

  func refresh() -> [DisplaySpaces] {
    reload()
    let changed = displays.filter { lastCurrent[$0.id] != nil && lastCurrent[$0.id] != $0.currentID }
    lastCurrent = Dictionary(displays.map { ($0.id, $0.currentID) }, uniquingKeysWith: { first, _ in first })
    return changed
  }

  func refreshSystemState() {
    opensAtLogin = SMAppService.mainApp.status == .enabled
    isTrusted = WindowMover.isTrusted
  }

  func setOpensAtLogin(_ enabled: Bool) {
    do {
      if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
    } catch {
      NSSound.beep()
    }
    refreshSystemState()
  }
}
