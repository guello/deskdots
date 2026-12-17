import SwiftUI

struct AppearancePicker: View {
  private static let gap: CGFloat = 3.5
  private static let ringWidth: CGFloat = 3
  private static let ringRadius: CGFloat = 8
  private static let hold = Duration.milliseconds(470)
  private static let shape = RoundedRectangle(cornerRadius: 6)

  let store: DesktopStore
  @Environment(\.layoutDirection) private var layoutDirection

  var body: some View {
    HStack(alignment: .top, spacing: 8) {
      Text("Appearance").padding(.top, 2)
      Spacer(minLength: 0)
      HStack(alignment: .top, spacing: 8) {
        ForEach(AppearanceMode.allCases) { option($0) }
      }
      .disabled(store.isChangingAppearance)
      .onMoveCommand(perform: move)
    }
  }

  private func option(_ mode: AppearanceMode) -> some View {
    let isSelected = mode == store.appearance
    return Button {
      select(mode)
    } label: {
      VStack(spacing: 0.5) {
        AppearanceThumbnail(theme: mode.theme ?? store.systemTheme)
          .contentShape(.focusEffect, Self.shape)
          .contentShape(.interaction, Self.shape)
          .padding(Self.gap)
          .overlay {
            if isSelected {
              RoundedRectangle(cornerRadius: Self.ringRadius)
                .strokeBorder(Color.logo, lineWidth: Self.ringWidth)
            }
          }
          .shadow(color: .black.opacity(0.33), radius: isSelected ? 0 : 2)
        Text(mode.title)
          .font(.subheadline)
          .fontWeight(isSelected ? .semibold : .regular)
          .foregroundStyle(isSelected ? .primary : .secondary)
          .fixedSize()
          .focusable(false)
      }
    }
    .buttonStyle(.plain)
    .accessibilityLabel(mode.title)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
    .help(mode.help)
  }

  private func move(_ direction: MoveCommandDirection) {
    let modes = AppearanceMode.allCases
    let forward: MoveCommandDirection = layoutDirection == .leftToRight ? .right : .left
    guard direction == .left || direction == .right,
      let index = modes.firstIndex(of: store.appearance)
    else { return }
    let target = index + (direction == forward ? 1 : -1)
    if modes.indices.contains(target) { select(modes[target]) }
  }

  private func select(_ mode: AppearanceMode) {
    guard !store.isChangingAppearance, mode != store.appearance else { return }
    store.appearance = mode
    withAnimation(.default, completionCriteria: .logicallyComplete) {
      store.isChangingAppearance = true
    } completion: {
      Task {
        try? await Task.sleep(for: Self.hold)
        store.onAppearance?(store.appearance)
        store.isChangingAppearance = false
      }
    }
  }
}
