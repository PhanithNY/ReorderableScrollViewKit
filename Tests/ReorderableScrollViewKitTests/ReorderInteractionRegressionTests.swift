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
}
#endif
