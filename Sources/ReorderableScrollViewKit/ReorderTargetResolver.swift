import UIKit

enum ReorderTargetResolver {

  static func targetIndex(forDragMidY midYInContent: CGFloat, itemFrames: [CGRect]) -> Int {
    guard !itemFrames.isEmpty else { return 0 }

    var lowerBound = 0
    var upperBound = itemFrames.count

    while lowerBound < upperBound {
      let middle = lowerBound + (upperBound - lowerBound) / 2
      if midYInContent < itemFrames[middle].midY {
        upperBound = middle
      } else {
        lowerBound = middle + 1
      }
    }

    return min(itemFrames.count - 1, lowerBound)
  }

  static func itemIndex(containingY yInContent: CGFloat, itemFrames: [CGRect]) -> Int? {
    guard !itemFrames.isEmpty else { return nil }

    var lowerBound = 0
    var upperBound = itemFrames.count - 1

    while lowerBound <= upperBound {
      let middle = lowerBound + (upperBound - lowerBound) / 2
      let frame = itemFrames[middle]

      if yInContent < frame.minY {
        upperBound = middle - 1
        continue
      }

      if yInContent >= frame.maxY {
        lowerBound = middle + 1
        continue
      }

      return middle
    }

    return nil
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
