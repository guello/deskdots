import AppKit
import QuartzCore
import SkyLight

extension NSScreen {
  fileprivate var notchBottomInset: CGFloat {
    safeAreaInsets.top > 0 ? safeAreaInsets.top : frame.maxY - visibleFrame.maxY
  }
}

@MainActor private struct Dot {
  let inactive: DotWindow
  let hovered: DotWindow
  let active: DotWindow
  var presence: Spring
  var activation = Spring(0)
  var hover = Spring(0)

  var windows: [DotWindow] { [inactive, hovered, active] }
  var isSettled: Bool { presence.isSettled && activation.isSettled && hover.isSettled }

  func alphas(_ style: DotsStyle) -> [Double] {
    let shown = min(max(presence.value, 0), 1)
    let active = min(max(activation.value, 0), 1)
    let hovered = (1 - active) * min(max(hover.value, 0), 1)
    let inactive = 1 - active - hovered
    let behindActive = 1 - active * style.active.fill.opacity
    let hoveredAlpha = behindActive > 0 ? hovered / behindActive : 0
    let behindBoth = behindActive * (1 - hoveredAlpha * style.hovered.fill.opacity)
    let inactiveAlpha = behindBoth > 0 ? inactive / behindBoth : 0
    return [inactiveAlpha, hoveredAlpha, active].map { $0 * shown }
  }
}

private final class HitView: NSView {
  var onPointer: (() -> Void)?

  override init(frame: NSRect) {
    super.init(frame: frame)
    addTrackingArea(
      NSTrackingArea(
        rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
        owner: self))
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  override func mouseEntered(with event: NSEvent) { onPointer?() }
  override func mouseMoved(with event: NSEvent) { onPointer?() }
  override func mouseExited(with event: NSEvent) { onPointer?() }
}

@MainActor final class DesktopHUD {
  private static let hitPadding: CGFloat = 8
  private static let hoverIndexDuration = 0.15
  private static let trackDuration = 0.1
  private static let trackLinger = 10.0

  let style = DotsStyle()
  var onSelect: ((Space, DisplaySpaces) -> Void)?
  var menu: NSMenu?
  var isHeld = false {
    didSet { if isHeld { hideTask?.cancel() } else if isShown { scheduleHide() } }
  }

  private let level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.overlayWindow)))
  private let space: UInt64
  private let hitPanel: NSPanel
  private let hitView = HitView()
  private var dots: [Dot] = []
  private var zoom = Spring(1)
  private var spaces: [Space] = []
  private var display: DisplaySpaces?
  private var midX: CGFloat = 0
  private var menuBarBottom: CGFloat = 0
  private var frameInterval = 1.0 / 60
  private var backingScale: CGFloat = 2
  private var currentID = 0
  private var isShown = false
  private var isHovered = false
  private var isMenuOpen = false
  private var hoveredIndex: Int?
  private var hideTask: Task<Void, Never>?
  private var replayTask: Task<Void, Never>?
  private var timer: Timer?
  private var lastTick: CFTimeInterval = 0
  private var clickMonitor: Any?

  init() {
    let connection = CGSMainConnectionID()
    space = SLSSpaceCreate(connection, 1, 0)
    SLSSpaceSetAbsoluteLevel(connection, space, 1)
    SLSShowSpaces(connection, [NSNumber(value: space)] as CFArray)
    hitPanel = NSPanel(
      contentRect: NSRect(x: 0, y: 0, width: 1, height: 1),
      styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    hitPanel.isOpaque = false
    hitPanel.backgroundColor = NSColor(white: 1, alpha: 0.004)
    hitPanel.hasShadow = false
    hitPanel.ignoresMouseEvents = true
    hitPanel.alphaValue = 0
    hitPanel.level = NSWindow.Level(rawValue: level.rawValue + DotState.allCases.count)
    hitPanel.collectionBehavior = [.ignoresCycle, .fullScreenAuxiliary]
    hitPanel.animationBehavior = .none
    hitPanel.contentView = hitView
    hitPanel.setAccessibilityElement(false)
    hitPanel.orderFrontRegardless()
    pin([hitPanel])
    style.load()
    observeStyle()
    hitView.onPointer = { [weak self] in self?.trackPointer() }
    clickMonitor = NSEvent.addLocalMonitorForEvents(matching: [
      .leftMouseDown, .leftMouseUp, .rightMouseDown,
    ]) { [weak self] event in
      let type = event.type
      let control = event.modifierFlags.contains(.control)
      let consumed = MainActor.assumeIsolated { self?.handleMouse(type, control: control) ?? false }
      return consumed ? nil : event
    }
  }

  func show(_ spaceID: Int, on display: DisplaySpaces) {
    let movesDisplay = self.display?.id != display.id
    self.display = display
    measure(display.screen)
    spaces = display.spaces
    currentID = spaceID
    if dots.count != spaces.count { rebuild(count: spaces.count) }
    let index = Double(spaces.firstIndex { $0.id == spaceID } ?? 0)
    let isGone = dots.allSatisfy { $0.presence.value < 0.01 }
    activate(index, duration: movesDisplay || (!isShown && isGone) ? 0 : style.changeDuration)
    setShown(true)
    apply()
    startDriver()
    scheduleHide()
  }

  func reveal(on display: DisplaySpaces) {
    guard isShown, self.display?.id == display.id else {
      return show(display.currentID, on: display)
    }
    scheduleHide()
  }

  func follow(_ index: Int, on display: DisplaySpaces) {
    guard display.spaces.indices.contains(index) else { return }
    if !isShown || self.display?.id != display.id {
      guard display.spaces[index].id != display.currentID else { return }
      show(display.currentID, on: display)
    }
    activate(Double(index), duration: style.changeDuration)
    scheduleHide()
    startDriver()
  }

  func isShowing(_ displayID: String) -> Bool { isShown && display?.id == displayID }

  func dismiss() {
    hideTask?.cancel()
    hide()
  }

  func preview(_ step: Int, on display: DisplaySpaces) {
    replayTask?.cancel()
    guard step == 0 else {
      let baseID = isShown && self.display?.id == display.id ? currentID : display.currentID
      let base = display.spaces.firstIndex { $0.id == baseID } ?? 0
      let index = min(max(base + step, 0), display.spaces.count - 1)
      if display.spaces.indices.contains(index) { show(display.spaces[index].id, on: display) }
      return
    }
    guard isShown else {
      show(display.currentID, on: display)
      return
    }
    hide()
    let delay = style.hideDuration + style.stagger * Double(display.spaces.count) / 2 + 0.15
    replayTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(delay))
      guard let self, !Task.isCancelled else { return }
      self.show(display.currentID, on: display)
    }
  }

  func track(_ offset: CGFloat) {
    guard isShown else { return }
    scheduleHide(after: Self.trackLinger)
    let index = Double(spaces.firstIndex { $0.id == currentID } ?? 0)
    activate(index + Double(offset), duration: Self.trackDuration)
    startDriver()
  }

  private var reducesMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
  private var rowCenterY: CGFloat { menuBarBottom - style.notchGap }

  private func activate(_ position: Double, duration: Double) {
    for index in dots.indices {
      dots[index].activation.animate(
        to: max(0, 1 - abs(Double(index) - position)), duration: duration)
    }
  }

  private func measure(_ screen: NSScreen?) {
    guard let screen else { return }
    midX = screen.frame.midX
    menuBarBottom = screen.frame.maxY - screen.notchBottomInset
    frameInterval = 1 / Double(max(screen.maximumFramesPerSecond, 60))
    if backingScale != screen.backingScaleFactor {
      backingScale = screen.backingScaleFactor
      renderAll()
    }
  }

  private func setShown(_ shown: Bool) {
    guard shown != isShown else { return }
    isShown = shown
    hitPanel.alphaValue = shown ? 1 : 0
    hitPanel.ignoresMouseEvents = !shown
    let middle = Double(dots.count - 1) / 2
    for index in dots.indices {
      let distance = abs(Double(index) - middle)
      if shown {
        dots[index].presence.animate(
          to: 1, duration: style.appearDuration, bounce: style.appearBounce,
          delay: distance * style.stagger)
      } else {
        dots[index].presence.animate(
          to: 0, duration: style.hideDuration, delay: (middle - distance) * style.stagger)
      }
    }
    startDriver()
  }

  private func scheduleHide(after delay: Double? = nil) {
    hideTask?.cancel()
    guard !isHeld, !isMenuOpen else { return }
    let linger = delay ?? style.linger
    hideTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(linger), tolerance: .milliseconds(50))
      guard let self, !Task.isCancelled else { return }
      self.trackPointer()
      if self.isHovered { self.scheduleHide() } else { self.hide() }
    }
  }

  private func hide() {
    setHovered(false)
    setHoveredIndex(nil)
    setShown(false)
  }

  private func rebuild(count: Int) {
    while dots.count > count { for window in dots.removeLast().windows { window.close() } }
    var added: [NSWindow] = []
    while dots.count < count {
      let windows = DotState.allCases.indices.map {
        DotWindow(level: NSWindow.Level(rawValue: level.rawValue + $0))
      }
      dots.append(
        Dot(
          inactive: windows[0], hovered: windows[1], active: windows[2],
          presence: Spring(isShown ? 1 : 0)))
      added += windows.map(\.panel)
    }
    if !added.isEmpty { pin(added) }
    renderAll()
  }

  private func pin(_ windows: [NSWindow]) {
    let numbers = windows.map { NSNumber(value: Int32($0.windowNumber)) }
    SLSAddWindowsToSpaces(
      CGSMainConnectionID(), numbers as CFArray, [NSNumber(value: space)] as CFArray)
  }

  private func observeStyle() {
    withObservationTracking {
      for item in Tunable.all { _ = style[keyPath: item.keyPath] }
    } onChange: { [weak self] in
      Task { @MainActor in
        guard let self else { return }
        self.style.save()
        self.renderAll()
        self.apply()
        self.observeStyle()
      }
    }
  }

  private func renderAll() {
    let middle = Double(dots.count - 1) / 2
    for (index, dot) in dots.enumerated() {
      for (window, look) in zip(dot.windows, [style.inactive, style.hovered, style.active]) {
        window.render(
          look, diameter: style.dot, size: windowSize(of: look, slot: Double(index) - middle),
          scale: backingScale)
      }
    }
  }

  private func windowSize(of look: DotLook, slot: Double) -> CGSize {
    let zoom = max(style.hoverScale, 1) * 1.5 - 0.5
    let reach = look.reach(diameter: style.dot) * zoom + 2
    let shift = abs(slot) * (style.dot + style.spacing) * (zoom - 1)
    return CGSize(width: 2 * (reach + shift).rounded(.up), height: 2 * reach.rounded(.up))
  }

  private func startDriver() {
    guard timer == nil else { return }
    lastTick = CACurrentMediaTime()
    let timer = Timer(timeInterval: frameInterval, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.tick() }
    }
    timer.tolerance = 0
    RunLoop.main.add(timer, forMode: .common)
    self.timer = timer
  }

  private func tick() {
    let now = CACurrentMediaTime()
    let interval = min(now - lastTick, 1.0 / 30)
    lastTick = now
    zoom.step(interval)
    for index in dots.indices {
      dots[index].presence.step(interval)
      dots[index].activation.step(interval)
      dots[index].hover.step(interval)
    }
    trackPointer()
    apply()
    if zoom.isSettled, dots.allSatisfy(\.isSettled) {
      timer?.invalidate()
      timer = nil
    }
  }

  private func apply() {
    guard display != nil else { return }
    let pitch = style.dot + style.spacing
    let middle = Double(dots.count - 1) / 2
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    for (index, dot) in dots.enumerated() {
      let slot = Double(index) - middle
      let anchor = CGPoint(x: midX + slot * pitch, y: rowCenterY)
      let drop = reducesMotion ? 0 : (1 - dot.presence.value) * style.drop
      let shift = slot * pitch * (zoom.value - 1)
      for (window, alpha) in zip(dot.windows, dot.alphas(style)) {
        window.place(anchor: anchor, drop: drop, shift: shift, scale: zoom.value, alpha: alpha)
      }
    }
    CATransaction.commit()
    if isShown, hitPanel.frame != hitRect { hitPanel.setFrame(hitRect, display: false) }
  }

  private var hitRect: CGRect {
    let width = style.rowWidth(count: dots.count) * zoom.target
    let height = style.dot * zoom.target
    let row = CGRect(x: midX - width / 2, y: rowCenterY - height / 2, width: width, height: height)
      .insetBy(dx: -Self.hitPadding, dy: -Self.hitPadding)
    return CGRect(
      x: row.minX, y: row.minY, width: row.width, height: min(row.maxY, menuBarBottom) - row.minY)
  }

  private func trackPointer() {
    guard isShown, !isMenuOpen else { return }
    let location = NSEvent.mouseLocation
    let inside = hitRect.contains(location)
    if inside != isHovered {
      setHovered(inside)
      if !inside { scheduleHide() }
    }
    setHoveredIndex(inside ? dotIndex(at: location) : nil)
  }

  private func setHovered(_ hovered: Bool) {
    guard hovered != isHovered else { return }
    isHovered = hovered
    zoom.animate(
      to: hovered && !reducesMotion ? style.hoverScale : 1, duration: style.hoverDuration,
      bounce: style.hoverBounce)
    startDriver()
  }

  private func setHoveredIndex(_ index: Int?) {
    guard index != hoveredIndex else { return }
    hoveredIndex = index
    for item in dots.indices {
      dots[item].hover.animate(to: item == index ? 1 : 0, duration: Self.hoverIndexDuration)
    }
    startDriver()
  }

  private func dotIndex(at location: CGPoint) -> Int? {
    let count = dots.count
    guard count > 0 else { return nil }
    let pitch = (style.dot + style.spacing) * zoom.value
    let first = midX - Double(count - 1) / 2 * pitch
    let index = Int(((location.x - first) / pitch).rounded())
    return min(max(index, 0), count - 1)
  }

  private func handleMouse(_ type: NSEvent.EventType, control: Bool) -> Bool {
    if type == .rightMouseDown || (type == .leftMouseDown && control) {
      guard isHovered, let menu else { return false }
      showMenu(menu)
      return true
    }
    if type == .leftMouseUp, !control { select() }
    return false
  }

  private func select() {
    guard isHovered, let index = hoveredIndex, let display, spaces.indices.contains(index) else {
      return
    }
    onSelect?(spaces[index], display)
  }

  private func showMenu(_ menu: NSMenu) {
    isMenuOpen = true
    hideTask?.cancel()
    menu.popUp(
      positioning: nil, at: NSPoint(x: NSEvent.mouseLocation.x, y: hitRect.minY - 4), in: nil)
    isMenuOpen = false
    trackPointer()
    scheduleHide()
  }
}
