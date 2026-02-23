# ReorderableScrollViewKit

`ReorderableScrollViewKit` is a UIKit component for reordering variable-height item views inside a vertical `UIScrollView`.

## Features

- Long-press drag reordering with lifted snapshot animation
- Edge auto-scroll while dragging
- Dynamic height measurement with Auto Layout and caching
- Smooth frame-based parent layout
- Delegate and closure callbacks for reorder lifecycle events
- Lockable rows (for pinned header/footer behavior)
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
    reorderView.lockedItemIndexes = [0] // Optional: keep first item fixed

    reorderView.onMove = { [weak self] from, to in
      guard let self else { return }
      let moved = models.remove(at: from)
      models.insert(moved, at: to)
    }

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
    print("Committed move: \(fromIndex) -> \(toIndex)")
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
- `isReorderingEnabled`
- `lockedItemIndexes`
- `blocksDragFromNestedScrollViews`
- `canStartDraggingItem`
- `onMove`
- `onDragIndexChanged`
- `delegate: ReorderableScrollViewDelegate?`

`ReorderableScrollViewDelegate` callbacks:

- `didBeginDraggingItemAt`
- `dragDidUpdateCurrentIndex`
- `didCommitMoveFrom:to:`
- `didEndDraggingFrom:to:cancelled:`

## Notes

- Pass unique `UIView` instances to `setItems(_:)`.
- Keep item internals Auto Layout-based for accurate dynamic heights.
- If content changes after initial render, call `reloadLayout(reason: .explicitRefresh)`.
- `onDragIndexChanged` is emitted once at drag start and then on index transitions.
- For rows with controls (buttons/sliders), use `canStartDraggingItem` to limit drag start.
- Disable `blocksDragFromNestedScrollViews` if you intentionally want drag initiation from nested `UIScrollView` content.
