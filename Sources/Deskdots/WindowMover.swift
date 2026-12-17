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

  private struct Hold {
    let point: CGPoint
    let cursor: CGPoint?
    let displayID: String
    var destination: MoveDestination
    var targetID: Int
    var stepID: Int?
  }

  private static let messagingTimeout: Float = 0.5
  private static let grabDelay = 0.05
  private static let dropDelay = 0.05
  private static let stepTimeout = 1.5
  private static let sameWindowOverlap = 0.9

  static var isTrusted: Bool { AXIsProcessTrusted() }

  static func requestTrust() {
    AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
  }

  var onSwitch: (() -> Void)?
  var displays: () -> [DisplaySpaces] = { [] }

  private let source = CGEventSource(stateID: .privateState)
  private var hotKeys: [EventHotKeyRef] = []
  private var hold: Hold?
  private var holdTask: Task<Void, Never>?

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
    guard let hold, let stepID = hold.stepID, heldDisplay?.currentID != stepID else { return }
    step()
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
    if hold != nil { return extend(to: destination) }
    guard Self.isTrusted else { return Self.requestTrust() }
    let displays = displays()
    guard !CGEventSource.buttonState(.combinedSessionState, button: .left),
      MissionControlShortcut.read(destination.shortcutID) != nil,
      let point = grabPoint(),
      let display = display(at: point, in: displays),
      let target = displays.target(of: destination, on: display)
    else { return NSSound.beep() }
    hold = Hold(
      point: point, cursor: CGEvent(source: nil)?.location, displayID: display.id,
      destination: destination, targetID: target.id, stepID: display.currentID)
    postMouse(.mouseMoved, at: point)
    postMouse(.leftMouseDown, at: point)
    postMouse(.leftMouseDragged, at: CGPoint(x: point.x + 1, y: point.y))
    postMouse(.leftMouseDragged, at: point)
    onSwitch?()
    wait(Self.grabDelay) { $0.step() }
  }

  private func extend(to destination: MoveDestination) {
    let displays = displays()
    guard let hold, let display = displays.first(where: { $0.id == hold.displayID }),
      MissionControlShortcut.read(destination.shortcutID) != nil,
      let target = displays.target(
        of: destination,
        on: DisplaySpaces(id: display.id, spaces: display.spaces, currentID: hold.targetID))
    else { return NSSound.beep() }
    self.hold?.destination = destination
    self.hold?.targetID = target.id
    onSwitch?()
    if hold.stepID == nil { step() }
  }

  private func step() {
    guard let hold, let display = heldDisplay,
      let target = display.spaces.firstIndex(where: { $0.id == hold.targetID })
    else { return release() }
    guard target != display.currentIndex else {
      self.hold?.stepID = nil
      return wait(Self.dropDelay) { $0.release() }
    }
    let arrow: MoveDestination = target > display.currentIndex ? .next : .previous
    let isNumbered = if case .desktop = hold.destination { true } else { false }
    guard
      let shortcut = MissionControlShortcut.read(
        (isNumbered ? hold.destination : arrow).shortcutID)
    else { return release() }
    self.hold?.stepID = display.currentID
    postKey(shortcut, down: true)
    postKey(shortcut, down: false)
    wait(Self.stepTimeout) { $0.release() }
  }

  private var heldDisplay: DisplaySpaces? {
    displays().first { $0.id == hold?.displayID }
  }

  private func wait(_ delay: Double, then action: @escaping (WindowMover) -> Void) {
    holdTask?.cancel()
    holdTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(delay))
      guard let self, !Task.isCancelled else { return }
      action(self)
    }
  }

  func release() {
    guard let hold else { return }
    holdTask?.cancel()
    self.hold = nil
    postMouse(.leftMouseUp, at: hold.point)
    if let cursor = hold.cursor { CGWarpMouseCursorPosition(cursor) }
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
