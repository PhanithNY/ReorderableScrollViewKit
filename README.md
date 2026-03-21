# ReorderableScrollViewKit

`ReorderableScrollViewKit` is a UIKit component for reordering variable-height item views inside a vertical `UIScrollView`.

## Features

- Long-press drag reordering with lifted snapshot animation
- Edge auto-scroll while dragging
- Dynamic height measurement with Auto Layout and caching
- Smooth frame-based parent layout
- Delegate callbacks for reorder lifecycle events
- Delegate-based move/drop rules for pinned rows and custom behavior
- Drop placeholder (default: muted static snapshot of the dragged item)
- iOS 12+

## Installation

### Swift Package Manager (Xcode)

1. In Xcode, open `File` > `Add Package Dependencies...`
2. Enter: `https://github.com/PhanithNY/ReorderableScrollViewKit.git`
3. Add product: `ReorderableScrollViewKit`

### Swift Package Manager (`Package.swift`)

```swift
dependencies: [
  .package(url: "https://github.com/PhanithNY/ReorderableScrollViewKit.git", branch: "main")
],
targets: [
  .target(
    name: "YourAppTarget",
    dependencies: ["ReorderableScrollViewKit"]
  )
]
```

Then import:

```swift
import ReorderableScrollViewKit
```

## Example App

This repository includes a full UIKit example app wired to the local package:

- `Examples/ReorderableUIScrollViewExample/ReorderableUIScrollView.xcodeproj`

From the package root, open it with:

```bash
open Examples/ReorderableUIScrollViewExample/ReorderableUIScrollView.xcodeproj
```

The app demonstrates:

- Long-list drag reordering
- Locked first row behavior
- Stretchy/pinned header interaction
- Mixed content (text rows + nested horizontal collection sections)

## Quick Start

```swift
import UIKit
import ReorderableScrollViewKit

final class DemoViewController: UIViewController, ReorderableScrollViewDelegate {
  private let reorderView = ReorderableScrollView()
  private var models = ["One", "Two", "Three"]

  override func viewDidLoad() {
    super.viewDidLoad()

    view.addSubview(reorderView)
    reorderView.frame = view.bounds
    reorderView.autoresizingMask = [.flexibleWidth, .flexibleHeight]

    reorderView.delegate = self

    reorderView.setItems(models.map(makeItemView(title:)))
  }

  private func makeItemView(title: String) -> UIView {
    let container = UIView()
    container.backgroundColor = .secondarySystemBackground
    container.layer.cornerRadius = 12

    let label = UILabel()
    label.numberOfLines = 0
    label.text = title
    label.translatesAutoresizingMaskIntoConstraints = false

    container.addSubview(label)
    NSLayoutConstraint.activate([
      label.topAnchor.constraint(equalTo: container.topAnchor, constant: 14),
      label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 14),
      label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -14),
      label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -14)
    ])

    return container
  }

  func reorderableScrollView(
    _ reorderableScrollView: ReorderableScrollView,
    didCommitMoveFrom fromIndex: Int,
    to toIndex: Int
  ) {
    let moved = models.remove(at: fromIndex)
    models.insert(moved, at: toIndex)
  }

  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, canMoveAtIndex index: Int) -> Bool {
    index != 0 // Optional: keep first item fixed
  }

  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, canDropAtIndex index: Int) -> Bool {
    index != 0
  }
}
```

## Configuration

Customize behavior through `ReorderableScrollView.Config`:

- `contentInsets`
- `itemSpacing`
- `edgeAutoScrollZone`
- `maxAutoScrollSpeed`
- `minimumAutoScrollSpeed`
- `liftScale`
- `liftShadowOpacity`
- `liftShadowRadius`
- `animationDuration`
- `minimumPressDuration`
- `isHapticsEnabled`
- `includeSafeAreaInsets`

Example:

```swift
reorderView.config = .init(
  contentInsets: .init(top: 12, left: 16, bottom: 24, right: 16),
  itemSpacing: 10,
  edgeAutoScrollZone: 100
)
```

## Public API

- `setItems(_ views: [UIView])`
- `orderedItemViews() -> [UIView]`
- `reloadLayout(reason:)`
- `recalcHeightsIfNeeded(reason:)`
- `invalidateHeightCache()`
- `canMoveAtIndex(_:)`
- `canDropAtIndex(_:)`
- `isReorderingEnabled`
- `blocksDragFromNestedScrollViews`
- `emitsContinuousDragIndexUpdates`
- `canStartDraggingItem`
- `delegate: ReorderableScrollViewDelegate?`

`ReorderableScrollViewDelegate` callbacks:

- `canMoveAtIndex`
- `canDropAtIndex`
- `placeholderViewForDragAt` (optional, return `nil` to use the default muted snapshot placeholder)
- `didBeginDraggingItemAt`
- `dragDidUpdateCurrentIndex`
- `didCommitMoveFrom:to:`
- `didEndDraggingFrom:to:cancelled:`

## Notes

- Pass unique `UIView` instances to `setItems(_:)`.
- Keep item internals Auto Layout-based for accurate dynamic heights.
- If content changes after initial render, call `reloadLayout(reason: .explicitRefresh)`.
- If `placeholderViewForDragAt` returns `nil`, the kit uses a muted static snapshot of the dragged item.
- Set `emitsContinuousDragIndexUpdates = false` when delegate index updates should fire only on index transitions.
- For rows with controls (buttons/sliders), use `canStartDraggingItem` to limit drag start.
- Disable `blocksDragFromNestedScrollViews` if you intentionally want drag initiation from nested `UIScrollView` content.
