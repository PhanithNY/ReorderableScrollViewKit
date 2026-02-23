import XCTest
@testable import ReorderableScrollViewKit

#if canImport(UIKit)
import UIKit

final class ReorderAccessibilityAndKeyboardTests: XCTestCase {

  func testProgrammaticMoveUpdatesOrderAndCommits() {
    let view = ReorderableScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
    let first = UIView()
    let second = UIView()
    let third = UIView()
    var committedMoves: [(Int, Int)] = []
    view.onMove = { from, to in
      committedMoves.append((from, to))
    }

    view.setItems([first, second, third])
    let moved = view.performProgrammaticMove(from: 0, to: 2, emitLifecycleEvents: true)

    XCTAssertTrue(moved)
    XCTAssertEqual(view.orderedItemViews().count, 3)
    XCTAssertTrue(view.orderedItemViews()[2] === first)
    XCTAssertEqual(committedMoves.count, 1)
    XCTAssertEqual(committedMoves.first?.0, 0)
    XCTAssertEqual(committedMoves.first?.1, 2)
  }

  func testAccessibilityActionsAreGeneratedForMovableRows() {
    let view = ReorderableScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
    let first = UIView()
    let second = UIView()
    let third = UIView()
    view.setItems([first, second, third])

    XCTAssertEqual(first.accessibilityCustomActions?.count, 1)
    XCTAssertEqual(second.accessibilityCustomActions?.count, 2)
    XCTAssertEqual(third.accessibilityCustomActions?.count, 1)
  }

  func testKeyboardMoveUsesSelectedIndex() {
    let view = ReorderableScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
    let first = UIView()
    let second = UIView()
    let third = UIView()
    view.setItems([first, second, third])
    view.keyboardSelectedIndex = 0

    view.handleKeyboardMoveDown()

    XCTAssertEqual(view.keyboardSelectedIndex, 1)
    XCTAssertTrue(view.orderedItemViews()[1] === first)
  }
}
#endif
