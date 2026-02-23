import Foundation

struct ReorderAutoScrollActivationGate {
  var activationDelay: CFTimeInterval
  private var activeDirection: Int = 0
  private var directionStartTimestamp: CFTimeInterval = 0

  init(activationDelay: CFTimeInterval = 0.06) {
    self.activationDelay = max(0, activationDelay)
  }

  mutating func shouldActivate(direction: Int, at timestamp: CFTimeInterval) -> Bool {
    guard direction != 0 else {
      reset()
      return false
    }

    if direction != activeDirection {
      activeDirection = direction
      directionStartTimestamp = timestamp
      return activationDelay <= 0
    }

    let elapsed = timestamp - directionStartTimestamp
    return elapsed >= activationDelay
  }

  mutating func reset() {
    activeDirection = 0
    directionStartTimestamp = 0
  }
}
