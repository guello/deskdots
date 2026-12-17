struct ThemeLook: Equatable {
  var inactive: DotLook
  var hovered: DotLook
  var active: DotLook

  static let light = ThemeLook(
    inactive: DotLook(fill: .gray(0, 0.3)),
    hovered: DotLook(fill: .gray(0, 0.55)),
    active: DotLook(fill: .gray(0, 1)))

  static let dark = ThemeLook(
    inactive: DotLook(fill: .gray(1, 0.44)),
    hovered: DotLook(fill: .gray(1, 0.7)),
    active: DotLook(fill: .gray(1, 1)))
}
