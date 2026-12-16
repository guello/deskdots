import AppKit
import Observation
import ServiceManagement
import SkyLight

@MainActor @Observable final class DesktopStore {
  private(set) var displays: [DisplaySpaces] = SpaceReader.read()

  var showsDots: Bool {
    didSet {
      UserDefaults.standard.set(showsDots, forKey: "showsDots")
      onShowsDots?()
    }
  }

  var moveKeys = MoveKeys.load() {
    didSet {
      moveKeys.save()
      onMoveKeys?(moveKeys)
    }
  }

  var showsNumberedDesktopHelp = false
  private(set) var availableMoveKeys = MoveKeys.available()
  private(set) var opensAtLogin = SMAppService.mainApp.status == .enabled
  private(set) var isTrusted = WindowMover.isTrusted

  @ObservationIgnored var onShowsDots: (() -> Void)?
  @ObservationIgnored var onMoveKeys: ((MoveKeys) -> Void)?
  @ObservationIgnored private var lastCurrent: [String: Int] = [:]

  init() {
    showsDots = UserDefaults.standard.object(forKey: "showsDots") as? Bool ?? true
    lastCurrent = currentIDs
  }

  var activeDisplay: DisplaySpaces? {
    let identifier = SLSCopyActiveMenuBarDisplayIdentifier(CGSMainConnectionID()) as String?
    return displays.first { $0.id == identifier } ?? displays.first
  }

  var pointerDisplay: DisplaySpaces? {
    let location = NSEvent.mouseLocation
    return displays.first { $0.screen?.frame.contains(location) == true } ?? activeDisplay
  }

  private var currentIDs: [String: Int] {
    Dictionary(displays.map { ($0.id, $0.currentID) }, uniquingKeysWith: { first, _ in first })
  }

  func reload() {
    let fresh = SpaceReader.read()
    if fresh != displays { displays = fresh }
  }

  func refresh() -> [DisplaySpaces] {
    reload()
    let changed = displays.filter {
      lastCurrent[$0.id] != nil && lastCurrent[$0.id] != $0.currentID
    }
    lastCurrent = currentIDs
    return changed
  }

  func refreshSystemState() {
    opensAtLogin = SMAppService.mainApp.status == .enabled
    refreshTrust()
    availableMoveKeys = MoveKeys.available()
  }

  func refreshTrust() {
    let trusted = WindowMover.isTrusted
    if trusted != isTrusted { isTrusted = trusted }
  }

  func setOpensAtLogin(_ enabled: Bool) {
    let service = SMAppService.mainApp
    do {
      if enabled { try service.register() } else { try service.unregister() }
    } catch {
      if service.status != .requiresApproval { NSSound.beep() }
    }
    if enabled, service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    refreshSystemState()
  }
}
