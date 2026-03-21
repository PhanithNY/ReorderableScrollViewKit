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
    guard canMoveAtIndex(index) else { return }

    let sourceView = itemViews[index]
    if let canStartDraggingItem, !canStartDraggingItem(sourceView, index) {
      return
    }

    let sourceFrameInScroll = scrollView.convert(sourceView.frame, from: contentView)
    let snapshot = makeSnapshot(for: sourceView)
    snapshot.frame = sourceFrameInScroll

    scrollView.addSubview(snapshot)
    sourceView.alpha = 0
    installDragPlaceholder(for: sourceView, at: index)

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
    dragStateMachine.beginDrag()

    wasPanGestureEnabledBeforeDrag = scrollView.panGestureRecognizer.isEnabled
    scrollView.panGestureRecognizer.isEnabled = false

    prepareFeedbackIfNeeded()

    delegate?.reorderableScrollView(self, didBeginDraggingItemAt: index)

    triggerLiftFeedbackIfNeeded()
    dragStateMachine.finishLift()

    UIView.animate(
      withDuration: 0.18,
      delay: 0,
      usingSpringWithDamping: 0.86,
      initialSpringVelocity: 0.25,
      options: [.allowUserInteraction, .beginFromCurrentState],
      animations: {
        snapshot.transform = CGAffineTransform(scaleX: self.config.liftScale, y: self.config.liftScale)
        snapshot.layer.shadowOpacity = self.config.liftShadowOpacity
        snapshot.layer.shadowRadius = self.config.liftShadowRadius
        snapshot.layer.shadowOffset = CGSize(width: 0, height: 8)
      }
    )
  }

  func continueDrag(at locationInScrollView: CGPoint, shouldUpdateAutoScrollVelocity: Bool) {
    guard let context = dragContext else { return }
    let previousIndex = context.currentIndex

    latestTouchLocationInScrollView = locationInScrollView

    let snapshotCenterY = locationInScrollView.y + context.touchOffsetToSnapshotCenterY
    context.snapshotView.center = CGPoint(x: context.snapshotCenterX, y: snapshotCenterY)

    let snapshotCenterInContent = scrollView.convert(context.snapshotView.center, to: contentView)
    let proposedIndex = targetIndex(
      forDragMidY: snapshotCenterInContent.y,
      currentIndex: context.currentIndex
    )
    let newIndex = resolvedReorderTargetIndex(proposedIndex: proposedIndex, currentIndex: context.currentIndex)

    if newIndex != context.currentIndex {
      let fromIndex = context.currentIndex

      if moveElement(&itemViews, from: fromIndex, to: newIndex) {
        _ = moveElement(&cachedHeights, from: fromIndex, to: newIndex)
        context.currentIndex = newIndex

        synchronizeSubviewOrder()
        layoutItemViewsIfNeeded(animated: true)

        triggerStepFeedbackIfNeeded()
      }
    }
    positionDragPlaceholder(at: context.currentIndex, animated: context.currentIndex != previousIndex)

    if emitsContinuousDragIndexUpdates || context.currentIndex != previousIndex {
      delegate?.reorderableScrollView(self, dragDidUpdateCurrentIndex: context.currentIndex)
    }

    if shouldUpdateAutoScrollVelocity {
      updateAutoScrollVelocity(for: locationInScrollView)
    }
  }

  func endDrag(cancelled: Bool, animated: Bool = true) {
    stopAutoScroll()

    scrollView.panGestureRecognizer.isEnabled = wasPanGestureEnabledBeforeDrag
    wasPanGestureEnabledBeforeDrag = true

    guard let context = dragContext else {
      removeDragPlaceholder()
      dragStateMachine.reset()
      return
    }
    dragStateMachine.beginDrop()

    if cancelled, context.currentIndex != context.originalIndex {
      _ = moveElement(&itemViews, from: context.currentIndex, to: context.originalIndex)
      _ = moveElement(&cachedHeights, from: context.currentIndex, to: context.originalIndex)
      synchronizeSubviewOrder()
      layoutItemViewsIfNeeded(animated: false)
      context.originalView.alpha = 0
    }

    let fromIndex = context.originalIndex
    let toIndex = cancelled ? context.originalIndex : context.currentIndex
    positionDragPlaceholder(at: toIndex, animated: false)

    let landingFrameInScroll: CGRect
    if itemFrames.indices.contains(toIndex) {
      landingFrameInScroll = scrollView.convert(itemFrames[toIndex], from: contentView)
    } else {
      landingFrameInScroll = context.snapshotView.frame
    }

    let cleanup = {
      context.originalView.alpha = 1
      context.snapshotView.removeFromSuperview()
      self.removeDragPlaceholder()

      self.dragContext = nil
      self.latestTouchLocationInScrollView = .zero

      self.recalcHeightsIfNeeded(reason: .afterDrop)
      self.triggerDropFeedbackIfNeeded(cancelled: cancelled)

      if !cancelled, fromIndex != toIndex {
        self.delegate?.reorderableScrollView(self, didCommitMoveFrom: fromIndex, to: toIndex)
      }

      self.delegate?.reorderableScrollView(self, didEndDraggingFrom: fromIndex, to: toIndex, cancelled: cancelled)
      self.dragStateMachine.reset()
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

  func makeSnapshotImage(for view: UIView) -> UIImage? {
    guard view.bounds.width > 0, view.bounds.height > 0 else { return nil }

    let format = UIGraphicsImageRendererFormat(for: traitCollection)
    format.opaque = false

    let renderer = UIGraphicsImageRenderer(bounds: view.bounds, format: format)
    return renderer.image { _ in
      if !view.drawHierarchy(in: view.bounds, afterScreenUpdates: false) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        view.layer.render(in: context)
      }
    }
  }

  func installDragPlaceholder(for sourceView: UIView, at index: Int) {
    let placeholder = delegate?.reorderableScrollView(self, placeholderViewForDragAt: index) ?? makeDefaultDragPlaceholder(for: sourceView)
    placeholder.removeFromSuperview()
    placeholder.isUserInteractionEnabled = false

    dragPlaceholderView = placeholder
    contentView.addSubview(placeholder)
    positionDragPlaceholder(at: index, animated: false)
  }

  func positionDragPlaceholder(at index: Int, animated: Bool) {
    guard let placeholder = dragPlaceholderView else { return }
    guard itemFrames.indices.contains(index) else { return }

    let targetFrame = itemFrames[index]
    if animated {
      UIView.animate(
        withDuration: max(0.12, config.animationDuration * 0.9),
        delay: 0,
        options: [.allowUserInteraction, .beginFromCurrentState],
        animations: {
          placeholder.frame = targetFrame
        }
      )
    } else {
      placeholder.frame = targetFrame
    }
  }

  func removeDragPlaceholder() {
    dragPlaceholderView?.removeFromSuperview()
    dragPlaceholderView = nil
  }

  func makeDefaultDragPlaceholder(for sourceView: UIView) -> UIView {
    guard let image = makeSnapshotImage(for: sourceView) else {
      let placeholder = DefaultDragPlaceholderView()
      let cornerRadius = sourceView.layer.cornerRadius > 0 ? sourceView.layer.cornerRadius : 12
      placeholder.configure(cornerRadius: cornerRadius)
      return placeholder
    }

    let placeholder = SnapshotDragPlaceholderView(image: image)
    let cornerRadius = sourceView.layer.cornerRadius > 0 ? sourceView.layer.cornerRadius : 12
    placeholder.configure(cornerRadius: cornerRadius)
    return placeholder
  }

  public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
    if isTouchInsideInteractiveControl(touch) {
      return false
    }
    if blocksDragFromNestedScrollViews && isTouchInsideNestedScrollView(touch) {
      return false
    }
    return true
  }

  public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
    false
  }
}

private final class SnapshotDragPlaceholderView: UIView {
  private let imageView = UIImageView()
  private let tintView = UIView()

  init(image: UIImage) {
    super.init(frame: .zero)
    imageView.image = image
    setup()
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    setup()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    imageView.frame = bounds
    tintView.frame = bounds
  }

  func configure(cornerRadius: CGFloat) {
    layer.cornerRadius = cornerRadius
    if #available(iOS 13.0, *) {
      layer.cornerCurve = .continuous
    }
    setNeedsLayout()
  }

  private func setup() {
    clipsToBounds = true
    isUserInteractionEnabled = false
    alpha = 0.25

    imageView.contentMode = .scaleToFill
    addSubview(imageView)

    if #available(iOS 13.0, *) {
      tintView.backgroundColor = UIColor.secondarySystemBackground.withAlphaComponent(0.22)
    } else {
      tintView.backgroundColor = UIColor(white: 1, alpha: 0.18)
    }
    addSubview(tintView)
  }
}

private final class DefaultDragPlaceholderView: UIView {
  private let borderLayer = CAShapeLayer()

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    setupDefaultStyle()
  }

  override init(frame: CGRect) {
    super.init(frame: frame)
    setupDefaultStyle()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    borderLayer.frame = bounds
    let pathBounds = bounds.insetBy(dx: 0.5, dy: 0.5)
    let path = UIBezierPath(roundedRect: pathBounds, cornerRadius: max(0, layer.cornerRadius - 0.5))
    borderLayer.path = path.cgPath
  }

  func configure(cornerRadius: CGFloat) {
    layer.cornerRadius = cornerRadius
    if #available(iOS 13.0, *) {
      layer.cornerCurve = .continuous
    }
    setNeedsLayout()
  }

  private func setupDefaultStyle() {
    clipsToBounds = true

    if #available(iOS 13.0, *) {
      backgroundColor = UIColor.tertiarySystemFill.withAlphaComponent(0.68)
      borderLayer.strokeColor = UIColor.separator.withAlphaComponent(0.58).cgColor
    } else {
      backgroundColor = UIColor(white: 0.88, alpha: 0.7)
      borderLayer.strokeColor = UIColor(white: 0.72, alpha: 0.7).cgColor
    }
    borderLayer.fillColor = UIColor.clear.cgColor
    borderLayer.lineWidth = 1
    layer.addSublayer(borderLayer)
  }
}
