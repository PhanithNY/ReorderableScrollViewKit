import XCTest
@testable import ReorderableScrollViewKit

#if canImport(UIKit)
import UIKit

final class ReorderableScrollViewKitTests: XCTestCase {

  func testDefaultConfigHasExpectedRanges() {
    let config = ReorderableScrollView.Config.default

    XCTAssertGreaterThan(config.itemSpacing, 0)
    XCTAssertGreaterThan(config.edgeAutoScrollZone, 0)
    XCTAssertGreaterThanOrEqual(config.edgeAutoScrollActivationDelay, 0)
    XCTAssertGreaterThan(config.maxAutoScrollSpeed, config.minimumAutoScrollSpeed)
    XCTAssertGreaterThan(config.autoScrollSizeTuning, 0)
    XCTAssertGreaterThan(config.minimumPressDuration, 0)
    XCTAssertGreaterThan(config.reverseSwapCooldown, 0)
    XCTAssertGreaterThanOrEqual(config.stepHapticThrottle, 0)
    XCTAssertGreaterThan(config.placeholderOpacity, 0)
    XCTAssertLessThan(config.placeholderOpacity, 1)
    XCTAssertGreaterThan(config.placeholderScale, 0)
    XCTAssertLessThanOrEqual(config.placeholderScale, 1)
    XCTAssertGreaterThan(config.animationDuration, 0)
    XCTAssertTrue(config.respectsReduceMotion)
  }

  func testSetItemsStoresVisualOrder() {
    let view = ReorderableScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
    let first = UIView()
    let second = UIView()

    view.setItems([first, second])

    XCTAssertEqual(view.orderedItemViews().count, 2)
    XCTAssertTrue(view.orderedItemViews().first === first)
    XCTAssertTrue(view.orderedItemViews().last === second)
  }
}
#endif
