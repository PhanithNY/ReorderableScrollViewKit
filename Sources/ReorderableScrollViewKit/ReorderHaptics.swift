import UIKit

final class ReorderHaptics {
  private let liftImpactFeedback = UIImpactFeedbackGenerator(style: .medium)
  private let stepSelectionFeedback = UISelectionFeedbackGenerator()
  private let dropImpactFeedback = UIImpactFeedbackGenerator(style: .light)

  func prepareIfNeeded(isEnabled: Bool) {
    guard isEnabled else { return }

    liftImpactFeedback.prepare()
    stepSelectionFeedback.prepare()
    dropImpactFeedback.prepare()
  }

  func triggerLiftIfNeeded(isEnabled: Bool) {
    guard isEnabled else { return }

    if #available(iOS 13.0, *) {
      liftImpactFeedback.impactOccurred(intensity: 0.92)
    } else {
      liftImpactFeedback.impactOccurred()
    }
    stepSelectionFeedback.prepare()
  }

  func triggerStepIfNeeded(isEnabled: Bool) {
    guard isEnabled else { return }

    stepSelectionFeedback.selectionChanged()
    stepSelectionFeedback.prepare()
  }

  func triggerDropIfNeeded(isEnabled: Bool, cancelled: Bool) {
    guard isEnabled else { return }

    if #available(iOS 13.0, *) {
      dropImpactFeedback.impactOccurred(intensity: cancelled ? 0.45 : 0.68)
    } else {
      dropImpactFeedback.impactOccurred()
    }
  }
}
