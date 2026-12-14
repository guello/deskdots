import AppKit
import Carbon.HIToolbox

private func hotKeyHandler(_: EventHandlerCallRef?, _ event: EventRef?, _: UnsafeMutableRawPointer?) -> OSStatus {
  var hotKeyID = EventHotKeyID()
  GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
  let id = hotKeyID.id
  MainActor.assumeIsolated { WindowMover.current?.handleHotKey(id) }
  return noErr
}

@MainActor final class WindowMover {
  fileprivate static var current: WindowMover?

  static var isTrusted: Bool { AXIsProcessTrusted() }

  static func requestTrust() {
    AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
  }

  private let source = CGEventSource(stateID: .privateState)
  private let digitKeyCodes = [kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5, kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9]
  private var hotKeys: [EventHotKeyRef] = []
  private var heldPoint: CGPoint?
  private var savedCursor: CGPoint?
  private var releaseTask: Task<Void, Never>?

  func start() {
    Self.current = self
    var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(GetApplicationEventTarget(), hotKeyHandler, 1, &spec, nil, nil)
    register(kVK_LeftArrow, id: 1)
    register(kVK_RightArrow, id: 2)
    for (index, keyCode) in digitKeyCodes.enumerated() { register(keyCode, id: UInt32(11 + index)) }
  }

  func spaceDidChange() {
    guard heldPoint != nil else { return }
    releaseTask?.cancel()
    releaseTask = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(50))
      self?.release()
    }
  }

  fileprivate func handleHotKey(_ id: UInt32) {
    switch id {
    case 1: move(using: MissionControlShortcut.previousDesktop)
    case 2: move(using: MissionControlShortcut.nextDesktop)
    case 11...19: move(using: MissionControlShortcut.firstDesktop + Int(id) - 11)
    default: break
    }
  }

  private func register(_ keyCode: Int, id: UInt32) {
    var ref: EventHotKeyRef?
    let hotKeyID = EventHotKeyID(signature: OSType(0x4453_4B54), id: id)
    if RegisterEventHotKey(UInt32(keyCode), UInt32(controlKey | optionKey), hotKeyID, GetApplicationEventTarget(), 0, &ref) == noErr, let ref {
      hotKeys.append(ref)
    }
  }

  private func move(using shortcutID: Int) {
    guard heldPoint == nil else { return }
    guard Self.isTrusted else {
      Self.requestTrust()
      return
    }
    guard let shortcut = MissionControlShortcut.read(shortcutID), let point = grabPoint() else {
      NSSound.beep()
      return
    }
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
      try? await Task.sleep(for: .seconds(1))
      guard !Task.isCancelled else { return }
      self.release()
    }
  }

  private func release() {
    guard let point = heldPoint else { return }
    heldPoint = nil
    postMouse(.leftMouseUp, at: point)
    if let savedCursor { CGWarpMouseCursorPosition(savedCursor) }
  }

  private func grabPoint() -> CGPoint? {
    guard let app = NSWorkspace.shared.frontmostApplication,
      let window = element(AXUIElementCreateApplication(app.processIdentifier), kAXFocusedWindowAttribute)
    else { return nil }
    if let fullScreen = attribute(window, "AXFullScreen") as? Bool, fullScreen { return nil }
    guard let windowFrame = frame(window),
      let closeButton = element(window, kAXCloseButtonAttribute),
      let buttonFrame = frame(closeButton)
    else { return nil }
    return CGPoint(x: windowFrame.minX + max(6, (buttonFrame.minX - windowFrame.minX) / 2), y: buttonFrame.midY)
  }

  private func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
    var value: CFTypeRef?
    return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
  }

  private func element(_ parent: AXUIElement, _ name: String) -> AXUIElement? {
    guard let value = attribute(parent, name), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
    return (value as! AXUIElement)
  }

  private func frame(_ element: AXUIElement) -> CGRect? {
    guard let position = attribute(element, kAXPositionAttribute), CFGetTypeID(position) == AXValueGetTypeID(),
      let size = attribute(element, kAXSizeAttribute), CFGetTypeID(size) == AXValueGetTypeID()
    else { return nil }
    var origin = CGPoint.zero
    var extent = CGSize.zero
    guard AXValueGetValue(position as! AXValue, .cgPoint, &origin), AXValueGetValue(size as! AXValue, .cgSize, &extent) else { return nil }
    return CGRect(origin: origin, size: extent)
  }

  private func postMouse(_ type: CGEventType, at point: CGPoint) {
    let event = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
    event?.flags = []
    event?.post(tap: .cghidEventTap)
  }

  private func postKey(_ shortcut: MissionControlShortcut, down: Bool) {
    let event = CGEvent(keyboardEventSource: source, virtualKey: shortcut.keyCode, keyDown: down)
    event?.flags = shortcut.flags
    event?.post(tap: .cghidEventTap)
  }
}
