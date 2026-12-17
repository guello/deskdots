import Foundation

enum AppearanceMode: String, CaseIterable, Identifiable {
  private static let defaultsKey = "appearance"

  case auto
  case light
  case dark

  var id: String { rawValue }

  var title: String { rawValue.capitalized }

  var help: String {
    switch self {
    case .auto:
      "Automatically adjusts the appearance of buttons, menus, and windows to match System Settings."
    case .light: "Use a light appearance for buttons, menus, and windows."
    case .dark: "Use a dark appearance for buttons, menus, and windows."
    }
  }

  var theme: Theme? {
    switch self {
    case .auto: nil
    case .light: .light
    case .dark: .dark
    }
  }

  static func load() -> AppearanceMode {
    UserDefaults.standard.string(forKey: defaultsKey).flatMap(AppearanceMode.init) ?? .auto
  }

  func save() { UserDefaults.standard.set(rawValue, forKey: Self.defaultsKey) }
}
