enum EntryMotion: Double, CaseIterable, Identifiable {
  case hud = 0
  case popover = 1
  case custom = 2

  var id: Double { rawValue }

  var title: String {
    switch self {
    case .hud: "HUD"
    case .popover: "Popover"
    case .custom: "Custom"
    }
  }

  var preset: EntryCurve? {
    switch self {
    case .hud:
      EntryCurve(
        appearDuration: 0.65, appearBounce: 0.15, drop: 3.3, hideDuration: 0.32, hideBounce: 0.04)
    case .popover:
      EntryCurve(
        appearDuration: 0.32, appearBounce: 0.2, drop: 0, hideDuration: 0.35, hideBounce: 0.15)
    case .custom: nil
    }
  }
}

struct EntryCurve: Equatable {
  var appearDuration: Double
  var appearBounce: Double
  var drop: Double
  var hideDuration: Double
  var hideBounce: Double

  static func field(named name: String) -> KeyPath<EntryCurve, Double>? {
    switch name {
    case "appearDuration": \.appearDuration
    case "appearBounce": \.appearBounce
    case "drop": \.drop
    case "hideDuration": \.hideDuration
    case "hideBounce": \.hideBounce
    default: nil
    }
  }
}
