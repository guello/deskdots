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
  case key(CGKeyCode, CGEventFlags)
  case swipe(DockSwipe)
  case disabled
}

private func tapInput(_ type: CGEventType, _ event: CGEvent) -> TapInput? {
  switch type {
  case .tapDisabledByTimeout, .tapDisabledByUserInput:
    return .disabled
  case .keyDown:
    guard event.getIntegerValueField(.keyboardEventAutorepeat) == 0 else { return nil }
    return .key(CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode)), event.flags)
  default:
    guard type.rawValue == GestureField.dockControlType,
      event.getIntegerValueField(GestureField.hidType) == GestureField.dockSwipe,
      event.getIntegerValueField(GestureField.motion) == GestureField.horizontal,
      let phase = SwipePhase(rawValue: event.getIntegerValueField(GestureField.phase))
    else { return nil }
    return .swipe(DockSwipe(phase: phase, progress: event.getDoubleValueField(GestureField.progress), velocity: event.getDoubleValueField(GestureField.velocity)))
  }
}

private func tapCallback(_: CGEventTapProxy, _ type: CGEventType, _ event: CGEvent, _ info: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
  if let info, let input = tapInput(type, event) {
    let address = UInt(bitPattern: info)
    MainActor.assumeIsolated {
      Unmanaged<SwitchMonitor>.fromOpaque(UnsafeRawPointer(bitPattern: address)!).takeUnretainedValue().handle(input)
    }
  }
  return Unmanaged.passUnretained(event)
}

@MainActor final class SwitchMonitor {
  var onTrigger: ((SwitchTrigger) -> Void)?
  var onSwipe: ((DockSwipe) -> Void)?

  private var tap: CFMachPort?
  private var triggers = MissionControlShortcut.triggers()

  var isRunning: Bool { tap != nil }

  func start() {
    guard tap == nil else { return }
    let mask = CGEventMask(1 << CGEventType.keyDown.rawValue) | CGEventMask(1 << GestureField.dockControlType)
    guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask, callback: tapCallback, userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return }
    self.tap = tap
    CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
    CGEvent.tapEnable(tap: tap, enable: true)
  }

  func reloadShortcuts() {
    triggers = MissionControlShortcut.triggers()
  }

  fileprivate func handle(_ input: TapInput) {
    switch input {
    case .disabled:
      if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
    case .key(let keyCode, let flags):
      if let trigger = triggers[ShortcutKey(keyCode: keyCode, flags: flags)] { onTrigger?(trigger) }
    case .swipe(let swipe):
      onSwipe?(swipe)
    }
  }
}
