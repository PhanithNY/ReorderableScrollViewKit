import XCTest
@testable import ReorderableScrollViewKit

#if canImport(UIKit)
import UIKit

final class ReorderInteractionRegressionTests: XCTestCase {

  func testStabilizedTargetIndexDoesNotFlapNearBoundaryNoise() {
    let frames = makeVerticalFrames(count: 6, itemHeight: 64, spacing: 12)
    var currentIndex = 2

    let moveDownThreshold =
      frames[3].midY +
      ReorderTargetResolver.reorderHysteresisDistance(
        aroundIndex: 2,
        adjacentIndex: 3,
        itemFrames: frames,
        itemSpacing: 12
      )

    currentIndex = ReorderTargetResolver.stabilizedTargetIndex(
      forDragMidY: moveDownThreshold + 2,
      currentIndex: currentIndex,
      itemFrames: frames,
      itemSpacing: 12
    )
    XCTAssertEqual(currentIndex, 3)

    let noisySamples: [CGFloat] = [
      moveDownThreshold - 0.2,
      moveDownThreshold - 1.2,
      moveDownThreshold - 0.8,
      moveDownThreshold - 0.3
    ]

    for sample in noisySamples {
      currentIndex = ReorderTargetResolver.stabilizedTargetIndex(
        forDragMidY: sample,
        currentIndex: currentIndex,
        itemFrames: frames,
        itemSpacing: 12
      )
      XCTAssertEqual(currentIndex, 3)
    }
  }

  func testFastOscillationAroundMidpointDoesNotToggleIndex() {
    let frames = makeVerticalFrames(count: 6, itemHeight: 60, spacing: 12)
    var currentIndex = 2
    let nextMidY = frames[3].midY

    let oscillationSamples: [CGFloat] = [
      nextMidY - 3,
      nextMidY + 2,
      nextMidY - 2,
      nextMidY + 3,
      nextMidY - 1.5,
      nextMidY + 1.5
    ]

    for sample in oscillationSamples {
      currentIndex = ReorderTargetResolver.stabilizedTargetIndex(
        forDragMidY: sample,
        currentIndex: currentIndex,
        itemFrames: frames,
        itemSpacing: 12
      )
      XCTAssertEqual(currentIndex, 2)
    }
  }

  func testTargetIndexBoundarySemanticsAcrossRange() {
    let frames = makeVerticalFrames(count: 5, itemHeight: 60, spacing: 12)

    XCTAssertEqual(
      ReorderTargetResolver.targetIndex(forDragMidY: -100, itemFrames: frames),
      0
    )

    for index in frames.indices {
      XCTAssertEqual(
        ReorderTargetResolver.targetIndex(forDragMidY: frames[index].midY - 0.01, itemFrames: frames),
        index
      )

      let expected = min(frames.count - 1, index + 1)
      XCTAssertEqual(
        ReorderTargetResolver.targetIndex(forDragMidY: frames[index].midY + 0.01, itemFrames: frames),
        expected
      )
    }

    XCTAssertEqual(
      ReorderTargetResolver.targetIndex(forDragMidY: 10_000, itemFrames: frames),
      frames.count - 1
    )
  }

  func testItemIndexResolverHandlesCellsAndGaps() {
    let frames = makeVerticalFrames(count: 4, itemHeight: 60, spacing: 12)
    let gapY = frames[1].maxY + 1

    XCTAssertEqual(
      ReorderTargetResolver.itemIndex(containingY: frames[2].midY, itemFrames: frames),
      2
    )
    XCTAssertNil(
      ReorderTargetResolver.itemIndex(containingY: gapY, itemFrames: frames)
    )
    XCTAssertNil(
      ReorderTargetResolver.itemIndex(containingY: frames[0].minY - 1, itemFrames: frames)
    )
    XCTAssertNil(
      ReorderTargetResolver.itemIndex(containingY: frames[3].maxY + 1, itemFrames: frames)
    )
  }

  @MainActor
  func testDropTargetRoutingResolvesToNearestAllowedSlot() {
    let reorderView = ReorderableScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
    reorderView.setItems((0..<5).map { _ in UIView() })
    let permissionDelegate = PermissionDelegateSpy(canDrop: { $0 != 2 })
    reorderView.delegate = permissionDelegate

    XCTAssertEqual(
      reorderView.resolvedReorderTargetIndex(proposedIndex: 2, currentIndex: 4),
      3
    )

    XCTAssertEqual(
      reorderView.resolvedReorderTargetIndex(proposedIndex: 2, currentIndex: 0),
      1
    )
  }

  @MainActor
  func testCanMoveAtIndexRespectsDelegateRule() {
    let reorderView = ReorderableScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
    reorderView.setItems((0..<3).map { _ in UIView() })
    let permissionDelegate = PermissionDelegateSpy(canMove: { $0 == 1 })
    reorderView.delegate = permissionDelegate

    XCTAssertFalse(reorderView.canMoveAtIndex(-1))
    XCTAssertFalse(reorderView.canMoveAtIndex(0))
    XCTAssertTrue(reorderView.canMoveAtIndex(1))
    XCTAssertFalse(reorderView.canMoveAtIndex(2))
  }

  @MainActor
  func testCanDropAtIndexRespectsDelegateRule() {
    let reorderView = ReorderableScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
    reorderView.setItems((0..<4).map { _ in UIView() })
    let permissionDelegate = PermissionDelegateSpy(canDrop: { $0 == 0 || $0 == 2 })
    reorderView.delegate = permissionDelegate

    XCTAssertFalse(reorderView.canDropAtIndex(-1))
    XCTAssertTrue(reorderView.canDropAtIndex(0))
    XCTAssertFalse(reorderView.canDropAtIndex(1))
    XCTAssertTrue(reorderView.canDropAtIndex(2))
    XCTAssertFalse(reorderView.canDropAtIndex(3))
  }

  @MainActor
  func testDropDelegateRoutingResolvesNearestAllowedSlot() {
    let reorderView = ReorderableScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
    reorderView.setItems((0..<5).map { _ in UIView() })
    let permissionDelegate = PermissionDelegateSpy(canDrop: { $0 != 2 })
    reorderView.delegate = permissionDelegate

    XCTAssertEqual(
      reorderView.resolvedReorderTargetIndex(proposedIndex: 2, currentIndex: 4),
      3
    )

    XCTAssertEqual(
      reorderView.resolvedReorderTargetIndex(proposedIndex: 2, currentIndex: 0),
      1
    )
  }

  @MainActor
  func testNestedScrollViewDetectionBlocksOnlyNestedContainers() {
    let reorderView = ReorderableScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
    let rowView = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 120))
    let nestedScrollView = UIScrollView(frame: rowView.bounds)
    let nestedContent = UIView(frame: nestedScrollView.bounds)
    nestedScrollView.addSubview(nestedContent)
    rowView.addSubview(nestedScrollView)

    reorderView.setItems([rowView])

    XCTAssertTrue(reorderView.isViewInsideNestedScrollView(nestedContent))
    XCTAssertFalse(reorderView.isViewInsideNestedScrollView(rowView))
    XCTAssertFalse(reorderView.isViewInsideNestedScrollView(reorderView.scrollView))
  }

  @MainActor
  func testDragDidUpdateCurrentIndexCanBeTransitionOnly() {
    let reorderView = ReorderableScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
    reorderView.setItems((0..<3).map { _ in UIView() })
    reorderView.emitsContinuousDragIndexUpdates = false
    let delegateSpy = DragUpdateDelegateSpy()
    reorderView.delegate = delegateSpy

    prepareDragContext(for: reorderView, startIndex: 0)

    let x = reorderView.itemFrames[0].midX
    reorderView.continueDrag(
      at: CGPoint(x: x, y: reorderView.itemFrames[0].midY),
      shouldUpdateAutoScrollVelocity: false
    )
    XCTAssertEqual(delegateSpy.updatedIndices, [])

    reorderView.continueDrag(
      at: CGPoint(x: x, y: reorderView.itemFrames[1].midY + 20),
      shouldUpdateAutoScrollVelocity: false
    )
    XCTAssertEqual(delegateSpy.updatedIndices, [1])
  }

  @MainActor
  func testDragDidUpdateCurrentIndexCanRemainContinuous() {
    let reorderView = ReorderableScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
    reorderView.setItems((0..<3).map { _ in UIView() })
    reorderView.emitsContinuousDragIndexUpdates = true
    let delegateSpy = DragUpdateDelegateSpy()
    reorderView.delegate = delegateSpy

    prepareDragContext(for: reorderView, startIndex: 0)

    let location = CGPoint(x: reorderView.itemFrames[0].midX, y: reorderView.itemFrames[0].midY)
    reorderView.continueDrag(at: location, shouldUpdateAutoScrollVelocity: false)
    reorderView.continueDrag(at: location, shouldUpdateAutoScrollVelocity: false)

    XCTAssertEqual(delegateSpy.updatedIndices, [0, 0])
  }

  func testAutoScrollVelocityTransitionsAtEdges() {
    var config = ReorderableScrollView.Config.default
    config.edgeAutoScrollZone = 100
    config.minimumAutoScrollSpeed = 120
    config.maxAutoScrollSpeed = 900
    let controller = ReorderAutoScrollController(config: config)

    let neutralVelocity = controller.velocity(
      visibleTouchY: 300,
      visibleSnapshotMinY: 280,
      visibleSnapshotMaxY: 340,
      visibleHeight: 640
    )
    XCTAssertEqual(neutralVelocity, 0, accuracy: 0.001)

    let topVelocity = controller.velocity(
      visibleTouchY: 12,
      visibleSnapshotMinY: 8,
      visibleSnapshotMaxY: 70,
      visibleHeight: 640
    )
    XCTAssertLessThan(topVelocity, 0)

    let bottomVelocity = controller.velocity(
      visibleTouchY: 628,
      visibleSnapshotMinY: 570,
      visibleSnapshotMaxY: 636,
      visibleHeight: 640
    )
    XCTAssertGreaterThan(bottomVelocity, 0)
  }

  private func makeVerticalFrames(count: Int, itemHeight: CGFloat, spacing: CGFloat) -> [CGRect] {
    var frames: [CGRect] = []
    frames.reserveCapacity(count)

    var y: CGFloat = 0
    for _ in 0..<count {
      frames.append(CGRect(x: 0, y: y, width: 320, height: itemHeight))
      y += itemHeight + spacing
    }
    return frames
  }

  @MainActor
  private func prepareDragContext(for reorderView: ReorderableScrollView, startIndex: Int) {
    reorderView.layoutIfNeeded()
    reorderView.recalcHeightsIfNeeded(reason: .explicitRefresh)

    let originalView = reorderView.itemViews[startIndex]
    let snapshotFrame = reorderView.scrollView.convert(originalView.frame, from: reorderView.contentView)
    let snapshotView = UIView(frame: snapshotFrame)
    reorderView.scrollView.addSubview(snapshotView)

    let dragContext = ReorderableScrollView.DragContext(
      originalIndex: startIndex,
      currentIndex: startIndex,
      originalView: originalView,
      snapshotView: snapshotView,
      snapshotCenterX: snapshotView.center.x,
      touchOffsetToSnapshotCenterY: 0
    )
    reorderView.dragContext = dragContext
  }
}

@MainActor
private final class DragUpdateDelegateSpy: ReorderableScrollViewDelegate {
  var updatedIndices: [Int] = []

  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, dragDidUpdateCurrentIndex index: Int) {
    updatedIndices.append(index)
  }
}

@MainActor
private final class PermissionDelegateSpy: ReorderableScrollViewDelegate {
  private let canMove: (Int) -> Bool
  private let canDrop: (Int) -> Bool

  init(
    canMove: @escaping (Int) -> Bool = { _ in true },
    canDrop: @escaping (Int) -> Bool = { _ in true }
  ) {
    self.canMove = canMove
    self.canDrop = canDrop
  }

  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, canMoveAtIndex index: Int) -> Bool {
    canMove(index)
  }

  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, canDropAtIndex index: Int) -> Bool {
    canDrop(index)
  }
}
#endif
