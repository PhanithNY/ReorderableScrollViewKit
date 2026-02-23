import UIKit

@MainActor
public protocol ReorderableScrollViewDelegate: AnyObject {
  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, canMoveAtIndex index: Int) -> Bool
  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, canDropAtIndex index: Int) -> Bool
  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, placeholderViewForDragAt index: Int) -> UIView?
  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, didBeginDraggingItemAt index: Int)
  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, dragDidUpdateCurrentIndex index: Int)
  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, didCommitMoveFrom fromIndex: Int, to toIndex: Int)
  func reorderableScrollView(
    _ reorderableScrollView: ReorderableScrollView,
    didEndDraggingFrom fromIndex: Int,
    to toIndex: Int,
    cancelled: Bool
  )
}

public extension ReorderableScrollViewDelegate {
  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, canMoveAtIndex index: Int) -> Bool { true }
  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, canDropAtIndex index: Int) -> Bool { true }
  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, placeholderViewForDragAt index: Int) -> UIView? { nil }
  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, didBeginDraggingItemAt index: Int) {}
  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, dragDidUpdateCurrentIndex index: Int) {}
  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, didCommitMoveFrom fromIndex: Int, to toIndex: Int) {}
  func reorderableScrollView(
    _ reorderableScrollView: ReorderableScrollView,
    didEndDraggingFrom fromIndex: Int,
    to toIndex: Int,
    cancelled: Bool
  ) {}
}
