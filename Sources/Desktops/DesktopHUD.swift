import AppKit
import SkyLight
import SwiftUI

@MainActor @Observable final class PageDotsContent {
  var isVisible = false
  var isHovered = false
  var hoveredIndex: Int?
  var spaces: [Space] = []
  var currentID = 0
  var dragOffset: CGFloat = 0

  var currentIndex: Int { spaces.firstIndex { $0.id == currentID } ?? 0 }
}

enum PageDotsMetrics {
  static let dot: CGFloat = 6
  static let spacing: CGFloat = 8
  static let pitch = dot + spacing
  static let horizontalPadding: CGFloat = 29
  static let height: CGFloat = 30
  static let hoverScale: CGFloat = 1.14
  static let panelSize = CGSize(width: 480, height: 72)
  static let topMargin: CGFloat = 14

  static func capsuleWidth(count: Int) -> CGFloat {
    horizontalPadding * 2 + CGFloat(count) * dot + CGFloat(max(count - 1, 0)) * spacing
  }
}

struct PageDotsView: View {
  let content: PageDotsContent
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    GlassEffectContainer {
      if content.isVisible {
        ZStack(alignment: .leading) {
          HStack(spacing: PageDotsMetrics.spacing) {
            ForEach(Array(content.spaces.enumerated()), id: \.element.id) { index, _ in
              Circle()
                .fill(index == content.hoveredIndex ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tertiary))
                .frame(width: PageDotsMetrics.dot, height: PageDotsMetrics.dot)
            }
          }
          Circle()
            .fill(.primary)
            .frame(width: PageDotsMetrics.dot, height: PageDotsMetrics.dot)
            .offset(x: (CGFloat(content.currentIndex) + content.dragOffset) * PageDotsMetrics.pitch)
        }
        .padding(.horizontal, PageDotsMetrics.horizontalPadding)
        .frame(height: PageDotsMetrics.height)
        .glassEffect(.regular.interactive(), in: .capsule)
        .glassEffectTransition(reduceMotion ? .identity : .materialize)
        .scaleEffect(content.isHovered && !reduceMotion ? PageDotsMetrics.hoverScale : 1)
      }
    }
    .padding(.top, PageDotsMetrics.topMargin)
    .frame(width: PageDotsMetrics.panelSize.width, height: PageDotsMetrics.panelSize.height, alignment: .top)
  }
}

@MainActor final class DesktopHUD {
  private static let linger: Duration = .seconds(2)

  var onSelect: ((Space, DisplaySpaces) -> Void)?

  private let content = PageDotsContent()
  private let panel: NSPanel
  private var display: DisplaySpaces?
  private var hideTask: Task<Void, Never>?
  private var pointerTimer: Timer?
  private var clickMonitor: Any?

  init() {
    let hostingView = NSHostingView(rootView: PageDotsView(content: content))
    hostingView.sizingOptions = []
    panel = NSPanel(contentRect: NSRect(origin: .zero, size: PageDotsMetrics.panelSize), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    panel.contentView = hostingView
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = false
    panel.ignoresMouseEvents = true
    panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.overlayWindow)))
    panel.collectionBehavior = [.ignoresCycle, .fullScreenAuxiliary]
    panel.animationBehavior = .none
    panel.orderFrontRegardless()
    pinAboveSpaces()
    clickMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseUp) { [weak self] event in
      MainActor.assumeIsolated { self?.handleClick() }
      return event
    }
  }

  func show(_ spaceID: Int, on display: DisplaySpaces) {
    if !content.isVisible || self.display?.id != display.id {
      place(on: display)
      content.spaces = display.spaces
      content.currentID = spaceID
      content.dragOffset = 0
      withAnimation(.spring(duration: 0.38, bounce: 0.18)) { content.isVisible = true }
      startTrackingPointer()
    } else if content.currentID != spaceID || content.spaces != display.spaces || content.dragOffset != 0 {
      withAnimation(.spring(duration: 0.5, bounce: 0.12)) {
        content.spaces = display.spaces
        content.currentID = spaceID
        content.dragOffset = 0
      }
    }
    self.display = display
    scheduleHide()
  }

  func track(_ offset: CGFloat) {
    guard content.isVisible else { return }
    hideTask?.cancel()
    var transaction = Transaction()
    transaction.disablesAnimations = true
    withTransaction(transaction) { content.dragOffset = offset }
  }

  private func scheduleHide() {
    hideTask?.cancel()
    guard !content.isHovered else { return }
    hideTask = Task { [weak self] in
      try? await Task.sleep(for: Self.linger)
      guard let self, !Task.isCancelled else { return }
      self.hide()
    }
  }

  private func hide() {
    stopTrackingPointer()
    withAnimation(.smooth(duration: 0.4)) {
      content.isHovered = false
      content.hoveredIndex = nil
      content.isVisible = false
    }
  }

  private func place(on display: DisplaySpaces) {
    guard let screen = display.screen else { return }
    let size = PageDotsMetrics.panelSize
    let top = screen.frame.maxY - screen.notchBottomInset - 6 + PageDotsMetrics.topMargin
    panel.setFrame(NSRect(x: screen.frame.midX - size.width / 2, y: top - size.height, width: size.width, height: size.height), display: false)
  }

  private func capsuleFrame() -> CGRect {
    let scale = content.isHovered ? PageDotsMetrics.hoverScale : 1
    let width = PageDotsMetrics.capsuleWidth(count: content.spaces.count) * scale
    let height = PageDotsMetrics.height * scale
    let center = CGPoint(x: panel.frame.midX, y: panel.frame.maxY - PageDotsMetrics.topMargin - PageDotsMetrics.height / 2)
    return CGRect(x: center.x - width / 2, y: center.y - height / 2, width: width, height: height)
  }

  private func startTrackingPointer() {
    guard pointerTimer == nil else { return }
    pointerTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.trackPointer() }
    }
  }

  private func stopTrackingPointer() {
    pointerTimer?.invalidate()
    pointerTimer = nil
    panel.ignoresMouseEvents = true
  }

  private func trackPointer() {
    let frame = capsuleFrame()
    let location = NSEvent.mouseLocation
    let inside = frame.contains(location)
    panel.ignoresMouseEvents = !inside
    if inside != content.isHovered {
      withAnimation(.spring(duration: 0.34, bounce: 0.32)) { content.isHovered = inside }
      if inside { hideTask?.cancel() } else { scheduleHide() }
    }
    let index = inside ? dotIndex(at: location, in: frame) : nil
    if index != content.hoveredIndex {
      withAnimation(.smooth(duration: 0.18)) { content.hoveredIndex = index }
    }
  }

  private func dotIndex(at location: CGPoint, in frame: CGRect) -> Int? {
    let count = content.spaces.count
    guard count > 0 else { return nil }
    let scale = frame.width / PageDotsMetrics.capsuleWidth(count: count)
    let firstCenter = frame.minX + (PageDotsMetrics.horizontalPadding + PageDotsMetrics.dot / 2) * scale
    let index = Int(((location.x - firstCenter) / (PageDotsMetrics.pitch * scale)).rounded())
    return min(max(index, 0), count - 1)
  }

  private func handleClick() {
    guard content.isHovered, let index = content.hoveredIndex, let display, content.spaces.indices.contains(index) else { return }
    onSelect?(content.spaces[index], display)
  }

  private func pinAboveSpaces() {
    let connection = CGSMainConnectionID()
    let space = SLSSpaceCreate(connection, 1, 0)
    SLSSpaceSetAbsoluteLevel(connection, space, 0)
    let spaces = [NSNumber(value: space)] as CFArray
    SLSShowSpaces(connection, spaces)
    SLSAddWindowsToSpaces(connection, [NSNumber(value: Int32(panel.windowNumber))] as CFArray, spaces)
  }
}
