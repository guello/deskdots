import AppKit
import QuartzCore
import SkyLight

enum PageDotsMetrics {
  static let hitPadding: CGFloat = 8
  static let hoverDuration = 0.3
  static let hoverBounce = 0.25
  static let hoverIndexDuration = 0.15
  static let hoverEmphasis = 0.35
  static let trackDuration = 0.1
  static let frameInterval = 1.0 / 120
}

@MainActor final class DesktopHUD {
  let style = PageDotsStyle()
  var onSelect: ((Space, DisplaySpaces) -> Void)?
  var isHeld = false {
    didSet { if isHeld { hideTask?.cancel() } else if isShown { scheduleHide() } }
  }

  private let level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.overlayWindow)))
  private let space: UInt64
  private let hitPanel: NSPanel
  private var bases: [DotWindow] = []
  private var highlights: [DotWindow] = []
  private var presence: [Spring] = []
  private var hover: [Spring] = []
  private var position = Spring(0)
  private var zoom = Spring(1)
  private var renderedZoom = 1.0
  private var spaces: [Space] = []
  private var display: DisplaySpaces?
  private var currentID = 0
  private var isShown = false
  private var isHovered = false
  private var hoveredIndex: Int?
  private var hideTask: Task<Void, Never>?
  private var replayTask: Task<Void, Never>?
  private var timer: Timer?
  private var lastTick: CFTimeInterval = 0
  private var clickMonitor: Any?

  init() {
    let connection = CGSMainConnectionID()
    space = SLSSpaceCreate(connection, 1, 0)
    SLSSpaceSetAbsoluteLevel(connection, space, 0)
    SLSShowSpaces(connection, [NSNumber(value: space)] as CFArray)
    hitPanel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 1, height: 1), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    hitPanel.isOpaque = false
    hitPanel.backgroundColor = NSColor(white: 1, alpha: 0.004)
    hitPanel.hasShadow = false
    hitPanel.ignoresMouseEvents = true
    hitPanel.alphaValue = 0
    hitPanel.level = NSWindow.Level(rawValue: level.rawValue + 2)
    hitPanel.collectionBehavior = [.ignoresCycle, .fullScreenAuxiliary]
    hitPanel.animationBehavior = .none
    hitPanel.orderFrontRegardless()
    pin([hitPanel])
    style.load()
    observeStyle()
    clickMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseUp) { [weak self] event in
      MainActor.assumeIsolated { self?.handleClick() }
      return event
    }
  }

  func show(_ spaceID: Int, on display: DisplaySpaces) {
    let movesDisplay = self.display?.id != display.id
    self.display = display
    spaces = display.spaces
    currentID = spaceID
    if bases.count != spaces.count { rebuild(count: spaces.count) }
    let index = Double(spaces.firstIndex { $0.id == spaceID } ?? 0)
    let isGone = presence.allSatisfy { $0.value < 0.01 }
    if movesDisplay || (!isShown && isGone) {
      position.set(index)
    } else {
      position.animate(to: index, duration: style.changeDuration)
    }
    setShown(true)
    apply()
    scheduleHide()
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
    hideTask?.cancel()
    let index = Double(spaces.firstIndex { $0.id == currentID } ?? 0)
    position.animate(to: index + Double(offset), duration: PageDotsMetrics.trackDuration)
    startDriver()
  }

  private var reducesMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
  private var screen: NSScreen? { display?.screen }
  private var menuBarBottom: CGFloat { screen.map { $0.frame.maxY - $0.notchBottomInset } ?? 0 }
  private var midX: CGFloat { screen?.frame.midX ?? 0 }
  private var rowCenterY: CGFloat { menuBarBottom - style.notchGap }

  private func setShown(_ shown: Bool) {
    guard shown != isShown else { return }
    isShown = shown
    hitPanel.alphaValue = shown ? 1 : 0
    let middle = Double(presence.count - 1) / 2
    for index in presence.indices {
      let distance = abs(Double(index) - middle)
      if shown {
        presence[index].animate(to: 1, duration: style.appearDuration, bounce: style.appearBounce, delay: distance * style.stagger)
      } else {
        presence[index].animate(to: 0, duration: style.hideDuration, delay: (middle - distance) * style.stagger)
      }
    }
    startDriver()
  }

  private func scheduleHide() {
    hideTask?.cancel()
    guard !isHovered, !isHeld else { return }
    let linger = style.linger
    hideTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(linger))
      guard let self, !Task.isCancelled else { return }
      self.hide()
    }
  }

  private func hide() {
    setHovered(false)
    setHoveredIndex(nil)
    setShown(false)
    hitPanel.ignoresMouseEvents = true
  }

  private func rebuild(count: Int) {
    while bases.count > count {
      bases.removeLast().close()
      highlights.removeLast().close()
      presence.removeLast()
      hover.removeLast()
    }
    var added: [NSWindow] = []
    while bases.count < count {
      let base = DotWindow(kind: .base, level: level)
      let highlight = DotWindow(kind: .highlight, level: NSWindow.Level(rawValue: level.rawValue + 1))
      base.render(style, scale: zoom.value)
      highlight.render(style, scale: zoom.value)
      bases.append(base)
      highlights.append(highlight)
      presence.append(Spring(isShown ? 1 : 0))
      hover.append(Spring(0))
      added += [base.panel, highlight.panel]
    }
    if !added.isEmpty { pin(added) }
  }

  private func pin(_ windows: [NSWindow]) {
    let numbers = windows.map { NSNumber(value: Int32($0.windowNumber)) }
    SLSAddWindowsToSpaces(CGSMainConnectionID(), numbers as CFArray, [NSNumber(value: space)] as CFArray)
  }

  private func observeStyle() {
    withObservationTracking {
      for item in TunableSection.all.flatMap(\.items) { _ = style[keyPath: item.keyPath] }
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
    renderedZoom = zoom.value
    for window in bases + highlights { window.render(style, scale: zoom.value) }
  }

  private func startDriver() {
    guard timer == nil else { return }
    lastTick = CACurrentMediaTime()
    let timer = Timer(timeInterval: PageDotsMetrics.frameInterval, repeats: true) { [weak self] _ in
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
    position.step(interval)
    zoom.step(interval)
    for index in presence.indices {
      presence[index].step(interval)
      hover[index].step(interval)
    }
    if isShown { trackPointer() }
    apply()
    let isSettled = position.isSettled && zoom.isSettled && presence.allSatisfy(\.isSettled) && hover.allSatisfy(\.isSettled)
    if !isShown && isSettled {
      timer?.invalidate()
      timer = nil
    }
  }

  private func apply() {
    guard let screen else { return }
    if abs(zoom.value - renderedZoom) > 0.0005 { renderAll() }
    let pitch = (style.dot + style.spacing) * zoom.value
    let middle = Double(bases.count - 1) / 2
    for index in bases.indices {
      let shown = presence[index].value
      let drop = reducesMotion ? 0 : (1 - shown) * style.drop
      let center = CGPoint(x: midX + (Double(index) - middle) * pitch, y: rowCenterY + drop)
      let alpha = min(max(shown, 0), 1)
      let emphasis = min(1, max(0, 1 - abs(Double(index) - position.value)) + hover[index].value)
      bases[index].place(center: center, alpha: alpha, scaleFactor: screen.backingScaleFactor)
      highlights[index].place(center: center, alpha: alpha * emphasis, scaleFactor: screen.backingScaleFactor)
    }
    if isShown, hitPanel.frame != hitRect { hitPanel.setFrame(hitRect, display: false) }
  }

  private var hitRect: CGRect {
    let width = style.rowWidth(count: bases.count) * zoom.value
    let height = style.dot * zoom.value
    let row = CGRect(x: midX - width / 2, y: rowCenterY - height / 2, width: width, height: height)
      .insetBy(dx: -PageDotsMetrics.hitPadding, dy: -PageDotsMetrics.hitPadding)
    return CGRect(x: row.minX, y: row.minY, width: row.width, height: min(row.maxY, menuBarBottom) - row.minY)
  }

  private func trackPointer() {
    let location = NSEvent.mouseLocation
    let inside = hitRect.contains(location)
    hitPanel.ignoresMouseEvents = !inside
    if inside != isHovered {
      setHovered(inside)
      if inside { hideTask?.cancel() } else { scheduleHide() }
    }
    setHoveredIndex(inside ? dotIndex(at: location) : nil)
  }

  private func setHovered(_ hovered: Bool) {
    guard hovered != isHovered else { return }
    isHovered = hovered
    zoom.animate(to: hovered && !reducesMotion ? style.hoverScale : 1, duration: PageDotsMetrics.hoverDuration, bounce: PageDotsMetrics.hoverBounce)
    startDriver()
  }

  private func setHoveredIndex(_ index: Int?) {
    guard index != hoveredIndex else { return }
    hoveredIndex = index
    for item in hover.indices {
      hover[item].animate(to: item == index ? PageDotsMetrics.hoverEmphasis : 0, duration: PageDotsMetrics.hoverIndexDuration)
    }
    startDriver()
  }

  private func dotIndex(at location: CGPoint) -> Int? {
    let count = bases.count
    guard count > 0 else { return nil }
    let pitch = (style.dot + style.spacing) * zoom.value
    let first = midX - Double(count - 1) / 2 * pitch
    let index = Int(((location.x - first) / pitch).rounded())
    return min(max(index, 0), count - 1)
  }

  private func handleClick() {
    guard isHovered, let index = hoveredIndex, let display, spaces.indices.contains(index) else { return }
    onSelect?(spaces[index], display)
  }
}
