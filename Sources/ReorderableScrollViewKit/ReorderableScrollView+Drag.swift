import UIKit

extension ReorderableScrollView: UIGestureRecognizerDelegate {

  @objc
  func handleLongPressGesture(_ gesture: UILongPressGestureRecognizer) {
    let locationInScrollView = gesture.location(in: scrollView)

    switch gesture.state {
    case .began:
      beginDrag(at: locationInScrollView)
    case .changed:
      continueDrag(at: locationInScrollView, shouldUpdateAutoScrollVelocity: true)
    case .ended:
      endDrag(cancelled: false, animated: true)
    case .cancelled, .failed:
      endDrag(cancelled: true, animated: true)
    default:
      break
    }
  }

  func beginDrag(at locationInScrollView: CGPoint) {
    guard isReorderingEnabled else { return }
    guard dragContext == nil else { return }
    guard !itemViews.isEmpty else { return }

    recalcHeightsIfNeeded(reason: .explicitRefresh)

    let pointInContent = scrollView.convert(locationInScrollView, to: contentView)
    guard let index = indexForItem(at: pointInContent), index < itemViews.count else { return }
    guard isItemIndexLocked(index) == false else { return }

    let sourceView = itemViews[index]
    if let canStartDraggingItem, !canStartDraggingItem(sourceView, index) {
      return
    }

    let sourceFrameInScroll = scrollView.convert(sourceView.frame, from: contentView)
    let snapshot = makeSnapshot(for: sourceView)
    snapshot.frame = sourceFrameInScroll

    scrollView.addSubview(snapshot)
    sourceView.alpha = 0

    let touchOffsetY = snapshot.center.y - locationInScrollView.y
    latestTouchLocationInScrollView = locationInScrollView
    dragContext = DragContext(
      originalIndex: index,
      currentIndex: index,
      originalView: sourceView,
      snapshotView: snapshot,
      snapshotCenterX: snapshot.center.x,
      touchOffsetToSnapshotCenterY: touchOffsetY
    )

    wasPanGestureEnabledBeforeDrag = scrollView.panGestureRecognizer.isEnabled
    scrollView.panGestureRecognizer.isEnabled = false

    if config.isHapticsEnabled {
      impactFeedback.prepare()
    }

    delegate?.reorderableScrollView(self, didBeginDraggingItemAt: index)
    onDragIndexChanged?(index)

    UIViewPropertyAnimator(duration: 0.16, curve: .easeOut) {
      snapshot.transform = CGAffineTransform(scaleX: self.config.liftScale, y: self.config.liftScale)
      snapshot.layer.shadowOpacity = self.config.liftShadowOpacity
      snapshot.layer.shadowRadius = self.config.liftShadowRadius
      snapshot.layer.shadowOffset = CGSize(width: 0, height: 8)
    }.startAnimation()
  }

  func continueDrag(at locationInScrollView: CGPoint, shouldUpdateAutoScrollVelocity: Bool) {
    guard let context = dragContext else { return }

    latestTouchLocationInScrollView = locationInScrollView

    let snapshotCenterY = locationInScrollView.y + context.touchOffsetToSnapshotCenterY
    context.snapshotView.center = CGPoint(x: context.snapshotCenterX, y: snapshotCenterY)

    let touchPointInContent = scrollView.convert(locationInScrollView, to: contentView)
    let proposedIndex = targetIndex(forDragMidY: touchPointInContent.y)
    let newIndex = resolvedReorderTargetIndex(proposedIndex: proposedIndex, currentIndex: context.currentIndex)

    if newIndex != context.currentIndex {
      let fromIndex = context.currentIndex

      if moveElement(&itemViews, from: fromIndex, to: newIndex) {
        _ = moveElement(&cachedHeights, from: fromIndex, to: newIndex)
        context.currentIndex = newIndex

        synchronizeSubviewOrder()
        layoutItemViewsIfNeeded(animated: true)

        if config.isHapticsEnabled {
          if #available(iOS 13.0, *) {
            impactFeedback.impactOccurred(intensity: 0.75)
          } else {
            impactFeedback.impactOccurred()
          }
          impactFeedback.prepare()
        }
      }
    }

    delegate?.reorderableScrollView(self, dragDidUpdateCurrentIndex: context.currentIndex)
    onDragIndexChanged?(context.currentIndex)

    if shouldUpdateAutoScrollVelocity {
      updateAutoScrollVelocity(for: locationInScrollView)
    }
  }

  func endDrag(cancelled: Bool, animated: Bool = true) {
    stopAutoScroll()

    scrollView.panGestureRecognizer.isEnabled = wasPanGestureEnabledBeforeDrag
    wasPanGestureEnabledBeforeDrag = true

    guard let context = dragContext else { return }

    if cancelled, context.currentIndex != context.originalIndex {
      _ = moveElement(&itemViews, from: context.currentIndex, to: context.originalIndex)
      _ = moveElement(&cachedHeights, from: context.currentIndex, to: context.originalIndex)
      synchronizeSubviewOrder()
      layoutItemViewsIfNeeded(animated: false)
      context.originalView.alpha = 0
    }

    let fromIndex = context.originalIndex
    let toIndex = cancelled ? context.originalIndex : context.currentIndex

    let landingFrameInScroll: CGRect
    if itemFrames.indices.contains(toIndex) {
      landingFrameInScroll = scrollView.convert(itemFrames[toIndex], from: contentView)
    } else {
      landingFrameInScroll = context.snapshotView.frame
    }

    let cleanup = {
      context.originalView.alpha = 1
      context.snapshotView.removeFromSuperview()

      self.dragContext = nil
      self.latestTouchLocationInScrollView = .zero

      self.recalcHeightsIfNeeded(reason: .afterDrop)

      if !cancelled, fromIndex != toIndex {
        self.onMove?(fromIndex, toIndex)
        self.delegate?.reorderableScrollView(self, didCommitMoveFrom: fromIndex, to: toIndex)
      }

      self.delegate?.reorderableScrollView(self, didEndDraggingFrom: fromIndex, to: toIndex, cancelled: cancelled)
    }

    let animations = {
      UIView.animate(
        withDuration: self.config.animationDuration,
        delay: 0,
        options: [.allowUserInteraction, .beginFromCurrentState, .curveEaseOut],
        animations: {
          context.snapshotView.transform = .identity
          context.snapshotView.layer.shadowOpacity = 0
          context.snapshotView.frame = landingFrameInScroll
        },
        completion: { _ in
          cleanup()
        }
      )
    }

    if animated {
      animations()
    } else {
      context.snapshotView.transform = .identity
      context.snapshotView.layer.shadowOpacity = 0
      context.snapshotView.frame = landingFrameInScroll
      cleanup()
    }
  }

  func makeSnapshot(for view: UIView) -> UIView {
    let snapshotView: UIView

    if let generatedSnapshot = view.snapshotView(afterScreenUpdates: false) {
      snapshotView = generatedSnapshot
    } else {
      let renderer = UIGraphicsImageRenderer(bounds: view.bounds)
      let image = renderer.image { _ in
        view.drawHierarchy(in: view.bounds, afterScreenUpdates: false)
      }

      let imageView = UIImageView(image: image)
      imageView.frame = view.bounds
      imageView.contentMode = .scaleToFill
      snapshotView = UIView(frame: view.bounds)
      snapshotView.addSubview(imageView)
    }

    if #available(iOS 13.0, *) {
      snapshotView.layer.cornerCurve = .continuous
    }
    snapshotView.layer.cornerRadius = view.layer.cornerRadius
    snapshotView.layer.masksToBounds = false
    snapshotView.layer.shadowColor = UIColor.black.cgColor
    snapshotView.layer.shadowOpacity = 0
    snapshotView.layer.shadowRadius = 0

    return snapshotView
  }

  public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
    if touch.view is UIControl {
      return false
    }

    return true
  }

  public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
    false
  }
}
