import XCTest
@testable import ReorderableScrollViewKit

final class ReorderStepHapticThrottleGateTests: XCTestCase {

  func testStepHapticIsThrottledWithinWindow() {
    var gate = ReorderStepHapticThrottleGate(throttleDuration: 0.05)

    XCTAssertTrue(gate.shouldTrigger(at: 10.00))
    gate.registerTrigger(at: 10.00)

    XCTAssertFalse(gate.shouldTrigger(at: 10.02))
    XCTAssertFalse(gate.shouldTrigger(at: 10.049))
    XCTAssertTrue(gate.shouldTrigger(at: 10.051))
  }

  func testResetClearsThrottleHistory() {
    var gate = ReorderStepHapticThrottleGate(throttleDuration: 0.05)
    gate.registerTrigger(at: 10.00)
    XCTAssertFalse(gate.shouldTrigger(at: 10.01))

    gate.reset()
    XCTAssertTrue(gate.shouldTrigger(at: 10.01))
  }
}
