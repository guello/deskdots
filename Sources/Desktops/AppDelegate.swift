import AppKit
import SwiftUI

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
  private let store = DesktopStore()
  private let hud = DesktopHUD()
  private let mover = WindowMover()
  private let monitor = SwitchMonitor()
  private var pending: [String: Int] = [:]
  private var settingsWindow: NSWindow?
  private var tuningWindow: NSWindow?
  private var trustTask: Task<Void, Never>?
  private var correctionTask: Task<Void, Never>?
  private var swipe: (displayID: String, baseID: Int, progress: Double, endedAt: Date?)?
  private var swipeSign: Double {
    get { UserDefaults.standard.object(forKey: "swipeSign") as? Double ?? 1 }
    set { UserDefaults.standard.set(newValue, forKey: "swipeSign") }
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    mover.start()
    monitor.onTrigger = { [weak self] trigger in self?.switchDidStart(trigger) }
    hud.onSelect = { [weak self] space, display in self?.select(space, on: display) }
    monitor.onSwipe = { [weak self] swipe in self?.handle(swipe) }
    startMonitor()
    let workspace = NSWorkspace.shared.notificationCenter
    workspace.addObserver(self, selector: #selector(activeSpaceDidChange), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
    NotificationCenter.default.addObserver(self, selector: #selector(screensDidChange), name: NSApplication.didChangeScreenParametersNotification, object: nil)
    if !UserDefaults.standard.bool(forKey: "hasLaunched") {
      UserDefaults.standard.set(true, forKey: "hasLaunched")
      showSettings()
    }
  }

  func applicationDidBecomeActive(_ notification: Notification) {
    store.refreshSystemState()
    monitor.reloadShortcuts()
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
    showSettings()
    return false
  }

  private func startMonitor() {
    monitor.start()
    guard !monitor.isRunning, trustTask == nil else { return }
    trustTask = Task { [weak self] in
      while let self, !self.monitor.isRunning {
        try? await Task.sleep(for: .seconds(2))
        self.monitor.start()
      }
      self?.store.refreshSystemState()
      self?.trustTask = nil
    }
  }

  private func switchDidStart(_ trigger: SwitchTrigger) {
    guard store.showsDots else { return }
    store.reload()
    guard let display = store.activeDisplay else { return }
    let baseID = pending[display.id] ?? display.currentID
    guard let baseIndex = display.spaces.firstIndex(where: { $0.id == baseID }) else { return }
    let target: Space?
    switch trigger {
    case .step(let delta):
      let index = baseIndex + delta
      target = display.spaces.indices.contains(index) ? display.spaces[index] : nil
    case .desktop(let number):
      target = display.desktops.indices.contains(number - 1) ? display.desktops[number - 1] : nil
    }
    let targetID = target?.id ?? baseID
    if targetID != baseID { pending[display.id] = targetID }
    hud.show(targetID, on: display)
  }

  private func handle(_ event: DockSwipe) {
    guard store.showsDots else { return }
    if event.phase == .began {
      store.reload()
      guard let display = store.activeDisplay else { return }
      let baseID = pending[display.id] ?? display.currentID
      swipe = (display.id, baseID, 0, nil)
      hud.show(baseID, on: display)
      return
    }
    guard let current = swipe, let display = store.displays.first(where: { $0.id == current.displayID }),
      let baseIndex = display.spaces.firstIndex(where: { $0.id == current.baseID })
    else { return }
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
      if target.id != current.baseID { pending[display.id] = target.id }
      hud.show(target.id, on: display)
    case .cancelled:
      swipe = nil
      hud.show(current.baseID, on: display)
    }
  }

  private func learnSwipeSign(from display: DisplaySpaces) {
    defer { swipe = nil }
    guard let current = swipe, current.displayID == display.id, current.progress != 0,
      let endedAt = current.endedAt, Date().timeIntervalSince(endedAt) < 1.5,
      let from = display.spaces.firstIndex(where: { $0.id == current.baseID }),
      let to = display.spaces.firstIndex(where: { $0.id == display.currentID }), from != to
    else { return }
    swipeSign = (to > from ? 1 : -1) * (current.progress > 0 ? 1 : -1)
  }

  private func select(_ space: Space, on display: DisplaySpaces) {
    guard WindowMover.isTrusted else { return WindowMover.requestTrust() }
    let baseID = pending[display.id] ?? display.currentID
    guard let from = display.spaces.firstIndex(where: { $0.id == baseID }),
      let to = display.spaces.firstIndex(where: { $0.id == space.id }), from != to
    else { return }
    if let index = display.desktops.firstIndex(where: { $0.id == space.id }), index < 9,
      let shortcut = MissionControlShortcut.read(MissionControlShortcut.firstDesktop + index)
    {
      return shortcut.post()
    }
    guard let shortcut = MissionControlShortcut.read(to > from ? MissionControlShortcut.nextDesktop : MissionControlShortcut.previousDesktop) else { return }
    for _ in 0..<abs(to - from) { shortcut.post() }
  }

  @objc private func activeSpaceDidChange() {
    mover.spaceDidChange()
    monitor.reloadShortcuts()
    correctionTask?.cancel()
    for display in store.refresh() {
      learnSwipeSign(from: display)
      if pending[display.id] == display.currentID { pending[display.id] = nil }
      if pending[display.id] == nil { showCurrent(of: display) }
    }
    guard !pending.isEmpty else { return }
    correctionTask = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(900))
      guard let self, !Task.isCancelled else { return }
      self.pending = [:]
      self.store.reload()
      if let display = self.store.activeDisplay { self.showCurrent(of: display) }
    }
  }

  private func showCurrent(of display: DisplaySpaces) {
    guard store.showsDots else { return }
    hud.show(display.currentID, on: display)
  }

  @objc private func screensDidChange() {
    pending = [:]
    _ = store.refresh()
  }

  private func showSettings() {
    store.reload()
    if settingsWindow == nil {
      let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(store: store) { [weak self] in self?.showTuning() }))
      window.title = "Desktops"
      window.styleMask = [.titled, .closable]
      window.isReleasedWhenClosed = false
      window.center()
      settingsWindow = window
    }
    NSApp.activate()
    settingsWindow?.makeKeyAndOrderFront(nil)
  }

  private func showTuning() {
    if tuningWindow == nil {
      let view = DotsTuningView(style: hud.style) { [weak self] step in self?.previewDots(step) }
      let window = NSWindow(contentViewController: NSHostingController(rootView: view))
      window.title = "Tune Dots"
      window.styleMask = [.titled, .closable]
      window.isReleasedWhenClosed = false
      window.delegate = self
      window.center()
      tuningWindow = window
    }
    hud.isHeld = true
    previewDots(0)
    NSApp.activate()
    tuningWindow?.makeKeyAndOrderFront(nil)
  }

  private func previewDots(_ step: Int) {
    store.reload()
    guard let display = store.activeDisplay else { return }
    hud.preview(step, on: display)
  }

  func windowWillClose(_ notification: Notification) {
    guard let window = notification.object as? NSWindow, window === tuningWindow else { return }
    hud.isHeld = false
  }
}
