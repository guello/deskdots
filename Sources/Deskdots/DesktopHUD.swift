import AppKit
import QuartzCore
import SkyLight

extension NSScreen {
  fileprivate var notchBottomInset: CGFloat {
    safeAreaInsets.top > 0 ? safeAreaInsets.top : frame.maxY - visibleFrame.maxY
  }
}

private struct ScreenShape: Equatable {
  var midX: CGFloat = 0
  var top: CGFloat = 0
  var menuBarBottom: CGFloat = 0
  var scale: CGFloat = 2
  var frameInterval = 1.0 / 60

  init() {}

  init(_ screen: NSScreen) {
    midX = screen.frame.midX
    top = NSScreen.screens[0].frame.maxY
    menuBarBottom = screen.frame.maxY - screen.notchBottomInset
    scale = screen.backingScaleFactor
    frameInterval = 1 / Double(max(screen.maximumFramesPerSecond, 60))
  }
}

@MainActor private struct Dot {
  let windows: [OverlayWindow<DotView>]
  var activation = Spring(0)
  var hover = Spring(0)

  var isSettled: Bool { activation.isSettled && hover.isSettled }

  func alphas(_ look: ThemeLook) -> [Double] {
    let active = min(max(activation.value, 0), 1)
    let hovered = (1 - active) * min(max(hover.value, 0), 1)
    let inactive = 1 - active - hovered
    let behindActive = 1 - active * look.active.fill.opacity
    let hoveredAlpha = behindActive > 0 ? hovered / behindActive : 0
    let behindBoth = behindActive * (1 - hoveredAlpha * look.hovered.fill.opacity)
    let inactiveAlpha = behindBoth > 0 ? inactive / behindBoth : 0
    return [inactiveAlpha, hoveredAlpha, active]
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
  private static let hoverIndexDuration = 0.15
  private static let lightDuration = 0.05
  private static let glassMargin = 24.0
  private static let flexRest = 0.1
  private static let flexPeak = 0.05

  let style = DotsStyle()
  var onSelect: ((Space, DisplaySpaces) -> Void)?
  var menu: NSMenu?

  private let level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.overlayWindow)))
  private let space: UInt64
  private let hitPanel: NSPanel
  private let hitView = HitView()
  private let capsule: OverlayWindow<NSGlassEffectView>
  private var dots: [Dot] = []
  private var presence = Spring(0)
  private var zoom = 1.0
  private var display: DisplaySpaces?
  private var shape = ScreenShape()
  private var current = 0
  private var isShown = false
  private var isHovered = false
  private var isMenuOpen = false
  private var isHeld = false
  private var isPressed = false
  private var flex: GlassFlex
  private var glow = PressGlow.system
  private var flexEnd: CFTimeInterval = 0
  private var lingerEnd: CFTimeInterval = 0
  private var hoveredIndex: Int?
  private var hideTask: Task<Void, Never>?
  private var replayTask: Task<Void, Never>?
  private var timer: Timer?
  private var lastTick: CFTimeInterval = 0
  private var clickMonitor: Any?
  private var exitMonitor: Any?

  init() {
    let connection = CGSMainConnectionID()
    space = SLSSpaceCreate(connection, 1, 0)
    SLSSpaceSetAbsoluteLevel(connection, space, 1)
    SLSShowSpaces(connection, [NSNumber(value: space)] as CFArray)
    let glass = NSGlassEffectView()
    glass.contentView = NSView()
    glass.effectIsInteractive = true
    capsule = OverlayWindow(glass, level: level)
    flex = GlassFlex(glass)
    hitPanel = NSPanel(
      contentRect: NSRect(x: 0, y: 0, width: 1, height: 1),
      styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    hitPanel.isOpaque = false
    hitPanel.backgroundColor = NSColor(white: 1, alpha: 0.004)
    hitPanel.hasShadow = false
    hitPanel.ignoresMouseEvents = true
    hitPanel.alphaValue = 0
    hitPanel.level = NSWindow.Level(rawValue: level.rawValue + DotState.allCases.count + 1)
    hitPanel.collectionBehavior = [.ignoresCycle, .fullScreenAuxiliary]
    hitPanel.animationBehavior = .none
    hitPanel.contentView = hitView
    hitPanel.setAccessibilityElement(false)
    hitPanel.orderFrontRegardless()
    pin([capsule.panel, hitPanel])
    style.load()
    observeStyle()
    hitView.onPointer = { [weak self] in self?.trackPointer() }
    clickMonitor = NSEvent.addLocalMonitorForEvents(matching: [
      .leftMouseDown, .leftMouseDragged, .leftMouseUp, .rightMouseDown,
    ]) { [weak self] event in
      let type = event.type
      let control = event.modifierFlags.contains(.control)
      let consumed = MainActor.assumeIsolated { self?.handleMouse(type, control: control) ?? false }
      return consumed ? nil : event
    }
  }

  func show(_ index: Int, on display: DisplaySpaces, linger: Double? = nil) {
    guard display.spaces.indices.contains(index) else { return }
    let movesDisplay = self.display?.id != display.id
    self.display = display
    let shape = display.screen.map { ScreenShape($0) } ?? shape
    if shape != self.shape || dots.count != display.spaces.count {
      self.shape = shape
      rebuild(count: display.spaces.count)
    }
    let appears = !isShown && presence.value < 0.01
    activate(index, animated: !movesDisplay && !appears)
    setShown(true)
    startDriver()
    scheduleHide(after: linger)
  }

  func reveal(on display: DisplaySpaces, linger: Double? = nil) {
    guard isShowing(display.id), dots.count == display.spaces.count else {
      return show(display.currentIndex, on: display, linger: linger)
    }
    scheduleHide(after: linger)
  }

  func follow(_ index: Int, on display: DisplaySpaces, linger: Double? = nil) {
    if !isShowing(display.id) {
      guard index != display.currentIndex else { return }
      show(display.currentIndex, on: display)
    }
    guard dots.indices.contains(index) else { return }
    trackPointer()
    if index != current {
      activate(index, animated: true)
      startDriver()
    }
    scheduleHide(after: linger)
  }

  func isShowing(_ displayID: String) -> Bool { isShown && display?.id == displayID }

  func hold(on display: DisplaySpaces) {
    isHeld = true
    let keepsCurrent = isShowing(display.id) && dots.count == display.spaces.count
    show(
      keepsCurrent ? current : display.currentIndex, on: display, linger: remainingLinger)
  }

  func release() {
    guard isHeld else { return }
    isHeld = false
    guard isShown, !isMenuOpen else { return }
    if remainingLinger > 0 { scheduleHide(after: remainingLinger) } else { dismiss() }
  }

  func dismiss() {
    hideTask?.cancel()
    hide()
  }

  func preview(_ step: Int, on display: DisplaySpaces) {
    replayTask?.cancel()
    guard step == 0 else {
      let base = isShowing(display.id) ? current : display.currentIndex
      return show(min(max(base + step, 0), display.spaces.count - 1), on: display)
    }
    guard isShown else { return show(display.currentIndex, on: display) }
    hide()
    let delay = style.curve.hideDuration + 0.15
    replayTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(delay))
      guard let self, !Task.isCancelled else { return }
      self.show(display.currentIndex, on: display)
    }
  }

  private var remainingLinger: Double { max(lingerEnd - CACurrentMediaTime(), 0) }
  private var reducesMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
  private var rowCenterY: CGFloat { shape.menuBarBottom - style.notchGap }

  private func activate(_ current: Int, animated: Bool) {
    self.current = current
    for index in dots.indices {
      let isCurrent = index == current
      let duration = isCurrent ? Self.lightDuration : style.changeDuration
      dots[index].activation.animate(to: isCurrent ? 1 : 0, duration: animated ? duration : 0)
    }
  }

  private func setShown(_ shown: Bool) {
    guard shown != isShown else { return }
    isShown = shown
    hitPanel.alphaValue = shown ? 1 : 0
    hitPanel.ignoresMouseEvents = !shown
    if shown {
      capsule.forgetDrop()
      for window in dots.flatMap(\.windows) { window.forgetDrop() }
      hitPanel.setFrame(hitRect, display: false)
      let curve = style.curve
      presence.animate(to: 1, duration: curve.appearDuration, bounce: curve.appearBounce)
    } else {
      let curve = style.curve
      presence.animate(to: 0, duration: curve.hideDuration, bounce: curve.hideBounce)
    }
    startDriver()
  }

  private func scheduleHide(after delay: Double? = nil) {
    hideTask?.cancel()
    let linger = delay ?? style.linger
    lingerEnd = CACurrentMediaTime() + linger
    guard !isHeld, !isMenuOpen else { return }
    hideTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(linger), tolerance: .milliseconds(50))
      guard let self, !Task.isCancelled else { return }
      self.trackPointer()
      if self.isHovered { self.scheduleHide() } else { self.hide() }
    }
  }

  private func hide() {
    endPress()
    setHovered(false)
    setHoveredIndex(nil)
    setShown(false)
  }

  private func rebuild(count: Int) {
    while dots.count > count { for window in dots.removeLast().windows { window.close() } }
    var added: [NSWindow] = []
    while dots.count < count {
      let windows = DotState.allCases.indices.map {
        OverlayWindow(DotView(), level: NSWindow.Level(rawValue: level.rawValue + $0 + 1))
      }
      dots.append(Dot(windows: windows))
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
      _ = style.theme
      _ = style.entry
      for item in Tunable.all { _ = style[keyPath: item.keyPath] }
    } onChange: { [weak self] in
      Task { @MainActor in
        guard let self else { return }
        self.style.save()
        self.renderAll()
        self.startDriver()
        self.observeStyle()
      }
    }
  }

  private func renderAll() {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    let size = style.capsuleSize(count: dots.count)
    let look = style.look
    capsule.setFrame(
      size: windowSize(
        width: size.width / 2 + Self.glassMargin, height: size.height / 2 + Self.glassMargin),
      anchor: anchor(at: 0))
    capsule.content.setFrameSize(size)
    capsule.content.cornerRadius = size.height / 2
    for (index, dot) in dots.enumerated() {
      let offset = offset(of: index)
      for (window, look) in zip(dot.windows, [look.inactive, look.hovered, look.active]) {
        let reach = look.reach(diameter: style.dot)
        window.setFrame(
          size: windowSize(width: reach, height: reach, shift: abs(offset)),
          anchor: anchor(at: offset))
        window.content.dot.render(look, diameter: style.dot, scale: shape.scale)
      }
    }
    layOut()
    CATransaction.commit()
  }

  private func offset(of index: Int) -> CGFloat {
    (Double(index) - Double(dots.count - 1) / 2) * (style.dot + style.spacing)
  }

  private func anchor(at offset: CGFloat) -> CGPoint {
    CGPoint(x: shape.midX + offset, y: rowCenterY)
  }

  private func layOut(spring: CASpringAnimation? = nil) {
    capsule.layOut(anchor: anchor(at: 0), shift: 0, scale: zoom, spring: spring)
    for (index, dot) in dots.enumerated() {
      let offset = offset(of: index)
      for window in dot.windows {
        window.layOut(
          anchor: anchor(at: offset), shift: offset * (zoom - 1), scale: zoom, spring: spring)
      }
    }
    if isShown { hitPanel.setFrame(hitRect, display: false) }
  }

  private func windowSize(width: Double, height: Double, shift: Double = 0) -> CGSize {
    let growth = max(style.pressGrowth - 1, 0) * Self.flexPeak
    let zoom = max(style.hoverScale, 1) * 1.5 - 0.5 + growth
    return CGSize(
      width: 2 * (width * zoom + shift * (zoom - 1) + 2).rounded(.up),
      height: 2 * (height * zoom + 2).rounded(.up))
  }

  private func startDriver() {
    guard timer == nil else { return }
    lastTick = CACurrentMediaTime()
    let timer = Timer(timeInterval: shape.frameInterval, repeats: true) { [weak self] _ in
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
    presence.step(interval)
    for index in dots.indices {
      dots[index].activation.step(interval)
      dots[index].hover.step(interval)
    }
    trackPointer()
    apply()
    followGlass(at: now)
    if presence.isSettled, dots.allSatisfy(\.isSettled), now >= flexEnd {
      timer?.invalidate()
      timer = nil
    }
  }

  private func apply() {
    let shown = min(max(presence.value, 0), 1)
    let drop = reducesMotion ? 0 : (1 - presence.value) * style.curve.drop
    let look = style.look
    var frame = OverlayFrame(screenTop: shape.top)
    capsule.place(drop: drop, alpha: shown, in: &frame)
    for dot in dots {
      for (window, alpha) in zip(dot.windows, dot.alphas(look)) {
        window.place(drop: drop, alpha: alpha * shown, in: &frame)
      }
    }
    frame.commit()
  }

  private func followGlass(at now: CFTimeInterval) {
    let glass = capsule.content
    if style.glow != .system || glow != .system {
      glow = style.glow
      if glow.apply(to: glass) { flexEnd = now + Self.flexRest }
    }
    let flex = GlassFlex(glass)
    guard flex != self.flex else { return }
    self.flex = flex
    flexEnd = now + Self.flexRest
    let grown = flex.grown(by: style.pressGrowth)
    if let layer = glass.layer { layer.sublayerTransform = grown.correction(of: flex, in: layer) }
    for (index, dot) in dots.enumerated() {
      let transform = grown.transform(at: offset(of: index))
      for window in dot.windows { window.content.layer?.sublayerTransform = transform }
    }
  }

  private var hitRect: CGRect {
    let size = style.capsuleSize(count: dots.count)
    let width = size.width * zoom
    let height = size.height * zoom
    let bottom = rowCenterY - height / 2
    return CGRect(
      x: shape.midX - width / 2, y: bottom, width: width,
      height: min(bottom + height, shape.menuBarBottom) - bottom)
  }

  private func trackPointer() {
    guard isShown, !isMenuOpen else { return }
    if isPressed, NSEvent.pressedMouseButtons & 1 == 0 { endPress() }
    let location = NSEvent.mouseLocation
    let inside = hitRect.contains(location)
    let hovered = inside || isPressed
    if hovered != isHovered {
      setHovered(hovered)
      if !hovered { scheduleHide() }
    }
    setHoveredIndex(inside ? dotIndex(at: location) : nil)
  }

  private func setHovered(_ hovered: Bool) {
    guard hovered != isHovered else { return }
    isHovered = hovered
    watchExit(hovered)
    zoom = hovered && !reducesMotion ? style.hoverScale : 1
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    layOut(
      spring: CASpringAnimation(
        perceptualDuration: style.hoverDuration, bounce: style.hoverBounce))
    CATransaction.commit()
  }

  private func watchExit(_ isWatching: Bool) {
    if let exitMonitor { NSEvent.removeMonitor(exitMonitor) }
    exitMonitor = nil
    guard isWatching else { return }
    exitMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) {
      [weak self] _ in
      MainActor.assumeIsolated { self?.trackPointer() }
    }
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
    let pitch = (style.dot + style.spacing) * zoom
    let first = shape.midX - Double(count - 1) / 2 * pitch
    let index = Int(((location.x - first) / pitch).rounded())
    return min(max(index, 0), count - 1)
  }

  private func handleMouse(_ type: NSEvent.EventType, control: Bool) -> Bool {
    if type == .rightMouseDown || (type == .leftMouseDown && control) {
      guard isHovered, let menu else { return false }
      showMenu(menu)
      return true
    }
    switch type {
    case .leftMouseDown where isHovered:
      isPressed = true
      pressGlass(type)
    case .leftMouseDragged where isPressed:
      pressGlass(type)
      trackPointer()
    case .leftMouseUp:
      if !control { select() }
      endPress()
      trackPointer()
    default: break
    }
    return false
  }

  private func endPress() {
    guard isPressed else { return }
    isPressed = false
    pressGlass(.leftMouseUp)
  }

  private func pressGlass(_ type: NSEvent.EventType) {
    let pointer = NSEvent.mouseLocation
    let center = anchor(at: 0)
    let point = CGPoint(
      x: center.x + (pointer.x - center.x) / zoom, y: center.y + (pointer.y - center.y) / zoom)
    capsule.send(type, at: point)
    flexEnd = CACurrentMediaTime() + Self.flexRest
    startDriver()
  }

  private func select() {
    guard isHovered, let index = hoveredIndex, let display, display.spaces.indices.contains(index)
    else { return }
    onSelect?(display.spaces[index], display)
  }

  private func showMenu(_ menu: NSMenu) {
    endPress()
    isMenuOpen = true
    hideTask?.cancel()
    menu.popUp(
      positioning: nil, at: NSPoint(x: NSEvent.mouseLocation.x, y: hitRect.minY - 4), in: nil)
    isMenuOpen = false
    trackPointer()
    scheduleHide()
  }
}
