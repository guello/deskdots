import Foundation

@MainActor enum GlassTint {
  private static let changeNotification = Notification.Name(
    "NSGlassEffectDiffusionDidChangeNotification")

  static var isAuto: Bool {
    CFPreferencesCopyValue(
      UserDefaults.glassTintKey as CFString, kCFPreferencesCurrentApplication,
      kCFPreferencesCurrentUser, kCFPreferencesAnyHost) == nil
  }

  static func use(_ amount: Double?) {
    if let amount {
      UserDefaults.standard.set(amount, forKey: UserDefaults.glassTintKey)
    } else {
      UserDefaults.standard.removeObject(forKey: UserDefaults.glassTintKey)
    }
    NotificationCenter.default.post(name: changeNotification, object: nil)
  }
}

extension UserDefaults {
  fileprivate static let glassTintKey = #keyPath(glassTintAmount)

  @objc(NSGlassTintAmount) dynamic var glassTintAmount: Double {
    let amount = object(forKey: Self.glassTintKey) as? Double ?? 0.5
    return min(max(amount, 0), 1)
  }
}
