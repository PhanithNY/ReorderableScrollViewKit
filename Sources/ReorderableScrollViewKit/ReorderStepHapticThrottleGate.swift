import Foundation

struct ReorderStepHapticThrottleGate {
  var throttleDuration: CFTimeInterval
  private var lastTriggerTimestamp: CFTimeInterval = 0

  init(throttleDuration: CFTimeInterval = 0.045) {
    self.throttleDuration = max(0, throttleDuration)
  }

  mutating func shouldTrigger(at timestamp: CFTimeInterval) -> Bool {
    guard lastTriggerTimestamp > 0 else { return true }
    let elapsed = timestamp - lastTriggerTimestamp
    return elapsed >= throttleDuration
  }

  mutating func registerTrigger(at timestamp: CFTimeInterval) {
    lastTriggerTimestamp = timestamp
  }

  mutating func reset() {
    lastTriggerTimestamp = 0
  }
}
