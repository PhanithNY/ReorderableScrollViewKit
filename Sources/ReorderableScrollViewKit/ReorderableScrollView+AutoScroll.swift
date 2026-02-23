import UIKit

extension ReorderableScrollView {

  func updateAutoScrollVelocity(for locationInScrollContent: CGPoint) {
    guard let context = dragContext else {
      stopAutoScroll()
      return
    }

    let scrollableHeight = scrollView.contentSize.height - scrollView.bounds.height
    guard scrollableHeight > 0 else {
      stopAutoScroll()
      return
    }

    let visibleTouchY = locationInScrollContent.y - scrollView.contentOffset.y
    let visibleSnapshotFrame = context.snapshotView.frame.offsetBy(dx: 0, dy: -scrollView.contentOffset.y)
    let controller = ReorderAutoScrollController(config: config)
    let rawVelocity = controller.velocity(
      visibleTouchY: visibleTouchY,
      visibleSnapshotMinY: visibleSnapshotFrame.minY,
      visibleSnapshotMaxY: visibleSnapshotFrame.maxY,
      visibleHeight: scrollView.bounds.height,
      draggedItemHeight: context.snapshotView.bounds.height
    )
    let direction = rawVelocity == 0 ? 0 : (rawVelocity > 0 ? 1 : -1)
    let timestamp = CACurrentMediaTime()
    let isActivated = autoScrollActivationGate.shouldActivate(direction: direction, at: timestamp)
    let velocity = isActivated ? rawVelocity : 0

    autoScrollVelocityY = velocity

    if abs(velocity) > 0.1 {
      startAutoScrollIfNeeded()
    } else {
      stopAutoScroll()
    }
  }

  func startAutoScrollIfNeeded() {
    guard autoScrollDisplayLink == nil else { return }

    lastAutoScrollTimestamp = 0
    let link = CADisplayLink(target: self, selector: #selector(handleAutoScrollTick(_:)))
    link.add(to: .main, forMode: .common)
    autoScrollDisplayLink = link
  }

  func scaledAutoScrollSpeed(progress: CGFloat) -> CGFloat {
    ReorderAutoScrollController(config: config).scaledSpeed(progress: progress)
  }

  func stopAutoScroll() {
    autoScrollDisplayLink?.invalidate()
    autoScrollDisplayLink = nil
    autoScrollVelocityY = 0
    lastAutoScrollTimestamp = 0
    autoScrollActivationGate.reset()
  }

  @objc
  func handleAutoScrollTick(_ link: CADisplayLink) {
    guard dragContext != nil else {
      stopAutoScroll()
      return
    }

    latestTouchLocationInScrollView = longPressGestureRecognizer.location(in: scrollView)
    updateAutoScrollVelocity(for: latestTouchLocationInScrollView)

    guard autoScrollVelocityY != 0 else {
      stopAutoScroll()
      return
    }

    let deltaTime: CGFloat
    if lastAutoScrollTimestamp == 0 {
      deltaTime = CGFloat(link.duration)
    } else {
      deltaTime = CGFloat(link.timestamp - lastAutoScrollTimestamp)
    }
    lastAutoScrollTimestamp = link.timestamp

    guard deltaTime > 0 else { return }

    let minOffsetY = -scrollView.adjustedContentInset.top
    let maxOffsetY = max(
      minOffsetY,
      scrollView.contentSize.height - scrollView.bounds.height + scrollView.adjustedContentInset.bottom
    )

    let currentOffsetY = scrollView.contentOffset.y
    let proposedOffsetY = currentOffsetY + autoScrollVelocityY * deltaTime
    let clampedOffsetY = min(maxOffsetY, max(minOffsetY, proposedOffsetY))

    let reachedTopBoundary = clampedOffsetY <= minOffsetY && autoScrollVelocityY < 0
    let reachedBottomBoundary = clampedOffsetY >= maxOffsetY && autoScrollVelocityY > 0
    if reachedTopBoundary || reachedBottomBoundary {
      stopAutoScroll()
      return
    }

    scrollView.contentOffset.y = clampedOffsetY

    continueDrag(at: latestTouchLocationInScrollView, shouldUpdateAutoScrollVelocity: false)
  }
}
