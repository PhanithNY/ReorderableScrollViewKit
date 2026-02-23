import UIKit

@MainActor
public final class ReorderableScrollView: UIView {

  public struct Config {
    public var contentInsets: UIEdgeInsets
    public var itemSpacing: CGFloat
    public var edgeAutoScrollZone: CGFloat
    public var maxAutoScrollSpeed: CGFloat
    public var minimumAutoScrollSpeed: CGFloat
    public var liftScale: CGFloat
    public var liftShadowOpacity: Float
    public var liftShadowRadius: CGFloat
    public var animationDuration: TimeInterval
    public var minimumPressDuration: TimeInterval
    public var isHapticsEnabled: Bool
    public var includeSafeAreaInsets: Bool

    public init(
      contentInsets: UIEdgeInsets = UIEdgeInsets(top: 16, left: 16, bottom: 16, right: 16),
      itemSpacing: CGFloat = 12,
      edgeAutoScrollZone: CGFloat = 96,
      maxAutoScrollSpeed: CGFloat = 920,
      minimumAutoScrollSpeed: CGFloat = 140,
      liftScale: CGFloat = 1.03,
      liftShadowOpacity: Float = 0.22,
      liftShadowRadius: CGFloat = 14,
      animationDuration: TimeInterval = 0.22,
      minimumPressDuration: TimeInterval = 0.2,
      isHapticsEnabled: Bool = true,
      includeSafeAreaInsets: Bool = false
    ) {
      self.contentInsets = contentInsets
      self.itemSpacing = itemSpacing
      self.edgeAutoScrollZone = edgeAutoScrollZone
      self.maxAutoScrollSpeed = maxAutoScrollSpeed
      self.minimumAutoScrollSpeed = minimumAutoScrollSpeed
      self.liftScale = liftScale
      self.liftShadowOpacity = liftShadowOpacity
      self.liftShadowRadius = liftShadowRadius
      self.animationDuration = animationDuration
      self.minimumPressDuration = minimumPressDuration
      self.isHapticsEnabled = isHapticsEnabled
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

  /// When true, drag start is blocked for touches inside nested scroll views.
  public var blocksDragFromNestedScrollViews: Bool = true
  /// When true, delegate `dragDidUpdateCurrentIndex` is emitted on every drag tick.
  /// When false, the delegate callback is emitted only when the index changes.
  public var emitsContinuousDragIndexUpdates: Bool = true

  /// Return false to block drag start for the touched item.
  public var canStartDraggingItem: ((_ itemView: UIView, _ index: Int) -> Bool)?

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

  var itemViews: [UIView] = []
  var cachedHeights: [CGFloat] = []
  var itemFrames: [CGRect] = []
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
  var dragPlaceholderView: UIView?
  var longPressGestureRecognizer: UILongPressGestureRecognizer!
  var haptics = ReorderHaptics()
  var dragStateMachine = ReorderDragStateMachine()

  var autoScrollDisplayLink: CADisplayLink?
  var autoScrollVelocityY: CGFloat = 0
  var lastAutoScrollTimestamp: CFTimeInterval = 0
  var latestTouchLocationInScrollView: CGPoint = .zero
  var wasPanGestureEnabledBeforeDrag = true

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

    setNeedsLayout()
  }

  public override func layoutSubviews() {
    super.layoutSubviews()

    let widthChanged = abs(lastKnownBoundsSize.width - bounds.width) > 0.5
    let heightChanged = abs(lastKnownBoundsSize.height - bounds.height) > 0.5

    if widthChanged {
      recalcHeightsIfNeeded(reason: .boundsChanged)
      if dragContext != nil {
        continueDrag(at: latestTouchLocationInScrollView, shouldUpdateAutoScrollVelocity: false)
      }
      lastKnownBoundsSize = bounds.size
      return
    }

    if heightChanged {
      layoutItemViewsIfNeeded(animated: false)
      if dragContext != nil {
        continueDrag(at: latestTouchLocationInScrollView, shouldUpdateAutoScrollVelocity: false)
      }
      lastKnownBoundsSize = bounds.size
      return
    }

    recalcHeightsIfNeededInternal(reason: .boundsChanged)
    layoutItemViewsIfNeeded(animated: false)
  }

  /// Replaces all item views in visual order.
  /// - Important: Views must be unique instances.
  public func setItems(_ views: [UIView]) {
    let identifiers = views.map(ObjectIdentifier.init)
    guard Set(identifiers).count == views.count else {
      assertionFailure("ReorderableScrollView requires unique view instances.")
      return
    }

    endDrag(cancelled: true, animated: false)

    itemViews.forEach { $0.removeFromSuperview() }
    itemViews = views

    for view in itemViews {
      view.translatesAutoresizingMaskIntoConstraints = true
      contentView.addSubview(view)
    }

    synchronizeSubviewOrder()
    needsHeightRecalculation = true
    recalcHeightsIfNeeded(reason: .initial)
  }

  /// Returns item views in current visual order.
  public func orderedItemViews() -> [UIView] {
    itemViews
  }

  public func reloadLayout(reason: LayoutReason = .explicitRefresh) {
    recalcHeightsIfNeeded(reason: reason)
  }

  public func canMoveAtIndex(_ index: Int) -> Bool {
    guard itemViews.indices.contains(index) else { return false }
    return delegate?.reorderableScrollView(self, canMoveAtIndex: index) ?? true
  }

  public func canDropAtIndex(_ index: Int) -> Bool {
    guard itemViews.indices.contains(index) else { return false }
    return delegate?.reorderableScrollView(self, canDropAtIndex: index) ?? true
  }

  func resolvedReorderTargetIndex(proposedIndex: Int, currentIndex: Int) -> Int {
    guard itemViews.indices.contains(proposedIndex) else { return currentIndex }
    guard canDropAtIndex(proposedIndex) else {
      guard proposedIndex != currentIndex else { return currentIndex }

      if proposedIndex < currentIndex {
        var candidate = proposedIndex + 1
        while candidate < itemViews.count {
          if canDropAtIndex(candidate) {
            return candidate
          }
          candidate += 1
        }
      } else {
        var candidate = proposedIndex - 1
        while candidate >= 0 {
          if canDropAtIndex(candidate) {
            return candidate
          }
          candidate -= 1
        }
      }

      return currentIndex
    }

    return proposedIndex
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

  func resolvedContentInsets() -> UIEdgeInsets {
    guard config.includeSafeAreaInsets else { return config.contentInsets }

    var resolved = config.contentInsets
    resolved.top += safeAreaInsets.top
    resolved.left += safeAreaInsets.left
    resolved.bottom += safeAreaInsets.bottom
    resolved.right += safeAreaInsets.right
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

  func isTouchInsideNestedScrollView(_ touch: UITouch) -> Bool {
    isViewInsideNestedScrollView(touch.view)
  }

  func isViewInsideNestedScrollView(_ view: UIView?) -> Bool {
    var currentView = view
    while let candidate = currentView {
      if let nestedScrollView = candidate as? UIScrollView, nestedScrollView !== scrollView {
        return true
      }
      if candidate === scrollView {
        return false
      }
      currentView = candidate.superview
    }
    return false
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
