import AppKit
import SkyLight

private final class SentinelWindow: NSWindow {
  override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
    frameRect
  }
}

@MainActor final class SlideTracker {
  var onMove: ((String, Int) -> Void)?
  var isHeld = false

  private struct Sentinel {
    let window: SentinelWindow
    let display: String
    let spaceID: Int
    let slot: Int
  }

  private struct Desktop {
    let space: Space
    var visible: Set<Int> = []
    var measured: Set<Int> = []
  }

  private static let edgeInset = 0.025
  private static let settleDelay = 0.5
  private static let coalesceDelay = 0.004
  private static let restDelay = 0.3
  private static let reportDelay = 1.5

  private var layout: [String: [Space]] = [:]
  private var frames: [String: CGRect] = [:]
  private var sentinels: [ObjectIdentifier: Sentinel] = [:]
  private var desktops: [String: [Desktop]] = [:]
  private var changed: [String: Set<Int>] = [:]
  private var current: [String: Int] = [:]
  private var slides: [String: (slide: Slide, time: CFTimeInterval)] = [:]
  private var settledAt: CFTimeInterval = 0
  private var isFlushScheduled = false

  init() {
    NotificationCenter.default.addObserver(
      forName: NSWindow.didChangeOcclusionStateNotification, object: nil, queue: .main
    ) { [weak self] note in
      guard let object = note.object as AnyObject? else { return }
      let id = ObjectIdentifier(object)
      MainActor.assumeIsolated { self?.handle(id) }
    }
  }

  func update(_ displays: [DisplaySpaces]) {
    let wanted = Dictionary(
      displays.map { ($0.id, $0.spaces) }, uniquingKeysWith: { first, _ in first })
    let wantedFrames = Dictionary(
      displays.compactMap { display in display.screen.map { (display.id, $0.frame) } },
      uniquingKeysWith: { first, _ in first })
    guard wanted != layout || wantedFrames != frames else { return }
    let moved = desktops.keys.filter { frames[$0] != wantedFrames[$0] }
    let kept = desktops.filter { !moved.contains($0.key) }
    layout = wanted
    frames = wantedFrames
    for (id, sentinel) in sentinels
    where moved.contains(sentinel.display)
      || wanted[sentinel.display]?.contains(where: { $0.id == sentinel.spaceID }) != true
    {
      sentinel.window.orderOut(nil)
      sentinel.window.close()
      sentinels[id] = nil
    }
    changed = [:]
    settledAt = CACurrentMediaTime() + Self.settleDelay
    for display in displays {
      let old = kept[display.id] ?? []
      desktops[display.id] = display.spaces.map { space in
        old.first { $0.space.id == space.id } ?? Desktop(space: space)
      }
      settle(display)
      guard let frame = wantedFrames[display.id] else { continue }
      for space in display.spaces where !old.contains(where: { $0.space.id == space.id }) {
        addSentinels(to: space, on: display.id, frame: frame)
      }
    }
    desktops = desktops.filter { wanted[$0.key] != nil }
  }

  private func addSentinels(to space: Space, on display: String, frame: CGRect) {
    let windows = (0..<Slide.slots).map { slot in
      let window = makeWindow(
        at: CGPoint(x: frame.minX + frame.width * Self.fraction(slot), y: frame.maxY - 1))
      sentinels[ObjectIdentifier(window)] = Sentinel(
        window: window, display: display, spaceID: space.id, slot: slot)
      window.orderFrontRegardless()
      return NSNumber(value: window.windowNumber)
    }
    SLSMoveWindowsToManagedSpace(CGSMainConnectionID(), windows as CFArray, UInt64(space.id))
  }

  func settle(_ display: DisplaySpaces) {
    current[display.id] = display.currentIndex
    slides[display.id] = nil
  }

  func index(on display: DisplaySpaces) -> Int {
    guard let index = current[display.id], display.spaces.indices.contains(index),
      isHeld
        || slides[display.id].map({ CACurrentMediaTime() - $0.time < Self.reportDelay }) == true
    else { return display.currentIndex }
    return index
  }

  func isMoving(on display: String) -> Bool {
    guard !isHeld else { return true }
    guard let last = slides[display] else { return false }
    return last.slide.isBetweenDesktops && CACurrentMediaTime() - last.time < Self.restDelay
  }

  private static func fraction(_ slot: Int) -> Double {
    edgeInset + Double(slot) / Double(Slide.slots - 1) * (1 - 2 * edgeInset)
  }

  private func makeWindow(at origin: CGPoint) -> SentinelWindow {
    let window = SentinelWindow(
      contentRect: NSRect(origin: origin, size: CGSize(width: 1, height: 1)),
      styleMask: [.borderless], backing: .buffered, defer: false)
    window.isOpaque = false
    window.backgroundColor = NSColor(white: 0, alpha: 0.01)
    window.ignoresMouseEvents = true
    window.hasShadow = false
    window.isReleasedWhenClosed = false
    window.animationBehavior = .none
    window.collectionBehavior = [.ignoresCycle, .stationary]
    window.isExcludedFromWindowsMenu = true
    window.setAccessibilityElement(false)
    return window
  }

  private func handle(_ id: ObjectIdentifier) {
    guard let sentinel = sentinels[id],
      let index = layout[sentinel.display]?.firstIndex(where: { $0.id == sentinel.spaceID })
    else { return }
    if sentinel.window.occlusionState.contains(.visible) {
      desktops[sentinel.display]?[index].visible.insert(sentinel.slot)
    } else {
      desktops[sentinel.display]?[index].visible.remove(sentinel.slot)
    }
    changed[sentinel.display, default: []].insert(index)
    guard !isFlushScheduled else { return }
    isFlushScheduled = true
    DispatchQueue.main.asyncAfter(deadline: .now() + Self.coalesceDelay) { [weak self] in
      MainActor.assumeIsolated { self?.flush() }
    }
  }

  private func flush() {
    isFlushScheduled = false
    let now = CACurrentMediaTime()
    for (display, indices) in changed {
      let found = indices.sorted().compactMap { measure(display, $0) }
      guard now >= settledAt, let slide = found.last(where: \.isForward) ?? found.first
      else { continue }
      let target = slide.target(from: current[display] ?? slide.target, isHeld: isHeld)
      current[display] = target
      slides[display] = (slide, now)
      onMove?(display, target)
    }
    changed = [:]
  }

  private func measure(_ display: String, _ index: Int) -> Slide? {
    guard let desktop = desktops[display]?[index] else { return nil }
    desktops[display]?[index].measured = desktop.visible
    guard let slide = Slide(from: desktop.measured, to: desktop.visible, on: index),
      let all = desktops[display], all.indices.contains(slide.target)
    else { return nil }
    let target = all[slide.target]
    return isMoving(on: display) || target.space.isFullScreen || !target.visible.isEmpty
      ? slide : nil
  }
}
