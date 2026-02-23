import Foundation

struct ReorderReverseSwapCooldownGate {
  var cooldownDuration: CFTimeInterval

  private var lastSwapTimestamp: CFTimeInterval = 0
  private var lastSwapDirection: Int = 0

  init(cooldownDuration: CFTimeInterval = 0.08) {
    self.cooldownDuration = max(0, cooldownDuration)
  }

  mutating func shouldAllowSwap(from sourceIndex: Int, to destinationIndex: Int, at timestamp: CFTimeInterval) -> Bool {
    let direction = swapDirection(from: sourceIndex, to: destinationIndex)
    guard direction != 0 else { return true }

    if lastSwapDirection != 0, direction == -lastSwapDirection {
      let elapsed = timestamp - lastSwapTimestamp
      if elapsed >= 0, elapsed < cooldownDuration {
        return false
      }
    }

    return true
  }

  mutating func registerSwap(from sourceIndex: Int, to destinationIndex: Int, at timestamp: CFTimeInterval) {
    let direction = swapDirection(from: sourceIndex, to: destinationIndex)
    guard direction != 0 else { return }

    lastSwapDirection = direction
    lastSwapTimestamp = timestamp
  }

  mutating func reset() {
    lastSwapDirection = 0
    lastSwapTimestamp = 0
  }

  private func swapDirection(from sourceIndex: Int, to destinationIndex: Int) -> Int {
    if destinationIndex > sourceIndex { return 1 }
    if destinationIndex < sourceIndex { return -1 }
    return 0
  }
}
