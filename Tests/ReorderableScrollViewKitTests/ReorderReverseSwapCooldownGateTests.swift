import XCTest
@testable import ReorderableScrollViewKit

final class ReorderReverseSwapCooldownGateTests: XCTestCase {

  func testReverseSwapIsBlockedInsideCooldownWindow() {
    var gate = ReorderReverseSwapCooldownGate(cooldownDuration: 0.08)

    XCTAssertTrue(gate.shouldAllowSwap(from: 2, to: 3, at: 10.00))
    gate.registerSwap(from: 2, to: 3, at: 10.00)

    XCTAssertFalse(gate.shouldAllowSwap(from: 3, to: 2, at: 10.05))
    XCTAssertTrue(gate.shouldAllowSwap(from: 3, to: 4, at: 10.05))
    XCTAssertTrue(gate.shouldAllowSwap(from: 3, to: 2, at: 10.10))
  }

  func testResetClearsCooldownHistory() {
    var gate = ReorderReverseSwapCooldownGate(cooldownDuration: 0.08)
    gate.registerSwap(from: 2, to: 3, at: 10.00)

    XCTAssertFalse(gate.shouldAllowSwap(from: 3, to: 2, at: 10.04))

    gate.reset()
    XCTAssertTrue(gate.shouldAllowSwap(from: 3, to: 2, at: 10.04))
  }
}
