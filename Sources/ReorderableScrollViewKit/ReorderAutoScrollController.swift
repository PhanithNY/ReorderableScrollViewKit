import UIKit

struct ReorderAutoScrollController {
  let edgeAutoScrollZone: CGFloat
  let minimumAutoScrollSpeed: CGFloat
  let maxAutoScrollSpeed: CGFloat
  let autoScrollSizeTuning: CGFloat

  init(config: ReorderableScrollView.Config) {
    edgeAutoScrollZone = config.edgeAutoScrollZone
    minimumAutoScrollSpeed = config.minimumAutoScrollSpeed
    maxAutoScrollSpeed = config.maxAutoScrollSpeed
    autoScrollSizeTuning = config.autoScrollSizeTuning
  }

  func velocity(
    visibleTouchY: CGFloat,
    visibleSnapshotMinY: CGFloat,
    visibleSnapshotMaxY: CGFloat,
    visibleHeight: CGFloat,
    draggedItemHeight: CGFloat
  ) -> CGFloat {
    let zone = max(20, edgeAutoScrollZone)
    let bottomZoneStart = visibleHeight - zone

    let topProbeY = min(visibleTouchY, visibleSnapshotMinY)
    let bottomProbeY = max(visibleTouchY, visibleSnapshotMaxY)

    if topProbeY < zone {
      let progress = min(1, (zone - topProbeY) / zone)
      let rawSpeed = scaledSpeed(progress: progress)
      return -tunedSpeed(rawSpeed, draggedItemHeight: draggedItemHeight, visibleHeight: visibleHeight)
    }

    if bottomProbeY > bottomZoneStart {
      let progress = min(1, (bottomProbeY - bottomZoneStart) / zone)
      let rawSpeed = scaledSpeed(progress: progress)
      return tunedSpeed(rawSpeed, draggedItemHeight: draggedItemHeight, visibleHeight: visibleHeight)
    }

    return 0
  }

  func scaledSpeed(progress: CGFloat) -> CGFloat {
    guard progress > 0 else { return 0 }

    let clamped = min(1, max(0, progress))
    let deadZone: CGFloat = 0.06
    guard clamped > deadZone else { return 0 }

    let normalized = (clamped - deadZone) / (1 - deadZone)
    let curved = normalized * normalized

    let maxSpeed = max(0, maxAutoScrollSpeed)
    let minSpeed = max(0, min(minimumAutoScrollSpeed, maxSpeed))
    let speedRange = max(0, maxSpeed - minSpeed)

    let floorComponent = minSpeed * normalized
    return floorComponent + speedRange * curved
  }

  func tunedSpeed(_ rawSpeed: CGFloat, draggedItemHeight: CGFloat, visibleHeight: CGFloat) -> CGFloat {
    guard rawSpeed > 0 else { return 0 }

    let tuning = max(0, min(0.8, autoScrollSizeTuning))
    guard tuning > 0 else { return rawSpeed }

    let baseHeight = max(44, visibleHeight * 0.14)
    let itemRatio = max(0.6, min(1.6, draggedItemHeight / baseHeight))
    let viewportRatio = max(0.85, min(1.25, visibleHeight / 700))

    let itemContribution = tuning * (itemRatio - 1)
    let viewportContribution = tuning * 0.5 * (viewportRatio - 1)
    let scale = max(0.6, min(1.6, 1 + itemContribution + viewportContribution))
    return rawSpeed * scale
  }
}
