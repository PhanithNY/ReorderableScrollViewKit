import XCTest
@testable import ReorderableScrollViewKit

final class ReorderDragStateMachineTests: XCTestCase {

  func testStateMachineHappyPath() {
    var machine = ReorderDragStateMachine()

    XCTAssertEqual(machine.phase, .idle)

    machine.beginDrag()
    XCTAssertEqual(machine.phase, .lifting)

    machine.finishLift()
    XCTAssertEqual(machine.phase, .dragging)

    machine.beginDrop()
    XCTAssertEqual(machine.phase, .dropping)

    machine.reset()
    XCTAssertEqual(machine.phase, .idle)
  }

  func testResetAlwaysReturnsToIdle() {
    var machine = ReorderDragStateMachine()
    machine.beginDrag()
    machine.reset()
    XCTAssertEqual(machine.phase, .idle)

    machine.beginDrag()
    machine.finishLift()
    machine.beginDrop()
    machine.reset()
    XCTAssertEqual(machine.phase, .idle)
  }
}
