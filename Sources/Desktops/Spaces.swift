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

  var screen: NSScreen? {
    NSScreen.screens.first { $0.displayIdentifier == id } ?? NSScreen.main
  }
}

enum SpaceReader {
  static func read() -> [DisplaySpaces] {
    guard let raw = CGSCopyManagedDisplaySpaces(CGSMainConnectionID()) as? [[String: Any]] else { return [] }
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
  var displayIdentifier: String? {
    guard let number = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
      let uuid = CGDisplayCreateUUIDFromDisplayID(number)?.takeRetainedValue()
    else { return nil }
    return CFUUIDCreateString(nil, uuid) as String
  }

  var notchBottomInset: CGFloat {
    safeAreaInsets.top > 0 ? safeAreaInsets.top : frame.maxY - visibleFrame.maxY
  }
}
