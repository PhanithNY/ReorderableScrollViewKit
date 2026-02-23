import XCTest
@testable import ReorderableScrollViewKit

final class ReorderAutoScrollActivationGateTests: XCTestCase {

  func testActivationRequiresHoldDurationPerDirection() {
    var gate = ReorderAutoScrollActivationGate(activationDelay: 0.07)

    XCTAssertFalse(gate.shouldActivate(direction: 1, at: 10.00))
    XCTAssertFalse(gate.shouldActivate(direction: 1, at: 10.04))
    XCTAssertTrue(gate.shouldActivate(direction: 1, at: 10.08))

    XCTAssertFalse(gate.shouldActivate(direction: -1, at: 10.09))
    XCTAssertTrue(gate.shouldActivate(direction: -1, at: 10.17))
  }

  func testDirectionZeroResetsHoldProgress() {
    var gate = ReorderAutoScrollActivationGate(activationDelay: 0.07)

    XCTAssertFalse(gate.shouldActivate(direction: 1, at: 10.00))
    XCTAssertFalse(gate.shouldActivate(direction: 0, at: 10.02))

    XCTAssertFalse(gate.shouldActivate(direction: 1, at: 10.03))
    XCTAssertFalse(gate.shouldActivate(direction: 1, at: 10.08))
    XCTAssertTrue(gate.shouldActivate(direction: 1, at: 10.11))
  }

  func testResetClearsActivationState() {
    var gate = ReorderAutoScrollActivationGate(activationDelay: 0.07)
    XCTAssertFalse(gate.shouldActivate(direction: 1, at: 10.00))

    gate.reset()
    XCTAssertFalse(gate.shouldActivate(direction: 1, at: 10.01))
  }
}
