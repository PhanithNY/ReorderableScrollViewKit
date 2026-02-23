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
    guard canMoveItem(at: index) else { return }

    let sourceView = itemViews[index]
    if let canStartDraggingItem, !canStartDraggingItem(sourceView, index) {
      return
    }
    if let dragHandleViewProvider {
      guard let handleView = dragHandleViewProvider(sourceView, index) else { return }
      guard handleView.isDescendant(of: sourceView) else { return }
      let pointInHandle = scrollView.convert(locationInScrollView, to: handleView)
      guard handleView.bounds.contains(pointInHandle) else { return }
    }

    let sourceFrameInScroll = scrollView.convert(sourceView.frame, from: contentView)
    let snapshot = makeSnapshot(for: sourceView)
    snapshot.frame = sourceFrameInScroll

    scrollView.addSubview(snapshot)
    applyPlaceholderAppearance(to: sourceView)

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
    dragContext?.lastTouchSampleY = locationInScrollView.y
    dragContext?.lastTouchSampleTimestamp = CACurrentMediaTime()
    reverseSwapCooldownGate.reset()
    stepHapticThrottleGate.reset()
    keyboardSelectedIndex = index
    dragStateMachine.beginDrag()

    wasPanGestureEnabledBeforeDrag = scrollView.panGestureRecognizer.isEnabled
    scrollView.panGestureRecognizer.isEnabled = false

    prepareFeedbackIfNeeded()
    onWillBeginMove?(index)
    delegate?.reorderableScrollView(self, willBeginMoveFrom: index)

    delegate?.reorderableScrollView(self, didBeginDraggingItemAt: index)
    onDragIndexChanged?(index)

    triggerLiftFeedbackIfNeeded()
    dragStateMachine.finishLift()

    if isReduceMotionActive() {
      UIView.animate(
        withDuration: resolvedAnimationDuration(0.14),
        delay: 0,
        options: [.allowUserInteraction, .beginFromCurrentState, .curveEaseOut],
        animations: {
          snapshot.transform = CGAffineTransform(scaleX: self.resolvedLiftScale(), y: self.resolvedLiftScale())
          snapshot.layer.shadowOpacity = self.config.liftShadowOpacity
          snapshot.layer.shadowRadius = self.config.liftShadowRadius
          snapshot.layer.shadowOffset = CGSize(width: 0, height: 8)
        }
      )
    } else {
      UIView.animate(
        withDuration: resolvedAnimationDuration(0.18),
        delay: 0,
        usingSpringWithDamping: 0.86,
        initialSpringVelocity: 0.25,
        options: [.allowUserInteraction, .beginFromCurrentState],
        animations: {
          snapshot.transform = CGAffineTransform(scaleX: self.resolvedLiftScale(), y: self.resolvedLiftScale())
          snapshot.layer.shadowOpacity = self.config.liftShadowOpacity
          snapshot.layer.shadowRadius = self.config.liftShadowRadius
          snapshot.layer.shadowOffset = CGSize(width: 0, height: 8)
        }
      )
    }
  }

  func continueDrag(at locationInScrollView: CGPoint, shouldUpdateAutoScrollVelocity: Bool) {
    guard let context = dragContext else { return }

    let nowTimestamp = CACurrentMediaTime()
    if context.lastTouchSampleTimestamp > 0 {
      let deltaTime = nowTimestamp - context.lastTouchSampleTimestamp
      if deltaTime > 0 {
        let deltaY = locationInScrollView.y - context.lastTouchSampleY
        context.estimatedVelocityY = deltaY / CGFloat(deltaTime)
      }
    }
    context.lastTouchSampleY = locationInScrollView.y
    context.lastTouchSampleTimestamp = nowTimestamp

    latestTouchLocationInScrollView = locationInScrollView

    let snapshotCenterY = locationInScrollView.y + context.touchOffsetToSnapshotCenterY
    context.snapshotView.center = CGPoint(x: context.snapshotCenterX, y: snapshotCenterY)

    let snapshotCenterInContent = scrollView.convert(context.snapshotView.center, to: contentView)
    let proposedIndex = targetIndex(
      forDragMidY: snapshotCenterInContent.y,
      currentIndex: context.currentIndex
    )
    let newIndex = resolvedReorderTargetIndex(
      sourceIndex: context.originalIndex,
      proposedIndex: proposedIndex,
      currentIndex: context.currentIndex
    )

    if newIndex != context.currentIndex {
      let fromIndex = context.currentIndex

      let timestamp = CACurrentMediaTime()
      if reverseSwapCooldownGate.shouldAllowSwap(from: fromIndex, to: newIndex, at: timestamp),
        moveElement(&itemViews, from: fromIndex, to: newIndex)
      {
        _ = moveElement(&cachedHeights, from: fromIndex, to: newIndex)
        reverseSwapCooldownGate.registerSwap(from: fromIndex, to: newIndex, at: timestamp)
        context.currentIndex = newIndex
        keyboardSelectedIndex = newIndex

        synchronizeSubviewOrder()
        layoutItemViewsIfNeeded(animated: true)
        refreshAccessibilityReorderActions()

        if stepHapticThrottleGate.shouldTrigger(at: timestamp) {
          triggerStepFeedbackIfNeeded()
          stepHapticThrottleGate.registerTrigger(at: timestamp)
        }
        onDidUpdateMoveTarget?(context.originalIndex, newIndex)
        delegate?.reorderableScrollView(self, didUpdateMoveTargetFrom: context.originalIndex, to: newIndex)

        if shouldEmitSwapCommitDuringDrag() {
          onMove?(fromIndex, newIndex)
          delegate?.reorderableScrollView(self, didCommitMoveFrom: fromIndex, to: newIndex)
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

    guard let context = dragContext else {
      reverseSwapCooldownGate.reset()
      stepHapticThrottleGate.reset()
      dragStateMachine.reset()
      return
    }
    dragStateMachine.beginDrop()

    if cancelled, context.currentIndex != context.originalIndex, shouldRevertVisualOrderOnCancel() {
      _ = moveElement(&itemViews, from: context.currentIndex, to: context.originalIndex)
      _ = moveElement(&cachedHeights, from: context.currentIndex, to: context.originalIndex)
      synchronizeSubviewOrder()
      layoutItemViewsIfNeeded(animated: false)
      applyPlaceholderAppearance(to: context.originalView)
    }

    let fromIndex = context.originalIndex
    let toIndex = (cancelled && shouldRevertVisualOrderOnCancel()) ? context.originalIndex : context.currentIndex

    let landingFrameInScroll: CGRect
    if itemFrames.indices.contains(toIndex) {
      landingFrameInScroll = scrollView.convert(itemFrames[toIndex], from: contentView)
    } else {
      landingFrameInScroll = context.snapshotView.frame
    }

    let cleanup = {
      self.resetPlaceholderAppearance(for: context.originalView)
      context.snapshotView.removeFromSuperview()

      self.dragContext = nil
      self.latestTouchLocationInScrollView = .zero

      self.recalcHeightsIfNeeded(reason: .afterDrop)
      self.triggerDropFeedbackIfNeeded(cancelled: cancelled)

      if self.shouldEmitFinalCommitOnDrop(cancelled: cancelled, fromIndex: fromIndex, toIndex: toIndex) {
        self.onMove?(fromIndex, toIndex)
        self.delegate?.reorderableScrollView(self, didCommitMoveFrom: fromIndex, to: toIndex)
      }
      if cancelled {
        self.onDidCancelMove?(fromIndex)
        self.delegate?.reorderableScrollView(self, didCancelMoveFrom: fromIndex)
      }

      self.onDidFinishMove?(fromIndex, toIndex, cancelled)
      self.delegate?.reorderableScrollView(self, didFinishMoveFrom: fromIndex, to: toIndex, cancelled: cancelled)
      self.delegate?.reorderableScrollView(self, didEndDraggingFrom: fromIndex, to: toIndex, cancelled: cancelled)
      self.keyboardSelectedIndex = toIndex
      self.refreshAccessibilityReorderActions()
      self.reverseSwapCooldownGate.reset()
      self.stepHapticThrottleGate.reset()
      self.dragStateMachine.reset()
    }

    let animations = {
      if self.isReduceMotionActive() {
        UIView.animate(
          withDuration: self.resolvedAnimationDuration(self.config.animationDuration),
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
      } else {
        let normalizedVelocity = min(2.2, max(0.15, abs(context.estimatedVelocityY) / 1200))
        UIView.animate(
          withDuration: self.resolvedAnimationDuration(self.config.animationDuration),
          delay: 0,
          usingSpringWithDamping: 0.85,
          initialSpringVelocity: normalizedVelocity,
          options: [.allowUserInteraction, .beginFromCurrentState],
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
    snapshotView.layer.shadowPath = UIBezierPath(
      roundedRect: snapshotView.bounds,
      cornerRadius: snapshotView.layer.cornerRadius
    ).cgPath
    snapshotView.layer.shouldRasterize = true
    snapshotView.layer.rasterizationScale = UIScreen.main.scale

    return snapshotView
  }

  public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
    if isTouchInNestedHorizontalScroll(touch) {
      return false
    }
    if isTouchInsideDragHandle(touch) {
      return true
    }
    return !isTouchInsideInteractiveControl(touch)
  }

  public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
    false
  }
}
