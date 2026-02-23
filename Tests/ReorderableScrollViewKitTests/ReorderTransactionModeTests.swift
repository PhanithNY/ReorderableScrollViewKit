import XCTest
@testable import ReorderableScrollViewKit

#if canImport(UIKit)
import UIKit

final class ReorderTransactionModeTests: XCTestCase {

  func testCommitOnDropSemantics() {
    let view = ReorderableScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
    view.transactionMode = .commitOnDrop

    XCTAssertTrue(view.shouldRevertVisualOrderOnCancel())
    XCTAssertFalse(view.shouldEmitSwapCommitDuringDrag())
    XCTAssertTrue(view.shouldEmitFinalCommitOnDrop(cancelled: false, fromIndex: 1, toIndex: 2))
    XCTAssertFalse(view.shouldEmitFinalCommitOnDrop(cancelled: true, fromIndex: 1, toIndex: 2))
  }

  func testLiveSemantics() {
    let view = ReorderableScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
    view.transactionMode = .live

    XCTAssertFalse(view.shouldRevertVisualOrderOnCancel())
    XCTAssertTrue(view.shouldEmitSwapCommitDuringDrag())
    XCTAssertFalse(view.shouldEmitFinalCommitOnDrop(cancelled: false, fromIndex: 1, toIndex: 2))
  }

  func testCommitOnDropCancelRevertsVisualOrderAndSkipsCommit() {
    let view = makeReorderViewWithFourItems()
    view.transactionMode = .commitOnDrop

    let movedView = view.itemViews[0]
    var commits: [(Int, Int)] = []
    view.onMove = { from, to in
      commits.append((from, to))
    }

    setActiveDragContext(on: view, originalIndex: 0, currentIndex: 2)
    _ = view.moveElement(&view.itemViews, from: 0, to: 2)
    _ = view.moveElement(&view.cachedHeights, from: 0, to: 2)
    view.synchronizeSubviewOrder()
    view.layoutItemViewsIfNeeded(animated: false)

    view.endDrag(cancelled: true, animated: false)

    XCTAssertTrue(view.orderedItemViews()[0] === movedView)
    XCTAssertTrue(commits.isEmpty)
    XCTAssertNil(view.dragContext)
    XCTAssertEqual(view.keyboardSelectedIndex, 0)
  }

  func testLiveCancelKeepsVisualOrderAndSkipsFinalCommit() {
    let view = makeReorderViewWithFourItems()
    view.transactionMode = .live

    let movedView = view.itemViews[0]
    var commits: [(Int, Int)] = []
    view.onMove = { from, to in
      commits.append((from, to))
    }

    setActiveDragContext(on: view, originalIndex: 0, currentIndex: 2)
    _ = view.moveElement(&view.itemViews, from: 0, to: 2)
    _ = view.moveElement(&view.cachedHeights, from: 0, to: 2)
    view.synchronizeSubviewOrder()
    view.layoutItemViewsIfNeeded(animated: false)

    view.endDrag(cancelled: true, animated: false)

    XCTAssertTrue(view.orderedItemViews()[2] === movedView)
    XCTAssertTrue(commits.isEmpty)
    XCTAssertNil(view.dragContext)
    XCTAssertEqual(view.keyboardSelectedIndex, 2)
  }

  private func makeReorderViewWithFourItems() -> ReorderableScrollView {
    let view = ReorderableScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 640))

    let items = (0..<4).map { _ -> UIView in
      let item = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 64))
      item.backgroundColor = .secondarySystemBackground
      return item
    }

    view.setItems(items)
    view.recalcHeightsIfNeeded(reason: .explicitRefresh)
    view.layoutIfNeeded()
    return view
  }

  private func setActiveDragContext(on view: ReorderableScrollView, originalIndex: Int, currentIndex: Int) {
    let originalView = view.itemViews[originalIndex]
    let sourceFrame = view.itemFrames[originalIndex]
    let snapshotFrame = view.scrollView.convert(sourceFrame, from: view.contentView)
    let snapshotView = UIView(frame: snapshotFrame)

    view.scrollView.addSubview(snapshotView)
    view.applyPlaceholderAppearance(to: originalView)
    view.dragContext = ReorderableScrollView.DragContext(
      originalIndex: originalIndex,
      currentIndex: currentIndex,
      originalView: originalView,
      snapshotView: snapshotView,
      snapshotCenterX: snapshotView.center.x,
      touchOffsetToSnapshotCenterY: 0
    )
  }
}
#endif
