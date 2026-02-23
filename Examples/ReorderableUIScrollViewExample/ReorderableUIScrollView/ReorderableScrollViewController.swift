import UIKit
import ReorderableScrollViewKit

final class ReorderableScrollViewController: UIViewController {

  struct TextItem {
    let id: Int
    var title: String
    var body: String?
  }

  struct CollectionSection {
    let id: Int
    let title: String
    let body: String?
    let items: [ReorderableCollectionSectionView.Item]
  }

  enum DemoListItem {
    case text(TextItem)
    case collection(CollectionSection)

    var debugIdentifier: String {
      switch self {
      case let .text(item):
        return "T\(item.id)"
      case let .collection(section):
        return "C\(section.id)"
      }
    }
  }

  private enum HeaderMetrics {
    static let expandedHeight: CGFloat = 256
    static let pinnedHeight: CGFloat = 56
    static let maxPullDownStretch: CGFloat = 120
  }

  private let reorderableScrollView = ReorderableScrollView()
  private let stretchyHeaderView = DemoStretchyHeaderView()

  private var headerTopConstraint: NSLayoutConstraint?
  private var headerHeightConstraint: NSLayoutConstraint?
  private var contentOffsetObservation: NSKeyValueObservation?
  private var didApplyInitialHeaderOffset = false
  private var isReorderDragActive = false

  private var items: [DemoListItem] = []

  override func viewDidLoad() {
    super.viewDidLoad()

    title = "Reorderable Scroll"
    view.backgroundColor = .systemBackground

    setupNavigationItems()
    setupReorderableScrollView()
    setupStretchyHeader()
    setupScrollObservation()

    items = buildInitialItems()
    applyItemsToView()
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    configureScrollInsetsOnceForHeaderIfNeeded()
  }

  deinit {
    contentOffsetObservation?.invalidate()
  }

  private func setupNavigationItems() {
    navigationItem.rightBarButtonItem = UIBarButtonItem(
      title: "Shuffle Text",
      style: .plain,
      target: self,
      action: #selector(shuffleTextTapped)
    )
  }

  private func setupReorderableScrollView() {
    reorderableScrollView.translatesAutoresizingMaskIntoConstraints = false

    var config = ReorderableScrollView.Config.default
    config.contentInsets = UIEdgeInsets(top: 12, left: 16, bottom: 24, right: 16)
    config.itemSpacing = 12
    config.edgeAutoScrollZone = 104
    reorderableScrollView.config = config
    reorderableScrollView.delegate = self

    view.addSubview(reorderableScrollView)

    NSLayoutConstraint.activate([
      reorderableScrollView.topAnchor.constraint(equalTo: view.topAnchor),
      reorderableScrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      reorderableScrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      reorderableScrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
    ])

    let scrollView = reorderableScrollView.scrollView
    scrollView.contentInsetAdjustmentBehavior = .never
  }

  private func setupStretchyHeader() {
    stretchyHeaderView.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(stretchyHeaderView)

    let topConstraint = stretchyHeaderView.topAnchor.constraint(equalTo: view.topAnchor)
    let heightConstraint = stretchyHeaderView.heightAnchor.constraint(equalToConstant: HeaderMetrics.expandedHeight)
    self.headerTopConstraint = topConstraint
    self.headerHeightConstraint = heightConstraint

    NSLayoutConstraint.activate([
      topConstraint,
      heightConstraint,
      stretchyHeaderView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      stretchyHeaderView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
    ])
  }

  private func setupScrollObservation() {
    contentOffsetObservation = reorderableScrollView.scrollView.observe(
      \.contentOffset,
      options: [.initial, .new]
    ) { [weak self] scrollView, _ in
      guard let self else { return }
      let offsetY = self.effectiveHeaderOffsetY(from: scrollView.contentOffset.y)
      self.updateStretchyHeader(withOffsetY: offsetY)
    }
  }

  private func effectiveHeaderOffsetY(from offsetY: CGFloat) -> CGFloat {
    guard isReorderDragActive == false else { return offsetY }

    let minimumHeaderOffsetY = -HeaderMetrics.expandedHeight - HeaderMetrics.maxPullDownStretch
    return max(offsetY, minimumHeaderOffsetY)
  }

  private func configureScrollInsetsOnceForHeaderIfNeeded() {
    let scrollView = reorderableScrollView.scrollView
    let targetTopInset = HeaderMetrics.expandedHeight

    if abs(scrollView.contentInset.top - targetTopInset) > 0.5 {
      var contentInset = scrollView.contentInset
      contentInset.top = targetTopInset
      scrollView.contentInset = contentInset
    }

    if abs(scrollView.verticalScrollIndicatorInsets.top - targetTopInset) > 0.5 {
      var indicatorInsets = scrollView.verticalScrollIndicatorInsets
      indicatorInsets.top = targetTopInset
      scrollView.verticalScrollIndicatorInsets = indicatorInsets
    }

    if !didApplyInitialHeaderOffset {
      didApplyInitialHeaderOffset = true
      scrollView.setContentOffset(CGPoint(x: 0, y: -targetTopInset), animated: false)
    }
  }

  private func updateStretchyHeader(withOffsetY offsetY: CGFloat) {
    let expandedHeight = HeaderMetrics.expandedHeight
    let pinnedHeight = HeaderMetrics.pinnedHeight
    let collapseDistance = expandedHeight - pinnedHeight

    if offsetY < -expandedHeight {
      let stretch = -offsetY - expandedHeight
      headerTopConstraint?.constant = 0
      headerHeightConstraint?.constant = expandedHeight + stretch
      stretchyHeaderView.setCollapseProgress(0)
      return
    }

    let collapsedAmount = min(collapseDistance, max(0, offsetY + expandedHeight))
    headerTopConstraint?.constant = -collapsedAmount
    headerHeightConstraint?.constant = expandedHeight

    let progress = collapseDistance > 0 ? collapsedAmount / collapseDistance : 1
    stretchyHeaderView.setCollapseProgress(progress)
  }

  private func applyItemsToView() {
    let views = items.map { item -> UIView in
      switch item {
      case let .text(textItem):
        return ReorderableItemView(title: textItem.title, body: textItem.body)
      case let .collection(collectionSection):
        let sectionView = ReorderableCollectionSectionView()
        sectionView.delegate = self
        sectionView.configure(
          sectionID: collectionSection.id,
          title: collectionSection.title,
          body: collectionSection.body,
          items: collectionSection.items
        )
        return sectionView
      }
    }

    reorderableScrollView.setItems(views)
  }

  private func buildInitialItems() -> [DemoListItem] {
    var list: [DemoListItem] = []

    for index in 1...12 {
      let lineCount = (index - 1) % 6
      let textItem = TextItem(
        id: index,
        title: "Task #\(index)",
        body: bodyText(lineCount: lineCount)
      )
      list.append(.text(textItem))

      if [2, 4, 6, 8, 10].contains(index) {
        let sectionNumber = index / 2
        let section = buildCollectionSection(number: sectionNumber)
        list.append(.collection(section))
      }
    }

    return list
  }

  private func buildCollectionSection(number: Int) -> CollectionSection {
    let sectionID = 100 + number
    let sectionItems = (1...10).map { row in
      ReorderableCollectionSectionView.Item(title: "S\(number)-\(row)")
    }

    return CollectionSection(
      id: sectionID,
      title: "Horizontal Section #\(number)",
      body: "Nested horizontal collection with 10 items.",
      items: sectionItems
    )
  }

  private func bodyText(lineCount: Int) -> String? {
    guard lineCount > 0 else { return nil }

    let phrases = [
      "Refactor cell state before release.",
      "Coordinate API retry behavior with product.",
      "Audit edge cases around background refresh.",
      "Verify voice-over labels for drag handle.",
      "Profile this path for main-thread stalls.",
      "Capture screenshots for release checklist."
    ]

    let selected = (0..<lineCount).map { phrases[$0 % phrases.count] }
    return selected.joined(separator: "\n")
  }

  @objc
  private func shuffleTextTapped() {
    for index in items.indices {
      switch items[index] {
      case var .text(textItem):
        let lineCount = Int.random(in: 0...5)
        textItem.body = bodyText(lineCount: lineCount)
        items[index] = .text(textItem)
      case .collection:
        continue
      }
    }

    applyItemsToView()
    reorderableScrollView.recalcHeightsIfNeeded(reason: .explicitRefresh)
  }
}

extension ReorderableScrollViewController: ReorderableCollectionSectionViewDelegate {

  func reorderableCollectionSectionView(
    _ view: ReorderableCollectionSectionView,
    didSelectItemAt indexPath: IndexPath,
    sectionID: Int
  ) {
    print("Nested collection tapped. sectionID=\(sectionID), indexPath=\(indexPath)")
  }
}

extension ReorderableScrollViewController: ReorderableScrollViewDelegate {

  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, canMoveAtIndex index: Int) -> Bool {
    index != 0
  }

  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, canDropAtIndex index: Int) -> Bool {
    index != 0
  }

  func reorderableScrollView(_ reorderableScrollView: ReorderableScrollView, didBeginDraggingItemAt index: Int) {
    isReorderDragActive = true
  }

  func reorderableScrollView(
    _ reorderableScrollView: ReorderableScrollView,
    didCommitMoveFrom fromIndex: Int,
    to toIndex: Int
  ) {
    guard fromIndex != toIndex else { return }
    guard fromIndex >= 0, fromIndex < items.count, toIndex >= 0, toIndex < items.count else { return }

    let movedItem = items.remove(at: fromIndex)
    items.insert(movedItem, at: toIndex)

    let orderSummary = items.map(\.debugIdentifier).joined(separator: ", ")
    print("Committed reorder: \(fromIndex) -> \(toIndex). IDs: [\(orderSummary)]")
  }

  func reorderableScrollView(
    _ reorderableScrollView: ReorderableScrollView,
    didEndDraggingFrom fromIndex: Int,
    to toIndex: Int,
    cancelled: Bool
  ) {
    isReorderDragActive = false
  }
}
