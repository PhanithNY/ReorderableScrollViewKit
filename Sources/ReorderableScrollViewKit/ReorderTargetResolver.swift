import UIKit

enum ReorderTargetResolver {

  static func targetIndex(forDragMidY midYInContent: CGFloat, itemFrames: [CGRect]) -> Int {
    guard !itemFrames.isEmpty else { return 0 }

    for (index, frame) in itemFrames.enumerated() {
      if midYInContent < frame.midY {
        return index
      }
    }

    return itemFrames.count - 1
  }

  static func stabilizedTargetIndex(
    forDragMidY midYInContent: CGFloat,
    currentIndex: Int,
    itemFrames: [CGRect],
    itemSpacing: CGFloat
  ) -> Int {
    guard !itemFrames.isEmpty else { return 0 }
    guard itemFrames.indices.contains(currentIndex) else {
      return targetIndex(forDragMidY: midYInContent, itemFrames: itemFrames)
    }

    var resolvedIndex = currentIndex

    while resolvedIndex > 0 {
      let previousIndex = resolvedIndex - 1
      let previousMidY = itemFrames[previousIndex].midY
      let hysteresis = reorderHysteresisDistance(
        aroundIndex: resolvedIndex,
        adjacentIndex: previousIndex,
        itemFrames: itemFrames,
        itemSpacing: itemSpacing
      )

      guard midYInContent < previousMidY - hysteresis else { break }
      resolvedIndex = previousIndex
    }

    while resolvedIndex < itemFrames.count - 1 {
      let nextIndex = resolvedIndex + 1
      let nextMidY = itemFrames[nextIndex].midY
      let hysteresis = reorderHysteresisDistance(
        aroundIndex: resolvedIndex,
        adjacentIndex: nextIndex,
        itemFrames: itemFrames,
        itemSpacing: itemSpacing
      )

      guard midYInContent > nextMidY + hysteresis else { break }
      resolvedIndex = nextIndex
    }

    return resolvedIndex
  }

  static func reorderHysteresisDistance(
    aroundIndex index: Int,
    adjacentIndex: Int,
    itemFrames: [CGRect],
    itemSpacing: CGFloat
  ) -> CGFloat {
    guard itemFrames.indices.contains(index), itemFrames.indices.contains(adjacentIndex) else {
      return 10
    }

    let currentHeight = itemFrames[index].height
    let adjacentHeight = itemFrames[adjacentIndex].height
    let baseline = min(currentHeight, adjacentHeight) * 0.12
    let spacingBias = itemSpacing * 0.35
    return min(24, max(8, baseline + spacingBias))
  }
}
