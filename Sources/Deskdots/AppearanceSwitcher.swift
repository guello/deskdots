import AppKit

@MainActor final class AppearanceSwitcher {
  private static let fadeDuration = 0.5
  private static let systemNotification = Notification.Name(
    "AppleInterfaceThemeChangedNotification")

  var onChange: ((Theme) -> Void)?

  private var mode = AppearanceMode.auto

  init() {
    DistributedNotificationCenter.default().addObserver(
      self, selector: #selector(update), name: Self.systemNotification, object: nil,
      suspensionBehavior: .deliverImmediately)
  }

  func use(_ mode: AppearanceMode) {
    self.mode = mode
    update()
  }

  func fade(to mode: AppearanceMode) {
    let fade = CATransition()
    fade.duration = Self.fadeDuration
    fade.timingFunction = CAMediaTimingFunction(name: .default)
    for window in NSApp.windows where window.isVisible {
      window.contentView?.superview?.layer?.add(fade, forKey: "appearance")
    }
    use(mode)
  }

  @objc private func update() {
    NSApp.appearance = mode.theme?.appearance
    onChange?(mode.theme ?? .system)
  }
}
