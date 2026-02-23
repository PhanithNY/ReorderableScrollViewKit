import UIKit

public protocol ReorderableScrollViewDelegate: AnyObject {
  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, willBeginMoveFrom fromIndex: Int)
  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, didUpdateMoveTargetFrom fromIndex: Int, to toIndex: Int)
  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, didCancelMoveFrom fromIndex: Int)
  func reorderableScrollView(
    _ reorderableScrollView: ReorderableScrollView,
    didFinishMoveFrom fromIndex: Int,
    to toIndex: Int,
    cancelled: Bool
  )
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
  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, willBeginMoveFrom fromIndex: Int) {}
  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, didUpdateMoveTargetFrom fromIndex: Int, to toIndex: Int) {}
  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, didCancelMoveFrom fromIndex: Int) {}
  func reorderableScrollView(
    _ reorderableScrollView: ReorderableScrollView,
    didFinishMoveFrom fromIndex: Int,
    to toIndex: Int,
    cancelled: Bool
  ) {}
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
