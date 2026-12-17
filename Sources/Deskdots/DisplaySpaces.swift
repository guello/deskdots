import AppKit
import SkyLight

struct Space: Identifiable, Equatable {
  let id: Int
  let isFullScreen: Bool
}

struct DisplaySpaces: Identifiable, Equatable {
  let id: String
  let spaces: [Space]
  let currentID: Int

  var desktops: [Space] { spaces.filter { !$0.isFullScreen } }
  var currentIndex: Int { spaces.firstIndex { $0.id == currentID } ?? 0 }

  var screen: NSScreen? {
    NSScreen.screens.first { $0.displayIdentifier == id } ?? NSScreen.main
  }
}

extension [DisplaySpaces] {
  func desktopNumber(of spaceID: Int) -> Int? {
    flatMap(\.desktops).firstIndex { $0.id == spaceID }
  }

  func target(of destination: MoveDestination, on display: DisplaySpaces) -> Space? {
    guard let current = display.spaces.firstIndex(where: { $0.id == display.currentID }) else {
      return nil
    }
    let target: Space?
    switch destination {
    case .previous:
      target = current > 0 ? display.spaces[current - 1] : nil
    case .next:
      target = current + 1 < display.spaces.count ? display.spaces[current + 1] : nil
    case .desktop(let number):
      let desktops = flatMap(\.desktops)
      target = desktops.indices.contains(number) ? desktops[number] : nil
    }
    guard let target, target.id != display.currentID, display.spaces.contains(target) else {
      return nil
    }
    return target
  }
}

enum MoveDestination {
  case previous
  case next
  case desktop(Int)

  var shortcutID: Int {
    switch self {
    case .previous: MissionControlShortcut.previousDesktop
    case .next: MissionControlShortcut.nextDesktop
    case .desktop(let number): MissionControlShortcut.firstDesktop + number
    }
  }
}

enum SpaceReader {
  static func read() -> [DisplaySpaces] {
    guard let raw = CGSCopyManagedDisplaySpaces(CGSMainConnectionID()) as? [[String: Any]] else {
      return []
    }
    return raw.compactMap { display in
      guard let identifier = display["Display Identifier"] as? String,
        let current = display["Current Space"] as? [String: Any],
        let currentID = current["ManagedSpaceID"] as? Int,
        let list = display["Spaces"] as? [[String: Any]]
      else { return nil }
      let spaces = list.compactMap { entry -> Space? in
        guard let id = entry["ManagedSpaceID"] as? Int else { return nil }
        return Space(id: id, isFullScreen: (entry["type"] as? Int ?? 0) != 0)
      }
      return DisplaySpaces(id: identifier, spaces: spaces, currentID: currentID)
    }
  }
}

extension NSScreen {
  fileprivate var displayIdentifier: String? {
    guard
      let number = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")]
        as? CGDirectDisplayID,
      let uuid = CGDisplayCreateUUIDFromDisplayID(number)?.takeRetainedValue()
    else { return nil }
    return CFUUIDCreateString(nil, uuid) as String
  }
}
