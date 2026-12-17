import AppKit

enum Theme: String, CaseIterable {
  case light
  case dark

  static var system: Theme {
    UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark" ? .dark : .light
  }

  var appearance: NSAppearance? { NSAppearance(named: self == .light ? .aqua : .darkAqua) }
}
