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

  func testLockedTargetRoutingResolvesToNearestUnlockedSlot() {
    let reorderView = ReorderableScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
    reorderView.setItems((0..<5).map { _ in UIView() })
    reorderView.lockedItemIndexes = [2]

    XCTAssertEqual(
      reorderView.resolvedReorderTargetIndex(proposedIndex: 2, currentIndex: 4),
      3
    )

    XCTAssertEqual(
      reorderView.resolvedReorderTargetIndex(proposedIndex: 2, currentIndex: 0),
      1
    )
  }

  func testTargetIndexForMoveCanRedirectDropTarget() {
    let reorderView = ReorderableScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
    reorderView.setItems((0..<6).map { _ in UIView() })

    reorderView.targetIndexForMove = { sourceIndex, proposedIndex in
      XCTAssertEqual(sourceIndex, 1)
      XCTAssertEqual(proposedIndex, 3)
      return 5
    }

    XCTAssertEqual(
      reorderView.resolvedReorderTargetIndex(sourceIndex: 1, proposedIndex: 3, currentIndex: 2),
      5
    )
  }

  func testCanMoveItemHandlerBlocksMovementForSpecificIndex() {
    let reorderView = ReorderableScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
    reorderView.setItems((0..<6).map { _ in UIView() })
    reorderView.canMoveItemAtIndex = { index, _ in
      index != 2
    }

    XCTAssertTrue(reorderView.canMoveItem(at: 1))
    XCTAssertFalse(reorderView.canMoveItem(at: 2))

    XCTAssertEqual(
      reorderView.resolvedReorderTargetIndex(sourceIndex: 0, proposedIndex: 2, currentIndex: 4),
      3
    )

    XCTAssertEqual(
      reorderView.resolvedReorderTargetIndex(sourceIndex: 0, proposedIndex: 2, currentIndex: 0),
      1
    )
  }

  func testInvalidateHeightCacheAtIndexesClearsAfterRecalculation() {
    let reorderView = ReorderableScrollView(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
    reorderView.setItems((0..<4).map { _ in UIView() })
    reorderView.layoutIfNeeded()

    reorderView.invalidateHeightCache(at: [1, 3])
    XCTAssertTrue(reorderView.invalidatedHeightIndexes.contains(1))
    XCTAssertTrue(reorderView.invalidatedHeightIndexes.contains(3))

    reorderView.recalcHeightsIfNeededInternal(reason: .boundsChanged)
    XCTAssertTrue(reorderView.invalidatedHeightIndexes.isEmpty)
  }

  func testAutoScrollVelocityTransitionsAtEdges() {
    var config = ReorderableScrollView.Config.default
    config.edgeAutoScrollZone = 100
    config.minimumAutoScrollSpeed = 120
    config.maxAutoScrollSpeed = 900
    config.edgeAutoScrollActivationDelay = 0
    let controller = ReorderAutoScrollController(config: config)

    let neutralVelocity = controller.velocity(
      visibleTouchY: 300,
      visibleSnapshotMinY: 280,
      visibleSnapshotMaxY: 340,
      visibleHeight: 640,
      draggedItemHeight: 72
    )
    XCTAssertEqual(neutralVelocity, 0, accuracy: 0.001)

    let topVelocity = controller.velocity(
      visibleTouchY: 12,
      visibleSnapshotMinY: 8,
      visibleSnapshotMaxY: 70,
      visibleHeight: 640,
      draggedItemHeight: 72
    )
    XCTAssertLessThan(topVelocity, 0)

    let bottomVelocity = controller.velocity(
      visibleTouchY: 628,
      visibleSnapshotMinY: 570,
      visibleSnapshotMaxY: 636,
      visibleHeight: 640,
      draggedItemHeight: 72
    )
    XCTAssertGreaterThan(bottomVelocity, 0)
  }

  func testAutoScrollVelocityScalesWithDraggedItemHeight() {
    var config = ReorderableScrollView.Config.default
    config.edgeAutoScrollZone = 100
    config.minimumAutoScrollSpeed = 120
    config.maxAutoScrollSpeed = 900
    config.edgeAutoScrollActivationDelay = 0
    let controller = ReorderAutoScrollController(config: config)

    let smallItemVelocity = controller.velocity(
      visibleTouchY: 628,
      visibleSnapshotMinY: 580,
      visibleSnapshotMaxY: 636,
      visibleHeight: 640,
      draggedItemHeight: 44
    )

    let largeItemVelocity = controller.velocity(
      visibleTouchY: 628,
      visibleSnapshotMinY: 500,
      visibleSnapshotMaxY: 636,
      visibleHeight: 640,
      draggedItemHeight: 180
    )

    XCTAssertGreaterThan(largeItemVelocity, smallItemVelocity)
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
}
#endif
