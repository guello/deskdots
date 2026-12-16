import AppKit
import SkyLight

private final class SentinelWindow: NSWindow {
  override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
    frameRect
  }
}

@MainActor final class SlideTracker {
  var onMove: ((String, Int) -> Void)?

  private struct Slot {
    let display: String
    let index: Int
    let slot: Int
  }

  private static let count = 8
  private static let settleDelay = 0.5
  private static let coalesceDelay = 0.006

  private var layout: [String: [Int]] = [:]
  private var frames: [String: CGRect] = [:]
  private var windows: [ObjectIdentifier: SentinelWindow] = [:]
  private var slots: [ObjectIdentifier: Slot] = [:]
  private var visible: [String: [Int: Set<Int>]] = [:]
  private var lastChange: [String: Slot] = [:]
  private var positions: [String: Double] = [:]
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
      displays.map { ($0.id, $0.spaces.map(\.id)) }, uniquingKeysWith: { first, _ in first })
    let wantedFrames = Dictionary(
      displays.compactMap { display in display.screen.map { (display.id, $0.frame) } },
      uniquingKeysWith: { first, _ in first })
    guard wanted != layout || wantedFrames != frames else { return }
    layout = wanted
    frames = wantedFrames
    for window in windows.values {
      window.orderOut(nil)
      window.close()
    }
    windows = [:]
    slots = [:]
    visible = [:]
    lastChange = [:]
    settledAt = CACurrentMediaTime() + Self.settleDelay
    settle(displays)
    for display in displays {
      guard let frame = wantedFrames[display.id] else { continue }
      for (index, space) in display.spaces.enumerated() where !space.isFullScreen {
        visible[display.id, default: [:]][index] = []
        for slot in 0..<Self.count {
          let window = makeWindow(
            at: CGPoint(x: frame.minX + frame.width * Self.fraction(slot), y: frame.maxY - 1))
          window.orderFrontRegardless()
          SLSMoveWindowsToManagedSpace(
            CGSMainConnectionID(), [NSNumber(value: window.windowNumber)] as CFArray,
            UInt64(space.id))
          slots[ObjectIdentifier(window)] = Slot(display: display.id, index: index, slot: slot)
          windows[ObjectIdentifier(window)] = window
        }
      }
    }
  }

  func settle(_ displays: [DisplaySpaces]) {
    for display in displays {
      positions[display.id] = Double(display.spaces.firstIndex { $0.id == display.currentID } ?? 0)
    }
  }

  private static func fraction(_ slot: Int) -> Double {
    (Double(slot) + 0.5) / Double(count)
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
    guard let window = windows[id], let slot = slots[id] else { return }
    var set = visible[slot.display]?[slot.index] ?? []
    if window.occlusionState.contains(.visible) {
      set.insert(slot.slot)
    } else {
      set.remove(slot.slot)
    }
    visible[slot.display, default: [:]][slot.index] = set
    guard CACurrentMediaTime() >= settledAt else { return }
    lastChange[slot.display] = slot
    guard !isFlushScheduled else { return }
    isFlushScheduled = true
    DispatchQueue.main.asyncAfter(deadline: .now() + Self.coalesceDelay) { [weak self] in
      MainActor.assumeIsolated { self?.flush() }
    }
  }

  private func flush() {
    isFlushScheduled = false
    let changes = lastChange
    lastChange = [:]
    for (display, slot) in changes {
      guard
        let position = Self.position(
          of: visible[display]?[slot.index] ?? [], changed: slot.slot, on: slot.index),
        let last = positions[display], position != last
      else { continue }
      let target = Int(position.rounded(position > last ? .up : .down))
      guard visible[display]?[target]?.isEmpty != true else { continue }
      positions[display] = position
      onMove?(display, target)
    }
  }

  static func position(of visible: Set<Int>, changed: Int, on index: Int) -> Double? {
    guard !visible.isEmpty else { return nil }
    if visible.count == count { return Double(index) }
    if visible == Set(0..<visible.count), [visible.count - 1, visible.count].contains(changed) {
      return Double(index) - 1 + fraction(changed)
    }
    if visible == Set((count - visible.count)..<count),
      [count - visible.count - 1, count - visible.count].contains(changed)
    {
      return Double(index) + fraction(changed)
    }
    return nil
  }
}
