import UIKit

enum ReorderGestureArbiter {

  static func shouldBlockReorderForNestedHorizontalScroll(
    touchedView: UIView?,
    parentScrollView: UIScrollView
  ) -> Bool {
    var candidate = touchedView
    while let view = candidate, view !== parentScrollView {
      if let nestedScrollView = view as? UIScrollView, nestedScrollView !== parentScrollView {
        guard nestedScrollView.isScrollEnabled else {
          candidate = view.superview
          continue
        }

        let canScrollHorizontally =
          nestedScrollView.alwaysBounceHorizontal ||
          nestedScrollView.contentSize.width > nestedScrollView.bounds.width + 1

        let canScrollVertically =
          nestedScrollView.alwaysBounceVertical ||
          nestedScrollView.contentSize.height > nestedScrollView.bounds.height + 1

        if canScrollHorizontally && !canScrollVertically {
          return true
        }
      }

      candidate = view.superview
    }

    return false
  }
}
