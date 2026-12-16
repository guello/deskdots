import AppKit
import SwiftUI

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
  private static let trustNotification = Notification.Name("com.apple.accessibility.api")
  private static let stepTimeout = 1.5
  private static let inputWindow = 1.5
  private static let releasesURL = URL(string: "https://github.com/guello/deskdots/releases")!

  private let store = DesktopStore()
  private let hud = DesktopHUD()
  private let mover = WindowMover()
  private let monitor = SwitchMonitor()
  private let tracker = SlideTracker()
  private var settingsWindow: NSWindow?
  private var tuningWindow: NSWindow?
  private var selection: (spaceID: Int, displayID: String)?
  private var selectionTask: Task<Void, Never>?
  private var lastInput = Date.distantPast
  private var swipe: (displayID: String, baseID: Int, progress: Double, endedAt: Date?)?
  private var swipeSign: Double {
    get { UserDefaults.standard.object(forKey: "swipeSign") as? Double ?? 1 }
    set { UserDefaults.standard.set(newValue, forKey: "swipeSign") }
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    mover.onSwitch = { [weak self] in self?.switchDidStart() }
    mover.displays = { [store] in
      store.reload()
      return store.displays
    }
    mover.start(with: store.moveKeys)
    store.onMoveKeys = { [weak self] keys in self?.mover.use(keys) }
    monitor.onTrigger = { [weak self] in self?.switchDidStart() }
    monitor.onSwipe = { [weak self] swipe in self?.handle(swipe) }
    tracker.onMove = { [weak self] displayID, index in self?.slideDidMove(displayID, to: index) }
    store.onShowsDots = { [weak self] in self?.updateServices() }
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
  }

  func applicationWillTerminate(_ notification: Notification) {
    mover.release()
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
    showSettings()
    return false
  }

  private func updateServices() {
    store.refreshTrust()
    if store.showsDots, store.isTrusted { monitor.start() } else { monitor.stop() }
    tracker.update(store.showsDots ? store.displays : [])
    guard !store.showsDots else { return }
    swipe = nil
    tuningWindow?.close()
    hud.dismiss()
  }

  @objc private func trustDidChange() {
    Task { [weak self] in
      try? await Task.sleep(for: .seconds(0.5))
      self?.updateServices()
    }
  }

  private func switchDidStart() {
    guard store.showsDots else { return }
    swipe = nil
    lastInput = Date()
    store.reload()
    tracker.update(store.displays)
    guard let display = store.activeDisplay else { return }
    hud.reveal(on: display)
  }

  private func slideDidMove(_ displayID: String, to index: Int) {
    guard store.showsDots, swipe == nil || swipe?.endedAt != nil,
      let display = store.displays.first(where: { $0.id == displayID }),
      display.spaces.indices.contains(index),
      !display.spaces[index].isFullScreen || Date().timeIntervalSince(lastInput) < Self.inputWindow
    else { return }
    hud.follow(index, on: display)
  }

  private func handle(_ event: DockSwipe) {
    guard store.showsDots else { return }
    lastInput = Date()
    if event.phase == .began {
      selection = nil
      store.reload()
      guard let display = store.pointerDisplay else { return }
      swipe = (display.id, display.currentID, 0, nil)
      hud.show(display.currentID, on: display)
      return
    }
    guard let current = swipe,
      let display = store.displays.first(where: { $0.id == current.displayID }),
      let baseIndex = display.spaces.firstIndex(where: { $0.id == current.baseID })
    else {
      swipe = nil
      return
    }
    let lower = CGFloat(baseIndex > 0 ? -1 : 0)
    let upper = CGFloat(baseIndex < display.spaces.count - 1 ? 1 : 0)
    let offset = min(max(CGFloat(event.progress * swipeSign), lower), upper)
    switch event.phase {
    case .began:
      break
    case .changed:
      swipe?.progress = event.progress
      hud.track(offset)
    case .ended:
      swipe?.progress = event.progress
      swipe?.endedAt = Date()
      let fling = abs(event.velocity) > 2 && (event.velocity > 0) == (event.progress > 0)
      let step = abs(offset) >= 0.5 || fling ? Int(offset.rounded(.awayFromZero)) : 0
      let target = display.spaces[min(max(baseIndex + step, 0), display.spaces.count - 1)]
      hud.show(target.id, on: display)
    case .cancelled:
      swipe = nil
      hud.show(current.baseID, on: display)
    }
  }

  private func learnSwipeSign(from display: DisplaySpaces) {
    defer { swipe = nil }
    guard let current = swipe, current.displayID == display.id, current.progress != 0,
      let endedAt = current.endedAt, Date().timeIntervalSince(endedAt) < Self.inputWindow,
      let from = display.spaces.firstIndex(where: { $0.id == current.baseID }),
      let to = display.spaces.firstIndex(where: { $0.id == display.currentID }), from != to
    else { return }
    swipeSign = (to > from ? 1 : -1) * (current.progress > 0 ? 1 : -1)
  }

  private func select(_ space: Space, on display: DisplaySpaces) {
    guard WindowMover.isTrusted else { return WindowMover.requestTrust() }
    if let number = store.displays.desktopNumber(of: space.id), number < 9,
      let shortcut = MissionControlShortcut.read(MissionControlShortcut.firstDesktop + number)
    {
      return shortcut.post()
    }
    selection = (space.id, display.id)
    continueSelection()
  }

  private func continueSelection(retries: Int = 1) {
    selectionTask?.cancel()
    guard let current = selection,
      let display = store.displays.first(where: { $0.id == current.displayID }),
      let from = display.spaces.firstIndex(where: { $0.id == display.currentID }),
      let to = display.spaces.firstIndex(where: { $0.id == current.spaceID }), from != to,
      let shortcut = MissionControlShortcut.read(
        to > from ? MissionControlShortcut.nextDesktop : MissionControlShortcut.previousDesktop)
    else {
      selection = nil
      return
    }
    shortcut.post()
    selectionTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(Self.stepTimeout))
      guard let self, !Task.isCancelled else { return }
      self.store.reload()
      if retries > 0 { self.continueSelection(retries: retries - 1) } else { self.selection = nil }
    }
  }

  @objc private func activeSpaceDidChange() {
    mover.spaceDidChange()
    let changed = store.refresh()
    updateServices()
    monitor.reloadShortcuts()
    for display in changed { learnSwipeSign(from: display) }
    for display in store.displays where changed.contains(display) || hud.isShowing(display.id) {
      showCurrent(of: display)
    }
    tracker.settle(store.displays)
    continueSelection()
  }

  private func showCurrent(of display: DisplaySpaces) {
    guard store.showsDots else { return }
    hud.show(display.currentID, on: display)
  }

  @objc private func screensDidChange() {
    _ = store.refresh()
    updateServices()
  }

  @objc private func showSettings() {
    store.reload()
    let window =
      settingsWindow
      ?? makeWindow(
        "Deskdots",
        content: SettingsView(
          store: store,
          onTune: { [weak self] in self?.showTuning() },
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
  }

  private func center(_ window: NSWindow) {
    guard let view = window.contentView, let screen = NSScreen.main?.frame else { return }
    window.setContentSize(view.fittingSize)
    window.setFrameOrigin(
      NSPoint(x: screen.midX - window.frame.width / 2, y: screen.midY - window.frame.height / 2))
  }

  private func showTuning() {
    let window =
      tuningWindow
      ?? makeWindow(
        "Tune Deskdots",
        content: DotsTuningView(style: hud.style) { [weak self] step in self?.previewDots(step) }
      )
    tuningWindow = window
    hud.isHeld = true
    previewDots(0)
    present(window)
  }

  private func previewDots(_ step: Int) {
    store.reload()
    guard let display = store.activeDisplay else { return }
    hud.preview(step, on: display)
  }

  func windowWillClose(_ notification: Notification) {
    guard let window = notification.object as? NSWindow else { return }
    if window === tuningWindow {
      hud.isHeld = false
      if NSColorPanel.sharedColorPanelExists { NSColorPanel.shared.close() }
    }
    let isOtherOpen = [settingsWindow, tuningWindow].contains {
      $0 !== window && $0?.isVisible == true
    }
    if !isOtherOpen { NSApp.setActivationPolicy(.accessory) }
  }
}
