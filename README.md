# ReorderableScrollViewKit

`ReorderableScrollViewKit` is a UIKit micro framework for reordering variable-height views inside a vertical `UIScrollView`.

## Features

- Long-press drag reorder with lifted snapshot animation
- Edge auto-scroll while dragging (up/down)
- Dynamic item heights via Auto Layout measurement + height caching
- Frame-based parent layout for smooth reordering performance
- Delegate and closure callbacks for reorder events
- iOS 12+

## Installation (Swift Package Manager)

In Xcode, add a local package dependency and choose this folder:

`/path/to/ReorderableScrollViewKit`

Then import:

```swift
import ReorderableScrollViewKit
```

## Basic Usage

```swift
import UIKit
import ReorderableScrollViewKit

final class DemoController: UIViewController, ReorderableScrollViewDelegate {
  private let reorderView = ReorderableScrollView()
  private var models: [String] = []

  override func viewDidLoad() {
    super.viewDidLoad()

    reorderView.delegate = self
    reorderView.onMove = { [weak self] from, to in
      guard let self else { return }
      let item = models.remove(at: from)
      models.insert(item, at: to)
    }

    let views: [UIView] = models.map { title in
      let label = UILabel()
      label.numberOfLines = 0
      label.text = title
      return label
    }

    reorderView.setItems(views)
  }

  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, didCommitMoveFrom fromIndex: Int, to toIndex: Int) {
    print("Committed move: \(fromIndex) -> \(toIndex)")
  }
}
```

## Public API

- `ReorderableScrollView.Config`
- `ReorderableScrollViewDelegate`
- `setItems(_:)`
- `orderedItemViews()`
- `recalcHeightsIfNeeded(reason:)`
- `reloadLayout(reason:)`
- `invalidateHeightCache()`
- `onMove`, `onDragIndexChanged`
- `canStartDraggingItem`
- `lockedItemIndexes` (e.g. `[0]` to pin the first row)

## Production Notes

- Parent layout is frame-based; keep item internals Auto Layout based.
- After content mutation (text/image changes), call `reloadLayout(reason: .explicitRefresh)`.
- Use unique `UIView` instances in `setItems(_:)`.
- For complex interactive item content, use `canStartDraggingItem` to gate drag starts.
- To keep a header row fixed, set `lockedItemIndexes = [0]`.
