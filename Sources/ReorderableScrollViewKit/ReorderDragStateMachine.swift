import Foundation

struct ReorderDragStateMachine {
  enum Phase {
    case idle
    case lifting
    case dragging
    case dropping
  }

  private(set) var phase: Phase = .idle

  mutating func beginDrag() {
    phase = .lifting
  }

  mutating func finishLift() {
    phase = .dragging
  }

  mutating func beginDrop() {
    phase = .dropping
  }

  mutating func reset() {
    phase = .idle
  }
}
