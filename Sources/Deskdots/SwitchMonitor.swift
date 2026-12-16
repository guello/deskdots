import AppKit

enum SwipePhase: Int64 {
  case began = 1
  case changed = 2
  case ended = 4
  case cancelled = 8
}

struct DockSwipe {
  let phase: SwipePhase
  let progress: Double
  let velocity: Double
}

private enum GestureField {
  static let hidType = CGEventField(rawValue: 110)!
  static let motion = CGEventField(rawValue: 123)!
  static let progress = CGEventField(rawValue: 124)!
  static let velocity = CGEventField(rawValue: 129)!
  static let phase = CGEventField(rawValue: 132)!
  static let dockControlType: UInt32 = 30
  static let dockSwipe: Int64 = 23
  static let horizontal: Int64 = 1
}

private enum TapInput {
  case modifiers(CGEventFlags)
  case key(CGKeyCode, CGEventFlags)
  case swipe(DockSwipe)
  case disabled
}

private func tapInput(_ type: CGEventType, _ event: CGEvent) -> TapInput? {
  switch type {
  case .tapDisabledByTimeout, .tapDisabledByUserInput:
    return .disabled
  case .flagsChanged:
    return .modifiers(event.flags)
  case .keyDown:
    guard event.getIntegerValueField(.keyboardEventAutorepeat) == 0 else { return nil }
    return .key(CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode)), event.flags)
  default:
    guard type.rawValue == GestureField.dockControlType,
      event.getIntegerValueField(GestureField.hidType) == GestureField.dockSwipe,
      event.getIntegerValueField(GestureField.motion) == GestureField.horizontal,
      let phase = SwipePhase(rawValue: event.getIntegerValueField(GestureField.phase))
    else { return nil }
    return .swipe(
      DockSwipe(
        phase: phase, progress: event.getDoubleValueField(GestureField.progress),
        velocity: event.getDoubleValueField(GestureField.velocity)))
  }
}

private func tapCallback(
  _: CGEventTapProxy, _ type: CGEventType, _ event: CGEvent, _ info: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
  if let info, let input = tapInput(type, event) {
    let address = UInt(bitPattern: info)
    MainActor.assumeIsolated {
      Unmanaged<SwitchMonitor>.fromOpaque(UnsafeRawPointer(bitPattern: address)!)
        .takeUnretainedValue().handle(input)
    }
  }
  return Unmanaged.passUnretained(event)
}

@MainActor final class SwitchMonitor {
  var onTrigger: (() -> Void)?
  var onSwipe: ((DockSwipe) -> Void)?

  private var tap: CFMachPort?
  private var keyTap: CFMachPort?
  private var listensToKeys = false
  private var triggers = MissionControlShortcut.triggers()

  private var isRunning: Bool { tap.map { CGEvent.tapIsEnabled(tap: $0) } ?? false }

  func start() {
    guard !isRunning else { return }
    stop()
    tap = makeTap(1 << CGEventType.flagsChanged.rawValue | 1 << GestureField.dockControlType)
    keyTap = makeTap(1 << CGEventType.keyDown.rawValue)
    guard tap != nil, let keyTap else { return stop() }
    CGEvent.tapEnable(tap: keyTap, enable: false)
    reloadShortcuts()
  }

  func stop() {
    for port in [tap, keyTap] {
      if let port { CFMachPortInvalidate(port) }
    }
    tap = nil
    keyTap = nil
    listensToKeys = false
  }

  func reloadShortcuts() {
    triggers = MissionControlShortcut.triggers()
    listenToKeys(with: CGEventSource.flagsState(.combinedSessionState))
  }

  private func makeTap(_ mask: CGEventMask) -> CFMachPort? {
    guard let tap = makeTap(mask, .listenOnly) ?? makeTap(mask, .defaultTap) else { return nil }
    CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
    return tap
  }

  private func makeTap(_ mask: CGEventMask, _ options: CGEventTapOptions) -> CFMachPort? {
    CGEvent.tapCreate(
      tap: .cgSessionEventTap, place: .headInsertEventTap, options: options, eventsOfInterest: mask,
      callback: tapCallback, userInfo: Unmanaged.passUnretained(self).toOpaque())
  }

  private func listenToKeys(with flags: CGEventFlags) {
    let listens = triggers.contains { flags.rawValue & $0.modifierBits == $0.modifierBits }
    guard let keyTap, listens != listensToKeys else { return }
    listensToKeys = listens
    CGEvent.tapEnable(tap: keyTap, enable: listens)
  }

  fileprivate func handle(_ input: TapInput) {
    switch input {
    case .disabled:
      let lostEvents = !isRunning
      if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
      if let keyTap, listensToKeys { CGEvent.tapEnable(tap: keyTap, enable: true) }
      if lostEvents { onSwipe?(DockSwipe(phase: .cancelled, progress: 0, velocity: 0)) }
    case .modifiers(let flags):
      listenToKeys(with: flags)
    case .key(let keyCode, let flags):
      if triggers.contains(ShortcutKey(keyCode: keyCode, flags: flags)) { onTrigger?() }
    case .swipe(let swipe):
      onSwipe?(swipe)
    }
  }
}
