import UIKit

extension ReorderableScrollView {

  public func recalcHeightsIfNeeded(reason: LayoutReason) {
    recalcHeightsIfNeededInternal(reason: reason)
    layoutItemViewsIfNeeded(animated: false)
  }

  public func invalidateHeightCache() {
    needsHeightRecalculation = true
    invalidatedHeightIndexes = []
    setNeedsLayout()
  }

  public func invalidateHeightCache(at indexes: IndexSet) {
    guard !indexes.isEmpty else { return }
    invalidatedHeightIndexes.formUnion(indexes)
    setNeedsLayout()
  }

  func recalcHeightsIfNeededInternal(reason: LayoutReason) {
    let width = itemFittingWidth()
    guard width > 0 else {
      setNeedsLayout()
      return
    }

    let forceRecalc = reason == .initial || reason == .afterDrop || reason == .explicitRefresh
    let widthChanged = abs(lastMeasuredItemWidth - width) > 0.5
    let countChanged = cachedHeights.count != itemViews.count
    let hasPartialInvalidations = !invalidatedHeightIndexes.isEmpty

    guard forceRecalc || needsHeightRecalculation || widthChanged || countChanged || hasPartialInvalidations else {
      return
    }

    guard !itemViews.isEmpty else {
      cachedHeights = []
      itemFrames = []
      invalidatedHeightIndexes = []
      needsHeightRecalculation = false
      lastMeasuredItemWidth = width
      return
    }

    let shouldRecomputeAll = forceRecalc || needsHeightRecalculation || widthChanged || countChanged
    if shouldRecomputeAll {
      cachedHeights = itemViews.map { measureHeight(for: $0, fittingWidth: width) }
      invalidatedHeightIndexes = []
      needsHeightRecalculation = false
      lastMeasuredItemWidth = width
      return
    }

    for index in invalidatedHeightIndexes where itemViews.indices.contains(index) {
      if cachedHeights.indices.contains(index) {
        cachedHeights[index] = measureHeight(for: itemViews[index], fittingWidth: width)
      }
    }
    invalidatedHeightIndexes = []
    lastMeasuredItemWidth = width
  }

  func layoutItemViewsIfNeeded(animated: Bool) {
    guard scrollView.bounds.width > 0 else { return }

    if cachedHeights.count != itemViews.count {
      recalcHeightsIfNeededInternal(reason: .explicitRefresh)
    }

    let contentHeight = recomputeItemFrames()
    let changedIndexes = indexesWithChangedFrames()
    let shouldAnimate = animated && !changedIndexes.isEmpty && changedIndexes.count <= 42

    let applyFrames = {
      for index in changedIndexes where index < self.itemFrames.count {
        let view = self.itemViews[index]
        view.frame = self.itemFrames[index]
      }
    }

    if shouldAnimate {
      if isReduceMotionActive() {
        UIView.animate(
          withDuration: resolvedAnimationDuration(config.animationDuration * 0.7, minimum: 0.06),
          delay: 0,
          options: [.allowUserInteraction, .beginFromCurrentState, .curveEaseOut],
          animations: applyFrames
        )
      } else {
        UIView.animate(
          withDuration: resolvedAnimationDuration(max(0.12, config.animationDuration * 0.9)),
          delay: 0,
          usingSpringWithDamping: 0.9,
          initialSpringVelocity: 0.8,
          options: [.allowUserInteraction, .beginFromCurrentState],
          animations: applyFrames
        )
      }
    } else {
      applyFrames()
    }

    lastAppliedItemFrames = itemFrames
    contentView.frame = CGRect(x: 0, y: 0, width: scrollView.bounds.width, height: contentHeight)
    scrollView.contentSize = CGSize(width: scrollView.bounds.width, height: contentHeight)
  }

  func indexesWithChangedFrames() -> [Int] {
    guard itemFrames.count == itemViews.count else {
      return Array(itemViews.indices)
    }

    guard lastAppliedItemFrames.count == itemFrames.count else {
      return Array(itemViews.indices)
    }

    var changedIndexes: [Int] = []
    changedIndexes.reserveCapacity(itemFrames.count)
    for index in itemFrames.indices {
      if framesApproximatelyEqual(lastAppliedItemFrames[index], itemFrames[index]) == false {
        changedIndexes.append(index)
      }
    }
    return changedIndexes
  }

  func framesApproximatelyEqual(_ lhs: CGRect, _ rhs: CGRect) -> Bool {
    abs(lhs.origin.x - rhs.origin.x) < 0.5 &&
    abs(lhs.origin.y - rhs.origin.y) < 0.5 &&
    abs(lhs.size.width - rhs.size.width) < 0.5 &&
    abs(lhs.size.height - rhs.size.height) < 0.5
  }

  func itemFittingWidth() -> CGFloat {
    let insets = resolvedContentInsets()
    return max(0, scrollView.bounds.width - insets.left - insets.right)
  }

  func measureHeight(for view: UIView, fittingWidth: CGFloat) -> CGFloat {
    guard fittingWidth > 0 else { return 0 }

    view.setNeedsLayout()
    view.layoutIfNeeded()

    let targetSize = CGSize(width: fittingWidth, height: UIView.layoutFittingCompressedSize.height)
    let fittingSize = view.systemLayoutSizeFitting(
      targetSize,
      withHorizontalFittingPriority: .required,
      verticalFittingPriority: .fittingSizeLevel
    )

    let height = ceil(fittingSize.height)
    if height > 0 {
      return height
    }

    return max(44, ceil(view.bounds.height))
  }

  func recomputeItemFrames() -> CGFloat {
    let width = itemFittingWidth()
    let insets = resolvedContentInsets()

    guard !itemViews.isEmpty else {
      itemFrames = []
      return insets.top + insets.bottom
    }

    var y = insets.top
    var frames: [CGRect] = []
    frames.reserveCapacity(itemViews.count)

    for index in itemViews.indices {
      let itemHeight = index < cachedHeights.count ? cachedHeights[index] : 44
      let frame = CGRect(x: insets.left, y: y, width: width, height: itemHeight)
      frames.append(frame)

      y += itemHeight
      if index < itemViews.count - 1 {
        y += config.itemSpacing
      }
    }

    itemFrames = frames
    return y + insets.bottom
  }

  func indexForItem(at pointInContent: CGPoint) -> Int? {
    itemFrames.firstIndex(where: { $0.contains(pointInContent) })
  }

  func targetIndex(forDragMidY midYInContent: CGFloat) -> Int {
    ReorderTargetResolver.targetIndex(
      forDragMidY: midYInContent,
      itemFrames: itemFrames
    )
  }

  /// A stabilized target resolver used during active drag to prevent index flapping when hovering near boundaries.
  /// It adds a small hysteresis band around adjacent item midpoints.
  func targetIndex(forDragMidY midYInContent: CGFloat, currentIndex: Int) -> Int {
    ReorderTargetResolver.stabilizedTargetIndex(
      forDragMidY: midYInContent,
      currentIndex: currentIndex,
      itemFrames: itemFrames,
      itemSpacing: config.itemSpacing
    )
  }

  func reorderHysteresisDistance(aroundIndex index: Int, adjacentIndex: Int) -> CGFloat {
    ReorderTargetResolver.reorderHysteresisDistance(
      aroundIndex: index,
      adjacentIndex: adjacentIndex,
      itemFrames: itemFrames,
      itemSpacing: config.itemSpacing
    )
  }
}
