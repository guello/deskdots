import AppKit
import Carbon.HIToolbox

private func hotKeyHandler(_: EventHandlerCallRef?, _ event: EventRef?, _: UnsafeMutableRawPointer?)
  -> OSStatus
{
  var hotKeyID = EventHotKeyID()
  GetEventParameter(
    event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
    MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
  let id = hotKeyID.id
  MainActor.assumeIsolated { WindowMover.current?.handleHotKey(id) }
  return noErr
}

@MainActor final class WindowMover {
  fileprivate static var current: WindowMover?

  private static let messagingTimeout: Float = 0.5
  private static let sameWindowOverlap = 0.9

  static var isTrusted: Bool { AXIsProcessTrusted() }

  static func requestTrust() {
    AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
  }

  var onSwitch: (() -> Void)?
  var displays: () -> [DisplaySpaces] = { [] }

  private let source = CGEventSource(stateID: .privateState)
  private var hotKeys: [EventHotKeyRef] = []
  private var heldPoint: CGPoint?
  private var savedCursor: CGPoint?
  private var releaseTask: Task<Void, Never>?

  func start(with keys: MoveKeys) {
    Self.current = self
    var spec = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(GetApplicationEventTarget(), hotKeyHandler, 1, &spec, nil, nil)
    AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), Self.messagingTimeout)
    use(keys)
  }

  func use(_ keys: MoveKeys) {
    for hotKey in hotKeys { UnregisterEventHotKey(hotKey) }
    hotKeys = []
    guard keys != .off else { return }
    register(kVK_LeftArrow, keys, id: 1)
    register(kVK_RightArrow, keys, id: 2)
    for (index, keyCode) in MoveKeys.digits.enumerated() {
      register(keyCode, keys, id: UInt32(11 + index))
    }
  }

  func spaceDidChange() {
    guard heldPoint != nil else { return }
    releaseTask?.cancel()
    releaseTask = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(50))
      guard !Task.isCancelled else { return }
      self?.release()
    }
  }

  fileprivate func handleHotKey(_ id: UInt32) {
    switch id {
    case 1: move(to: .previous)
    case 2: move(to: .next)
    case 11...19: move(to: .desktop(Int(id) - 11))
    default: break
    }
  }

  private func register(_ keyCode: Int, _ keys: MoveKeys, id: UInt32) {
    var ref: EventHotKeyRef?
    let hotKeyID = EventHotKeyID(signature: OSType(0x4453_4B54), id: id)
    if RegisterEventHotKey(
      UInt32(keyCode), UInt32(keys.modifiers), hotKeyID, GetApplicationEventTarget(), 0, &ref)
      == noErr, let ref
    {
      hotKeys.append(ref)
    }
  }

  private func move(to destination: MoveDestination) {
    guard heldPoint == nil else { return }
    guard Self.isTrusted else {
      Self.requestTrust()
      return
    }
    let displays = displays()
    guard !CGEventSource.buttonState(.combinedSessionState, button: .left),
      let shortcut = MissionControlShortcut.read(destination.shortcutID),
      let point = grabPoint(),
      let display = display(at: point, in: displays),
      displays.target(of: destination, on: display) != nil
    else {
      NSSound.beep()
      return
    }
    releaseTask?.cancel()
    savedCursor = CGEvent(source: nil)?.location
    heldPoint = point
    postMouse(.mouseMoved, at: point)
    postMouse(.leftMouseDown, at: point)
    postMouse(.leftMouseDragged, at: CGPoint(x: point.x + 1, y: point.y))
    postMouse(.leftMouseDragged, at: point)
    releaseTask = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(50))
      guard let self, !Task.isCancelled else { return }
      self.postKey(shortcut, down: true)
      self.postKey(shortcut, down: false)
      self.onSwitch?()
      try? await Task.sleep(for: .seconds(1))
      guard !Task.isCancelled else { return }
      self.release()
    }
  }

  func release() {
    guard let point = heldPoint else { return }
    releaseTask?.cancel()
    heldPoint = nil
    postMouse(.leftMouseUp, at: point)
    if let savedCursor { CGWarpMouseCursorPosition(savedCursor) }
  }

  private func grabPoint() -> CGPoint? {
    guard let app = NSWorkspace.shared.frontmostApplication,
      let window = element(
        AXUIElementCreateApplication(app.processIdentifier), kAXFocusedWindowAttribute)
    else { return nil }
    if let fullScreen = attribute(window, "AXFullScreen") as? Bool, fullScreen { return nil }
    guard let windowFrame = frame(window),
      let closeButton = element(window, kAXCloseButtonAttribute),
      let buttonFrame = frame(closeButton)
    else { return nil }
    let point = CGPoint(
      x: windowFrame.minX + max(6, (buttonFrame.minX - windowFrame.minX) / 2), y: buttonFrame.midY)
    return isClickTarget(at: point, process: app.processIdentifier, frame: windowFrame)
      ? point : nil
  }

  private func isClickTarget(at point: CGPoint, process: pid_t, frame: CGRect) -> Bool {
    let number = NSWindow.windowNumber(at: flipped(point), belowWindowWithWindowNumber: 0)
    guard number > 0,
      let info =
        (CGWindowListCopyWindowInfo([.optionIncludingWindow], CGWindowID(number))
        as? [[String: Any]])?.first,
      info[kCGWindowOwnerPID as String] as? pid_t == process,
      let dictionary = info[kCGWindowBounds as String] as? [String: Any],
      let bounds = CGRect(dictionaryRepresentation: dictionary as CFDictionary)
    else { return false }
    let overlap = bounds.intersection(frame)
    let largest = max(bounds.width * bounds.height, frame.width * frame.height)
    return overlap.width * overlap.height >= largest * Self.sameWindowOverlap
  }

  private func display(at point: CGPoint, in displays: [DisplaySpaces]) -> DisplaySpaces? {
    displays.count == 1
      ? displays.first : displays.first { $0.screen?.frame.contains(flipped(point)) == true }
  }

  private func flipped(_ point: CGPoint) -> CGPoint {
    CGPoint(x: point.x, y: (NSScreen.screens.first?.frame.maxY ?? 0) - point.y)
  }

  private func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
    var value: CFTypeRef?
    return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success
      ? value : nil
  }

  private func element(_ parent: AXUIElement, _ name: String) -> AXUIElement? {
    guard let value = attribute(parent, name), CFGetTypeID(value) == AXUIElementGetTypeID() else {
      return nil
    }
    return (value as! AXUIElement)
  }

  private func frame(_ element: AXUIElement) -> CGRect? {
    guard let position = attribute(element, kAXPositionAttribute),
      CFGetTypeID(position) == AXValueGetTypeID(),
      let size = attribute(element, kAXSizeAttribute), CFGetTypeID(size) == AXValueGetTypeID()
    else { return nil }
    var origin = CGPoint.zero
    var extent = CGSize.zero
    guard AXValueGetValue(position as! AXValue, .cgPoint, &origin),
      AXValueGetValue(size as! AXValue, .cgSize, &extent)
    else { return nil }
    return CGRect(origin: origin, size: extent)
  }

  private func postMouse(_ type: CGEventType, at point: CGPoint) {
    let event = CGEvent(
      mouseEventSource: source, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
    event?.flags = []
    event?.post(tap: .cghidEventTap)
  }

  private func postKey(_ shortcut: MissionControlShortcut, down: Bool) {
    let event = CGEvent(keyboardEventSource: source, virtualKey: shortcut.keyCode, keyDown: down)
    event?.flags = shortcut.flags
    event?.post(tap: .cghidEventTap)
  }
}
