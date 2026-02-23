import UIKit

extension ReorderableScrollView {

  public func recalcHeightsIfNeeded(reason: LayoutReason) {
    recalcHeightsIfNeededInternal(reason: reason)
    layoutItemViewsIfNeeded(animated: false)
  }

  public func invalidateHeightCache() {
    needsHeightRecalculation = true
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

    guard forceRecalc || needsHeightRecalculation || widthChanged || countChanged else {
      return
    }

    guard !itemViews.isEmpty else {
      cachedHeights = []
      itemFrames = []
      needsHeightRecalculation = false
      lastMeasuredItemWidth = width
      return
    }

    cachedHeights = itemViews.map { measureHeight(for: $0, fittingWidth: width) }
    needsHeightRecalculation = false
    lastMeasuredItemWidth = width
  }

  func layoutItemViewsIfNeeded(animated: Bool) {
    guard scrollView.bounds.width > 0 else { return }

    if cachedHeights.count != itemViews.count {
      recalcHeightsIfNeededInternal(reason: .explicitRefresh)
    }

    let contentHeight = recomputeItemFrames()

    let applyFrames = {
      for (index, view) in self.itemViews.enumerated() where index < self.itemFrames.count {
        view.frame = self.itemFrames[index]
      }
    }

    if animated {
      UIView.animate(
        withDuration: max(0.12, config.animationDuration * 0.9),
        delay: 0,
        usingSpringWithDamping: 0.9,
        initialSpringVelocity: 0.8,
        options: [.allowUserInteraction, .beginFromCurrentState],
        animations: applyFrames
      )
    } else {
      applyFrames()
    }

    contentView.frame = CGRect(x: 0, y: 0, width: scrollView.bounds.width, height: contentHeight)
    scrollView.contentSize = CGSize(width: scrollView.bounds.width, height: contentHeight)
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
    ReorderTargetResolver.itemIndex(
      containingY: pointInContent.y,
      itemFrames: itemFrames
    )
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
