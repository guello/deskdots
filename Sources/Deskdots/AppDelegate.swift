import AppKit
import SwiftUI

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
  private static let trustNotification = Notification.Name("com.apple.accessibility.api")
  private static let tripTimeout = 1.5
  private static let inputWindow = 1.5
  private static let contactLinger = 10.0
  private static let releasesURL = URL(string: "https://github.com/guello/deskdots/releases")!

  private let store = DesktopStore()
  private let hud = DesktopHUD()
  private let mover = WindowMover()
  private let monitor = SwitchMonitor()
  private let tracker = SlideTracker()
  private let appearance = AppearanceSwitcher()
  private var settingsWindow: NSWindow?
  private var tuningWindow: NSWindow?
  private var trip: Trip?
  private var tripTask: Task<Void, Never>?
  private var lastInput = Date.distantPast

  func applicationDidFinishLaunching(_ notification: Notification) {
    mover.onSwitch = { [weak self] in self?.switchDidStart() }
    mover.displays = { [store] in
      store.reload()
      return store.displays
    }
    mover.start(with: store.moveKeys)
    store.onMoveKeys = { [weak self] keys in self?.mover.use(keys) }
    monitor.onTrigger = { [weak self] in self?.switchDidStart() }
    monitor.onSwipe = { [weak self] phase in self?.swipeDidChange(phase) }
    tracker.onMove = { [weak self] displayID, index in self?.slideDidMove(displayID, to: index) }
    store.onShowsDots = { [weak self] in
      self?.updateServices()
      self?.updateHold()
    }
    store.onAppearance = { [weak self] mode in self?.appearance.fade(to: mode) }
    appearance.onChange = { [weak self] theme in
      self?.hud.style.theme = theme
      self?.store.systemTheme = .system
    }
    appearance.use(store.appearance)
    hud.onSelect = { [weak self] space, display in self?.select(space, on: display) }
    hud.menu = makeContextMenu()
    NSApp.mainMenu = makeMainMenu()
    updateServices()
    let workspace = NSWorkspace.shared.notificationCenter
    workspace.addObserver(
      self, selector: #selector(activeSpaceDidChange),
      name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(screensDidChange),
      name: NSApplication.didChangeScreenParametersNotification, object: nil)
    DistributedNotificationCenter.default().addObserver(
      self, selector: #selector(trustDidChange), name: Self.trustNotification, object: nil)
    if !UserDefaults.standard.bool(forKey: "hasLaunched") {
      UserDefaults.standard.set(true, forKey: "hasLaunched")
      store.setOpensAtLogin(true)
      showSettings()
    }
  }

  func applicationDidBecomeActive(_ notification: Notification) {
    store.refreshSystemState()
    updateServices()
    monitor.reloadShortcuts()
    updateHold()
  }

  func applicationDidResignActive(_ notification: Notification) { updateHold() }

  func applicationWillTerminate(_ notification: Notification) {
    mover.release()
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
    showSettings()
    return false
  }

  private func updateServices() {
    store.refreshTrust()
    if store.showsDots, store.isTrusted {
      monitor.start()
    } else {
      monitor.stop()
      tracker.isHeld = false
    }
    tracker.update(store.showsDots ? store.displays : [])
    guard !store.showsDots else { return }
    tuningWindow?.close()
    hud.dismiss()
  }

  private func updateHold() {
    guard store.showsDots, NSApp.isActive, settingsWindow != nil || tuningWindow != nil,
      let display = store.activeDisplay
    else { return hud.release() }
    hud.hold(on: display)
  }

  @objc private func trustDidChange() {
    Task { [weak self] in
      try? await Task.sleep(for: .seconds(0.5))
      self?.updateServices()
    }
  }

  private func switchDidStart() {
    guard store.showsDots else { return }
    tracker.isHeld = false
    endTrip()
    inputDidStart()
    guard let display = store.activeDisplay else { return }
    hud.reveal(on: display)
  }

  private func swipeDidChange(_ phase: SwipePhase) {
    guard store.showsDots else { return }
    tracker.isHeld = phase == .began
    inputDidStart()
    endTrip()
    guard let display = store.pointerDisplay else { return }
    hud.reveal(on: display, linger: contactLinger)
  }

  private func inputDidStart() {
    lastInput = Date()
    store.reload()
    tracker.update(store.displays)
  }

  private var contactLinger: Double? { tracker.isHeld ? Self.contactLinger : nil }

  private func slideDidMove(_ displayID: String, to index: Int) {
    guard store.showsDots, let display = store.displays.first(where: { $0.id == displayID }),
      display.spaces.indices.contains(index),
      !display.spaces[index].isFullScreen || tracker.isHeld
        || Date().timeIntervalSince(lastInput) < Self.inputWindow
    else { return }
    guard let trip, trip.displayID == displayID else {
      return hud.follow(index, on: display, linger: contactLinger)
    }
    hud.follow(trip.goal, on: display)
    continueTrip(at: index)
  }

  private func select(_ space: Space, on display: DisplaySpaces) {
    guard WindowMover.isTrusted else { return WindowMover.requestTrust() }
    inputDidStart()
    guard let display = store.displays.first(where: { $0.id == display.id }),
      let goal = display.spaces.firstIndex(of: space)
    else { return }
    if let number = store.displays.desktopNumber(of: space.id), number < 9,
      let shortcut = MissionControlShortcut.read(MissionControlShortcut.firstDesktop + number)
    {
      return shortcut.post()
    }
    if trip?.displayID == display.id {
      trip?.goal = goal
      return continueTrip(at: tracker.index(on: display))
    }
    let start = tracker.index(on: display)
    guard start != goal else { return }
    trip = Trip(displayID: display.id, from: start, to: goal)
    stepTrip(from: start)
  }

  private func continueTrip(at index: Int) {
    guard let trip else { return }
    let isMoving = tracker.isMoving(on: trip.displayID)
    if let delay = trip.delay(at: index, isMoving: isMoving, time: CACurrentMediaTime()) {
      waitInTrip(delay) { $0.stepTrip(from: index) }
    } else {
      waitInTrip(Self.tripTimeout) { $0.tripDidTimeOut() }
    }
  }

  private func stepTrip(from index: Int) {
    store.reload()
    guard let display = store.displays.first(where: { $0.id == trip?.displayID }) else {
      return endTrip()
    }
    lastInput = Date()
    if let step = trip?.step(
      from: index, reported: display.currentIndex, count: display.spaces.count,
      at: CACurrentMediaTime())
    {
      guard let shortcut = MissionControlShortcut.read(step.shortcutID) else { return endTrip() }
      shortcut.post()
    }
    waitInTrip(Self.tripTimeout) { $0.tripDidTimeOut() }
  }

  private func tripDidTimeOut() {
    store.reload()
    guard let display = store.displays.first(where: { $0.id == trip?.displayID }) else {
      return endTrip()
    }
    endTrip()
    tracker.settle(display)
    if hud.isShowing(display.id) { hud.show(display.currentIndex, on: display) }
  }

  private func endTrip() {
    tripTask?.cancel()
    trip = nil
  }

  private func waitInTrip(_ delay: Double, then action: @escaping (AppDelegate) -> Void) {
    tripTask?.cancel()
    tripTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(delay))
      guard let self, !Task.isCancelled else { return }
      action(self)
    }
  }

  @objc private func activeSpaceDidChange() {
    mover.spaceDidChange()
    let changed = store.refresh()
    updateServices()
    monitor.reloadShortcuts()
    for display in store.displays where !tracker.isMoving(on: display.id) {
      if let trip, trip.displayID == display.id, trip.goal != display.currentIndex {
        guard trip.isLate(at: CACurrentMediaTime()) else { continue }
        tracker.settle(display)
        stepTrip(from: display.currentIndex)
        continue
      }
      if trip?.displayID == display.id { endTrip() }
      tracker.settle(display)
      guard store.showsDots, changed.contains(display) || hud.isShowing(display.id) else {
        continue
      }
      hud.show(display.currentIndex, on: display)
    }
  }

  @objc private func screensDidChange() {
    _ = store.refresh()
    updateServices()
    updateHold()
  }

  @objc private func showSettings() {
    store.reload()
    let window =
      settingsWindow
      ?? makeWindow(
        "Deskdots",
        content: SettingsView(
          store: store,
          onTune: { [weak self] in
            #if TUNING
              self?.showTuning()
            #endif
          },
          onAbout: { [weak self] in self?.showAbout() }
        )
      )
    settingsWindow = window
    present(window)
  }

  @objc private func showAbout() {
    let style = NSMutableParagraphStyle()
    style.alignment = .center
    let credits = NSAttributedString(
      string: "What’s new",
      attributes: [
        .link: Self.releasesURL, .font: NSFont.systemFont(ofSize: 10), .paragraphStyle: style,
      ])
    NSApp.activate()
    NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
  }

  private func makeContextMenu() -> NSMenu {
    let menu = NSMenu()
    menu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
      .target = self
    menu.addItem(
      withTitle: "Quit Deskdots", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"
    )
    return menu
  }

  private func makeAppMenu() -> NSMenu {
    let menu = NSMenu()
    menu.addItem(withTitle: "About Deskdots", action: #selector(showAbout), keyEquivalent: "")
      .target = self
    menu.addItem(.separator())
    let settings = menu.addItem(
      withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
    settings.target = self
    settings.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil)
    settings.preferredImageVisibility = .visible
    menu.addItem(.separator())
    menu.addItem(
      withTitle: "Quit Deskdots", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"
    )
    return menu
  }

  private func makeMainMenu() -> NSMenu {
    let windowMenu = NSMenu(title: "Window")
    windowMenu.addItem(
      withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
    let main = NSMenu()
    for menu in [makeAppMenu(), windowMenu] {
      let item = NSMenuItem()
      item.submenu = menu
      main.addItem(item)
    }
    return main
  }

  private func makeWindow(_ title: String, content: some View) -> NSWindow {
    let window = NSWindow(contentViewController: NSHostingController(rootView: content))
    window.title = title
    window.styleMask = [.titled, .closable]
    window.isReleasedWhenClosed = false
    window.delegate = self
    center(window)
    return window
  }

  private func present(_ window: NSWindow) {
    NSApp.setActivationPolicy(.regular)
    NSApp.activate()
    window.makeKeyAndOrderFront(nil)
    updateHold()
  }

  private func center(_ window: NSWindow) {
    guard let view = window.contentView, let screen = NSScreen.main?.frame else { return }
    window.setContentSize(view.fittingSize)
    window.setFrameOrigin(
      NSPoint(x: screen.midX - window.frame.width / 2, y: screen.midY - window.frame.height / 2))
  }

  #if TUNING
    private func showTuning() {
      let window =
        tuningWindow
        ?? makeWindow(
          "Tune Deskdots",
          content: DotsTuningView(style: hud.style) { [weak self] step in self?.previewDots(step) }
        )
      tuningWindow = window
      present(window)
    }

    private func previewDots(_ step: Int) {
      store.reload()
      guard let display = store.activeDisplay else { return }
      hud.preview(step, on: display)
    }
  #endif

  func windowWillClose(_ notification: Notification) {
    guard let window = notification.object as? NSWindow else { return }
    if window === tuningWindow {
      tuningWindow = nil
      if NSColorPanel.sharedColorPanelExists { NSColorPanel.shared.close() }
    } else {
      settingsWindow = nil
    }
    updateHold()
    if settingsWindow == nil, tuningWindow == nil { NSApp.setActivationPolicy(.accessory) }
  }
}
