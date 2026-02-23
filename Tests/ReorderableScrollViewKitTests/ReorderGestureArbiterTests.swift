import XCTest
@testable import ReorderableScrollViewKit

#if canImport(UIKit)
import UIKit

final class ReorderGestureArbiterTests: XCTestCase {

  func testNestedHorizontalScrollViewBlocksParentReorder() {
    let parentScroll = UIScrollView(frame: CGRect(x: 0, y: 0, width: 300, height: 600))
    let childScroll = UIScrollView(frame: CGRect(x: 0, y: 0, width: 200, height: 120))
    childScroll.contentSize = CGSize(width: 500, height: 120)
    childScroll.alwaysBounceHorizontal = true
    childScroll.alwaysBounceVertical = false
    let touchedView = UIView(frame: CGRect(x: 0, y: 0, width: 20, height: 20))

    childScroll.addSubview(touchedView)
    parentScroll.addSubview(childScroll)

    XCTAssertTrue(
      ReorderGestureArbiter.shouldBlockReorderForNestedHorizontalScroll(
        touchedView: touchedView,
        parentScrollView: parentScroll
      )
    )
  }

  func testVerticalNestedScrollDoesNotBlockParentReorder() {
    let parentScroll = UIScrollView(frame: CGRect(x: 0, y: 0, width: 300, height: 600))
    let childScroll = UIScrollView(frame: CGRect(x: 0, y: 0, width: 200, height: 120))
    childScroll.contentSize = CGSize(width: 200, height: 500)
    childScroll.alwaysBounceHorizontal = false
    childScroll.alwaysBounceVertical = true
    let touchedView = UIView(frame: CGRect(x: 0, y: 0, width: 20, height: 20))

    childScroll.addSubview(touchedView)
    parentScroll.addSubview(childScroll)

    XCTAssertFalse(
      ReorderGestureArbiter.shouldBlockReorderForNestedHorizontalScroll(
        touchedView: touchedView,
        parentScrollView: parentScroll
      )
    )
  }
}
#endif
