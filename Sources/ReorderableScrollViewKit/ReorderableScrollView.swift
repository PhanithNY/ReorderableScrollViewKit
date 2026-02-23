import UIKit

public final class ReorderableScrollView: UIView {

  public enum ReorderTransactionMode {
    case live
    case commitOnDrop
  }

  public struct Config {
    public var contentInsets: UIEdgeInsets
    public var itemSpacing: CGFloat
    public var edgeAutoScrollZone: CGFloat
    public var edgeAutoScrollActivationDelay: TimeInterval
    public var maxAutoScrollSpeed: CGFloat
    public var minimumAutoScrollSpeed: CGFloat
    public var autoScrollSizeTuning: CGFloat
    public var liftScale: CGFloat
    public var liftShadowOpacity: Float
    public var liftShadowRadius: CGFloat
    public var placeholderOpacity: CGFloat
    public var placeholderScale: CGFloat
    public var animationDuration: TimeInterval
    public var minimumPressDuration: TimeInterval
    public var reverseSwapCooldown: TimeInterval
    public var stepHapticThrottle: TimeInterval
    public var isHapticsEnabled: Bool
    public var respectsReduceMotion: Bool
    public var includeSafeAreaInsets: Bool

    public init(
      contentInsets: UIEdgeInsets = UIEdgeInsets(top: 16, left: 16, bottom: 16, right: 16),
      itemSpacing: CGFloat = 12,
      edgeAutoScrollZone: CGFloat = 96,
      edgeAutoScrollActivationDelay: TimeInterval = 0.06,
      maxAutoScrollSpeed: CGFloat = 920,
      minimumAutoScrollSpeed: CGFloat = 140,
      autoScrollSizeTuning: CGFloat = 0.22,
      liftScale: CGFloat = 1.03,
      liftShadowOpacity: Float = 0.22,
      liftShadowRadius: CGFloat = 14,
      placeholderOpacity: CGFloat = 0.18,
      placeholderScale: CGFloat = 0.985,
      animationDuration: TimeInterval = 0.22,
      minimumPressDuration: TimeInterval = 0.2,
      reverseSwapCooldown: TimeInterval = 0.08,
      stepHapticThrottle: TimeInterval = 0.045,
      isHapticsEnabled: Bool = true,
      respectsReduceMotion: Bool = true,
      includeSafeAreaInsets: Bool = false
    ) {
      self.contentInsets = contentInsets
      self.itemSpacing = itemSpacing
      self.edgeAutoScrollZone = edgeAutoScrollZone
      self.edgeAutoScrollActivationDelay = edgeAutoScrollActivationDelay
      self.maxAutoScrollSpeed = maxAutoScrollSpeed
      self.minimumAutoScrollSpeed = minimumAutoScrollSpeed
      self.autoScrollSizeTuning = autoScrollSizeTuning
      self.liftScale = liftScale
      self.liftShadowOpacity = liftShadowOpacity
      self.liftShadowRadius = liftShadowRadius
      self.placeholderOpacity = placeholderOpacity
      self.placeholderScale = placeholderScale
      self.animationDuration = animationDuration
      self.minimumPressDuration = minimumPressDuration
      self.reverseSwapCooldown = reverseSwapCooldown
      self.stepHapticThrottle = stepHapticThrottle
      self.isHapticsEnabled = isHapticsEnabled
      self.respectsReduceMotion = respectsReduceMotion
      self.includeSafeAreaInsets = includeSafeAreaInsets
    }

    public static let `default` = Config()
  }

  public enum LayoutReason {
    case initial
    case boundsChanged
    case afterDrop
    case explicitRefresh
  }

  public weak var delegate: ReorderableScrollViewDelegate?

  public var onMove: ((_ fromIndex: Int, _ toIndex: Int) -> Void)?
  public var onDragIndexChanged: ((_ currentIndex: Int) -> Void)?
  public var onWillBeginMove: ((_ fromIndex: Int) -> Void)?
  public var onDidUpdateMoveTarget: ((_ fromIndex: Int, _ toIndex: Int) -> Void)?
  public var onDidCancelMove: ((_ fromIndex: Int) -> Void)?
  public var onDidFinishMove: ((_ fromIndex: Int, _ toIndex: Int, _ cancelled: Bool) -> Void)?
  public var lockedItemIndexes: IndexSet = []

  /// Return false to block drag start for the touched item.
  public var canStartDraggingItem: ((_ itemView: UIView, _ index: Int) -> Bool)?
  /// Return a drag handle view inside itemView. If set, long-press must begin on this view.
  public var dragHandleViewProvider: ((_ itemView: UIView, _ index: Int) -> UIView?)?
  /// Return false to mark an index as non-movable (source and drop slot).
  public var canMoveItemAtIndex: ((_ index: Int, _ itemView: UIView) -> Bool)?
  /// Redirect proposed drop index, similar to UITableView/UICollectionView move target callbacks.
  public var targetIndexForMove: ((_ sourceIndex: Int, _ proposedIndex: Int) -> Int)?

  public var config: Config {
    didSet {
      applyConfig()
      needsHeightRecalculation = true
      setNeedsLayout()
    }
  }

  public var isReorderingEnabled: Bool {
    didSet {
      longPressGestureRecognizer.isEnabled = isReorderingEnabled
      if !isReorderingEnabled {
        endDrag(cancelled: true, animated: false)
      }
    }
  }

  public private(set) var scrollView = UIScrollView()
  public private(set) var contentView = UIView()
  public var transactionMode: ReorderTransactionMode = .commitOnDrop
  public var keyboardSelectedIndex: Int?

  var itemViews: [UIView] = []
  var cachedHeights: [CGFloat] = []
  var itemFrames: [CGRect] = []
  var lastAppliedItemFrames: [CGRect] = []
  var invalidatedHeightIndexes: IndexSet = []
  var needsHeightRecalculation = true
  var lastMeasuredItemWidth: CGFloat = 0
  var lastKnownBoundsSize: CGSize = .zero

  final class DragContext {
    let originalIndex: Int
    var currentIndex: Int
    let originalView: UIView
    let snapshotView: UIView
    let snapshotCenterX: CGFloat
    let touchOffsetToSnapshotCenterY: CGFloat
    var lastTouchSampleY: CGFloat = 0
    var lastTouchSampleTimestamp: CFTimeInterval = 0
    var estimatedVelocityY: CGFloat = 0

    init(
      originalIndex: Int,
      currentIndex: Int,
      originalView: UIView,
      snapshotView: UIView,
      snapshotCenterX: CGFloat,
      touchOffsetToSnapshotCenterY: CGFloat
    ) {
      self.originalIndex = originalIndex
      self.currentIndex = currentIndex
      self.originalView = originalView
      self.snapshotView = snapshotView
      self.snapshotCenterX = snapshotCenterX
      self.touchOffsetToSnapshotCenterY = touchOffsetToSnapshotCenterY
    }
  }

  var dragContext: DragContext?
  var longPressGestureRecognizer: UILongPressGestureRecognizer!
  var haptics = ReorderHaptics()
  var dragStateMachine = ReorderDragStateMachine()

  var autoScrollDisplayLink: CADisplayLink?
  var autoScrollVelocityY: CGFloat = 0
  var lastAutoScrollTimestamp: CFTimeInterval = 0
  var latestTouchLocationInScrollView: CGPoint = .zero
  var wasPanGestureEnabledBeforeDrag = true
  var reverseSwapCooldownGate = ReorderReverseSwapCooldownGate(cooldownDuration: Config.default.reverseSwapCooldown)
  var stepHapticThrottleGate = ReorderStepHapticThrottleGate(throttleDuration: Config.default.stepHapticThrottle)
  var autoScrollActivationGate = ReorderAutoScrollActivationGate(
    activationDelay: Config.default.edgeAutoScrollActivationDelay
  )
  var accessibilityMoveActionMap: [ObjectIdentifier: (sourceIndex: Int, destinationIndex: Int)] = [:]

  var dragPhase: ReorderDragStateMachine.Phase {
    dragStateMachine.phase
  }

  public override init(frame: CGRect) {
    self.config = .default
    self.isReorderingEnabled = true
    super.init(frame: frame)
    setupViewHierarchy()
  }

  public required init?(coder: NSCoder) {
    self.config = .default
    self.isReorderingEnabled = true
    super.init(coder: coder)
    setupViewHierarchy()
  }

  deinit {
    autoScrollDisplayLink?.invalidate()
    autoScrollDisplayLink = nil
  }

  public override func safeAreaInsetsDidChange() {
    super.safeAreaInsetsDidChange()
    guard config.includeSafeAreaInsets else { return }

    needsHeightRecalculation = true
    setNeedsLayout()
  }

  public override func layoutSubviews() {
    super.layoutSubviews()

    let sizeChanged =
      abs(lastKnownBoundsSize.width - bounds.width) > 0.5 ||
      abs(lastKnownBoundsSize.height - bounds.height) > 0.5

    if sizeChanged {
      recalcHeightsIfNeeded(reason: .boundsChanged)
      if dragContext != nil {
        continueDrag(at: latestTouchLocationInScrollView, shouldUpdateAutoScrollVelocity: false)
      }
      lastKnownBoundsSize = bounds.size
      return
    }

    layoutItemViewsIfNeeded(animated: false)
  }

  public override var canBecomeFirstResponder: Bool {
    true
  }

  public override var keyCommands: [UIKeyCommand]? {
    guard isReorderingEnabled else { return nil }

    let moveUp = UIKeyCommand(
      input: UIKeyCommand.inputUpArrow,
      modifierFlags: [.alternate],
      action: #selector(handleKeyboardMoveUp),
      discoverabilityTitle: "Move Item Up"
    )
    let moveDown = UIKeyCommand(
      input: UIKeyCommand.inputDownArrow,
      modifierFlags: [.alternate],
      action: #selector(handleKeyboardMoveDown),
      discoverabilityTitle: "Move Item Down"
    )

    return [moveUp, moveDown]
  }

  /// Replaces all item views in visual order.
  /// - Important: Views must be unique instances.
  public func setItems(_ views: [UIView]) {
    let identifiers = views.map(ObjectIdentifier.init)
    precondition(Set(identifiers).count == views.count, "ReorderableScrollView requires unique view instances.")

    endDrag(cancelled: true, animated: false)

    itemViews.forEach { $0.removeFromSuperview() }
    itemViews = views

    for view in itemViews {
      view.translatesAutoresizingMaskIntoConstraints = true
      contentView.addSubview(view)
    }

    synchronizeSubviewOrder()
    needsHeightRecalculation = true
    lastAppliedItemFrames = []
    invalidatedHeightIndexes = []
    recalcHeightsIfNeeded(reason: .initial)
    refreshAccessibilityReorderActions()
  }

  /// Returns item views in current visual order.
  public func orderedItemViews() -> [UIView] {
    itemViews
  }

  public func reloadLayout(reason: LayoutReason = .explicitRefresh) {
    recalcHeightsIfNeeded(reason: reason)
    refreshAccessibilityReorderActions()
  }

  public func beginKeyboardReordering(at index: Int? = nil) {
    keyboardSelectedIndex = index
    _ = becomeFirstResponder()
  }

  public func endKeyboardReordering() {
    _ = resignFirstResponder()
  }

  public func isItemIndexLocked(_ index: Int) -> Bool {
    lockedItemIndexes.contains(index)
  }

  public func canMoveItem(at index: Int) -> Bool {
    guard itemViews.indices.contains(index) else { return false }
    guard isItemIndexLocked(index) == false else { return false }

    if let canMoveItemAtIndex {
      return canMoveItemAtIndex(index, itemViews[index])
    }
    return true
  }

  func shouldRevertVisualOrderOnCancel() -> Bool {
    transactionMode == .commitOnDrop
  }

  func shouldEmitSwapCommitDuringDrag() -> Bool {
    transactionMode == .live
  }

  func shouldEmitFinalCommitOnDrop(cancelled: Bool, fromIndex: Int, toIndex: Int) -> Bool {
    guard transactionMode == .commitOnDrop else { return false }
    guard cancelled == false else { return false }
    return fromIndex != toIndex
  }

  func resolvedReorderTargetIndex(proposedIndex: Int, currentIndex: Int) -> Int {
    let sourceIndex = dragContext?.originalIndex ?? currentIndex
    return resolvedReorderTargetIndex(
      sourceIndex: sourceIndex,
      proposedIndex: proposedIndex,
      currentIndex: currentIndex
    )
  }

  func resolvedReorderTargetIndex(sourceIndex: Int, proposedIndex: Int, currentIndex: Int) -> Int {
    guard !itemViews.isEmpty else { return currentIndex }

    let clampedProposedIndex = min(max(0, proposedIndex), itemViews.count - 1)
    let redirectedIndex = targetIndexForMove?(sourceIndex, clampedProposedIndex) ?? clampedProposedIndex
    let clampedRedirectedIndex = min(max(0, redirectedIndex), itemViews.count - 1)

    return resolvedReorderTargetIndexForMovableSlots(
      proposedIndex: clampedRedirectedIndex,
      currentIndex: currentIndex
    )
  }

  private func resolvedReorderTargetIndexForMovableSlots(proposedIndex: Int, currentIndex: Int) -> Int {
    guard itemViews.indices.contains(proposedIndex) else { return currentIndex }
    guard canMoveItem(at: proposedIndex) else {
      guard proposedIndex != currentIndex else { return currentIndex }

      if proposedIndex < currentIndex {
        var candidate = proposedIndex + 1
        while candidate < itemViews.count {
          if canMoveItem(at: candidate) {
            return candidate
          }
          candidate += 1
        }
      } else {
        var candidate = proposedIndex - 1
        while candidate >= 0 {
          if canMoveItem(at: candidate) {
            return candidate
          }
          candidate -= 1
        }
      }

      return currentIndex
    }

    return proposedIndex
  }

  func refreshAccessibilityReorderActions() {
    accessibilityMoveActionMap.removeAll(keepingCapacity: true)

    for index in itemViews.indices {
      let itemView = itemViews[index]
      var actions: [UIAccessibilityCustomAction] = []

      let upTarget = resolvedReorderTargetIndex(
        sourceIndex: index,
        proposedIndex: max(0, index - 1),
        currentIndex: index
      )
      if upTarget != index {
        let action = UIAccessibilityCustomAction(
          name: "Move Up",
          target: self,
          selector: #selector(handleAccessibilityMoveAction(_:))
        )
        accessibilityMoveActionMap[ObjectIdentifier(action)] = (sourceIndex: index, destinationIndex: upTarget)
        actions.append(action)
      }

      let downTarget = resolvedReorderTargetIndex(
        sourceIndex: index,
        proposedIndex: min(itemViews.count - 1, index + 1),
        currentIndex: index
      )
      if downTarget != index {
        let action = UIAccessibilityCustomAction(
          name: "Move Down",
          target: self,
          selector: #selector(handleAccessibilityMoveAction(_:))
        )
        accessibilityMoveActionMap[ObjectIdentifier(action)] = (sourceIndex: index, destinationIndex: downTarget)
        actions.append(action)
      }

      itemView.accessibilityCustomActions = actions.isEmpty ? nil : actions
    }
  }

  @objc
  func handleAccessibilityMoveAction(_ action: UIAccessibilityCustomAction) -> Bool {
    guard let route = accessibilityMoveActionMap[ObjectIdentifier(action)] else { return false }
    return performProgrammaticMove(from: route.sourceIndex, to: route.destinationIndex, emitLifecycleEvents: true)
  }

  @objc
  func handleKeyboardMoveUp() {
    guard let sourceIndex = resolvedKeyboardSourceIndex() else { return }
    let destination = resolvedReorderTargetIndex(
      sourceIndex: sourceIndex,
      proposedIndex: max(0, sourceIndex - 1),
      currentIndex: sourceIndex
    )
    if performProgrammaticMove(from: sourceIndex, to: destination, emitLifecycleEvents: true) {
      keyboardSelectedIndex = destination
    }
  }

  @objc
  func handleKeyboardMoveDown() {
    guard let sourceIndex = resolvedKeyboardSourceIndex() else { return }
    let destination = resolvedReorderTargetIndex(
      sourceIndex: sourceIndex,
      proposedIndex: min(itemViews.count - 1, sourceIndex + 1),
      currentIndex: sourceIndex
    )
    if performProgrammaticMove(from: sourceIndex, to: destination, emitLifecycleEvents: true) {
      keyboardSelectedIndex = destination
    }
  }

  func resolvedKeyboardSourceIndex() -> Int? {
    if let keyboardSelectedIndex, canMoveItem(at: keyboardSelectedIndex) {
      return keyboardSelectedIndex
    }
    return itemViews.indices.first(where: { canMoveItem(at: $0) })
  }

  @discardableResult
  func performProgrammaticMove(
    from sourceIndex: Int,
    to proposedDestinationIndex: Int,
    emitLifecycleEvents: Bool
  ) -> Bool {
    guard canMoveItem(at: sourceIndex) else { return false }

    let destinationIndex = resolvedReorderTargetIndex(
      sourceIndex: sourceIndex,
      proposedIndex: proposedDestinationIndex,
      currentIndex: sourceIndex
    )
    guard destinationIndex != sourceIndex else { return false }

    if emitLifecycleEvents {
      onWillBeginMove?(sourceIndex)
      delegate?.reorderableScrollView(self, willBeginMoveFrom: sourceIndex)
    }

    guard moveElement(&itemViews, from: sourceIndex, to: destinationIndex) else { return false }
    _ = moveElement(&cachedHeights, from: sourceIndex, to: destinationIndex)

    synchronizeSubviewOrder()
    layoutItemViewsIfNeeded(animated: true)

    triggerStepFeedbackIfNeeded()
    onDidUpdateMoveTarget?(sourceIndex, destinationIndex)
    delegate?.reorderableScrollView(self, didUpdateMoveTargetFrom: sourceIndex, to: destinationIndex)

    onMove?(sourceIndex, destinationIndex)
    delegate?.reorderableScrollView(self, didCommitMoveFrom: sourceIndex, to: destinationIndex)
    onDidFinishMove?(sourceIndex, destinationIndex, false)
    delegate?.reorderableScrollView(self, didFinishMoveFrom: sourceIndex, to: destinationIndex, cancelled: false)

    refreshAccessibilityReorderActions()
    return true
  }

  func applyPlaceholderAppearance(to view: UIView) {
    view.alpha = config.placeholderOpacity
    view.transform = CGAffineTransform(scaleX: config.placeholderScale, y: config.placeholderScale)
  }

  func resetPlaceholderAppearance(for view: UIView) {
    view.alpha = 1
    view.transform = .identity
  }

  private func setupViewHierarchy() {
    backgroundColor = .clear

    scrollView.alwaysBounceVertical = true
    scrollView.alwaysBounceHorizontal = false
    scrollView.showsHorizontalScrollIndicator = false
    scrollView.keyboardDismissMode = .interactive
    scrollView.delaysContentTouches = false
    scrollView.translatesAutoresizingMaskIntoConstraints = false

    addSubview(scrollView)
    scrollView.addSubview(contentView)

    NSLayoutConstraint.activate([
      scrollView.topAnchor.constraint(equalTo: topAnchor),
      scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
      scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
      scrollView.bottomAnchor.constraint(equalTo: bottomAnchor)
    ])

    longPressGestureRecognizer = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPressGesture(_:)))
    longPressGestureRecognizer.delegate = self
    longPressGestureRecognizer.cancelsTouchesInView = false
    scrollView.addGestureRecognizer(longPressGestureRecognizer)

    applyConfig()
  }

  func applyConfig() {
    longPressGestureRecognizer?.minimumPressDuration = max(0.05, config.minimumPressDuration)
    reverseSwapCooldownGate.cooldownDuration = max(0, config.reverseSwapCooldown)
    stepHapticThrottleGate.throttleDuration = max(0, config.stepHapticThrottle)
    autoScrollActivationGate.activationDelay = max(0, config.edgeAutoScrollActivationDelay)
  }

  func prepareFeedbackIfNeeded() {
    haptics.prepareIfNeeded(isEnabled: config.isHapticsEnabled)
  }

  func triggerLiftFeedbackIfNeeded() {
    haptics.triggerLiftIfNeeded(isEnabled: config.isHapticsEnabled)
  }

  func triggerStepFeedbackIfNeeded() {
    haptics.triggerStepIfNeeded(isEnabled: config.isHapticsEnabled)
  }

  func triggerDropFeedbackIfNeeded(cancelled: Bool) {
    haptics.triggerDropIfNeeded(isEnabled: config.isHapticsEnabled, cancelled: cancelled)
  }

  func isReduceMotionActive() -> Bool {
    guard config.respectsReduceMotion else { return false }
    return UIAccessibility.isReduceMotionEnabled
  }

  func resolvedLiftScale() -> CGFloat {
    guard isReduceMotionActive() else { return config.liftScale }
    return min(1.01, config.liftScale)
  }

  func resolvedAnimationDuration(_ base: TimeInterval, minimum: TimeInterval = 0.08) -> TimeInterval {
    guard isReduceMotionActive() else { return base }
    return max(minimum, min(base, 0.12))
  }

  func resolvedContentInsets() -> UIEdgeInsets {
    guard config.includeSafeAreaInsets else { return config.contentInsets }

    var resolved = config.contentInsets
    resolved.top += safeAreaInsets.top
    resolved.bottom += safeAreaInsets.bottom
    return resolved
  }

  func synchronizeSubviewOrder() {
    for view in itemViews {
      contentView.bringSubviewToFront(view)
    }
  }

  func isTouchInsideInteractiveControl(_ touch: UITouch) -> Bool {
    var currentView: UIView? = touch.view
    while let view = currentView {
      if view is UIControl {
        return true
      }
      currentView = view.superview
    }
    return false
  }

  func isTouchInsideDragHandle(_ touch: UITouch) -> Bool {
    guard let dragHandleViewProvider else { return false }

    let locationInScrollView = touch.location(in: scrollView)
    let pointInContent = scrollView.convert(locationInScrollView, to: contentView)
    guard let index = indexForItem(at: pointInContent), itemViews.indices.contains(index) else { return false }

    let itemView = itemViews[index]
    guard let handleView = dragHandleViewProvider(itemView, index) else { return false }
    guard handleView.isDescendant(of: itemView) else { return false }

    let pointInHandle = scrollView.convert(locationInScrollView, to: handleView)
    return handleView.bounds.contains(pointInHandle)
  }

  func isTouchInNestedHorizontalScroll(_ touch: UITouch) -> Bool {
    ReorderGestureArbiter.shouldBlockReorderForNestedHorizontalScroll(
      touchedView: touch.view,
      parentScrollView: scrollView
    )
  }

  @discardableResult
  func moveElement<T>(_ array: inout [T], from source: Int, to destination: Int) -> Bool {
    guard source != destination else { return false }
    guard source >= 0, source < array.count, destination >= 0, destination < array.count else { return false }

    let value = array.remove(at: source)
    array.insert(value, at: destination)
    return true
  }
}
