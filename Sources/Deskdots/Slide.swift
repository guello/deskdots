struct Slide: Equatable {
  static let slots = 8

  let position: Double
  let isForward: Bool

  init(position: Double, isForward: Bool) {
    self.position = position
    self.isForward = isForward
  }

  init?(from old: Set<Int>, to new: Set<Int>, on index: Int) {
    let last = Self.offset(of: old)
    let next = Self.offset(of: new)
    if let last, let next, last != next {
      self.init(position: Double(index) + next, isForward: next > last)
    } else if old.isEmpty, let next, next != 0 {
      self.init(position: Double(index) + next, isForward: next < 0)
    } else if new.isEmpty, let last, last != 0 {
      self.init(position: Double(index) + (last > 0 ? 1 : -1), isForward: last > 0)
    } else {
      return nil
    }
  }

  var isBetweenDesktops: Bool { position != position.rounded() }
  var target: Int { Int(position.rounded(isForward ? .up : .down)) }

  func target(from current: Int, isHeld: Bool) -> Int {
    guard isHeld else { return target }
    guard abs(Double(target) - position) < 0.5 else { return current }
    return isForward ? max(current, target) : min(current, target)
  }

  private static func offset(of visible: Set<Int>) -> Double? {
    guard !visible.isEmpty else { return nil }
    let share = Double(visible.count) / Double(slots)
    if visible.count == slots { return 0 }
    if visible == Set(0..<visible.count) { return share - 1 }
    if visible == Set((slots - visible.count)..<slots) { return 1 - share }
    return nil
  }
}
