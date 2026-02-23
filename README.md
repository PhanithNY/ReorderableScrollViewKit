# ReorderableScrollViewKit

`ReorderableScrollViewKit` is a UIKit component for reordering variable-height item views inside a vertical `UIScrollView`.

## Features

- Long-press lift + drag reorder with snapshot animation
- Direction-aware reverse-swap cooldown (reduces boundary flapping)
- Edge auto-scroll with hold activation and tuned velocity curve
- Dynamic height measurement + targeted cache invalidation
- Drag-handle mode and move-eligibility routing (UIKit-like move control)
- Transaction modes (`live` and `commitOnDrop`)
- Rich move lifecycle callbacks (closure + delegate)
- VoiceOver reorder actions (`Move Up` / `Move Down`)
- Keyboard reorder commands (`Option + Up/Down`)
- Reduce Motion adaptation for lift/drop/layout animations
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

This repository includes a UIKit example app wired to the local package:

- `Examples/ReorderableUIScrollViewExample/ReorderableUIScrollView.xcodeproj`

From the package root:

```bash
open Examples/ReorderableUIScrollViewExample/ReorderableUIScrollView.xcodeproj
```

## Quick Start

```swift
import UIKit
import ReorderableScrollViewKit

final class DemoViewController: UIViewController, ReorderableScrollViewDelegate {
  private let reorderView = ReorderableScrollView()
  private var models = ["One", "Two", "Three", "Four"]

  override func viewDidLoad() {
    super.viewDidLoad()

    view.addSubview(reorderView)
    reorderView.frame = view.bounds
    reorderView.autoresizingMask = [.flexibleWidth, .flexibleHeight]

    reorderView.delegate = self
    reorderView.transactionMode = .commitOnDrop
    reorderView.lockedItemIndexes = [0] // Optional pinned item

    reorderView.targetIndexForMove = { source, proposed in
      // Example: keep index 0 as a hard no-drop zone
      if proposed == 0 { return source }
      return proposed
    }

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
- `edgeAutoScrollActivationDelay`
- `minimumAutoScrollSpeed`
- `maxAutoScrollSpeed`
- `autoScrollSizeTuning`
- `liftScale`
- `liftShadowOpacity`
- `liftShadowRadius`
- `placeholderOpacity`
- `placeholderScale`
- `animationDuration`
- `minimumPressDuration`
- `reverseSwapCooldown`
- `stepHapticThrottle`
- `isHapticsEnabled`
- `respectsReduceMotion`
- `includeSafeAreaInsets`

Example:

```swift
reorderView.config = .init(
  contentInsets: .init(top: 12, left: 16, bottom: 24, right: 16),
  itemSpacing: 10,
  edgeAutoScrollZone: 100,
  edgeAutoScrollActivationDelay: 0.08,
  reverseSwapCooldown: 0.08,
  stepHapticThrottle: 0.05
)
```

## Move Semantics

`transactionMode` controls when commits are emitted:

- `.live`: emits commit updates while item swaps during drag
- `.commitOnDrop` (default): emits a single commit when drop succeeds

Useful move routing hooks:

- `canMoveItemAtIndex`: blocks move source/target for specific indexes
- `targetIndexForMove`: redirects proposed target index
- `lockedItemIndexes`: fixed slots (pinned rows)

Drag start control:

- `canStartDraggingItem`: custom per-row drag-start policy
- `dragHandleViewProvider`: requires long-press to start from a handle subview

## Lifecycle Callbacks

Closure hooks:

- `onWillBeginMove`
- `onDidUpdateMoveTarget`
- `onDidCancelMove`
- `onDidFinishMove`
- `onMove`
- `onDragIndexChanged`

Delegate hooks:

- `willBeginMoveFrom`
- `didUpdateMoveTargetFrom:to:`
- `didCancelMoveFrom`
- `didFinishMoveFrom:to:cancelled:`
- `didBeginDraggingItemAt`
- `dragDidUpdateCurrentIndex`
- `didCommitMoveFrom:to:`
- `didEndDraggingFrom:to:cancelled:`

## Accessibility and Keyboard

- VoiceOver actions are attached to each row when possible (`Move Up` / `Move Down`).
- Keyboard reorder supports `Option + Up` and `Option + Down`.
- Use `beginKeyboardReordering(at:)` and `endKeyboardReordering()` for focus control.

## Public API

- `setItems(_ views: [UIView])`
- `orderedItemViews() -> [UIView]`
- `reloadLayout(reason:)`
- `recalcHeightsIfNeeded(reason:)`
- `invalidateHeightCache()`
- `invalidateHeightCache(at:)`
- `isReorderingEnabled`
- `transactionMode`
- `keyboardSelectedIndex`
- `lockedItemIndexes`
- `canStartDraggingItem`
- `dragHandleViewProvider`
- `canMoveItemAtIndex`
- `targetIndexForMove`
- `onWillBeginMove`
- `onDidUpdateMoveTarget`
- `onDidCancelMove`
- `onDidFinishMove`
- `onMove`
- `onDragIndexChanged`
- `delegate: ReorderableScrollViewDelegate?`

## Notes

- Pass unique `UIView` instances to `setItems(_:)`.
- Keep row internals Auto Layout-based for accurate dynamic heights.
- If content changes, call `reloadLayout(reason: .explicitRefresh)`.
- For complex cells with controls, pair `canStartDraggingItem` with `dragHandleViewProvider`.
