import UIKit

protocol ReorderableCollectionSectionViewDelegate: AnyObject {
  func reorderableCollectionSectionView(
    _ view: ReorderableCollectionSectionView,
    didSelectItemAt indexPath: IndexPath,
    sectionID: Int
  )
}

final class ReorderableCollectionSectionView: UIView {

  struct Item: Hashable {
    let title: String
  }

  private enum Constants {
    static let collectionHeight: CGFloat = 128
    static let cellReuseIdentifier = "NestedCollectionCell"
  }

  private let rootStack = UIStackView()
  private let headerStack = UIStackView()
  private let textStack = UIStackView()
  private let titleLabel = UILabel()
  private let bodyLabel = UILabel()
  private let handleContainer = UIView()
  private let handleImageView = UIImageView()
  private let collectionView: UICollectionView

  private var items: [Item] = []
  private var sectionID: Int = -1

  weak var delegate: ReorderableCollectionSectionViewDelegate?

  override init(frame: CGRect) {
    let layout = UICollectionViewFlowLayout()
    layout.scrollDirection = .horizontal
    layout.minimumLineSpacing = 10
    layout.minimumInteritemSpacing = 10
    layout.sectionInset = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
    layout.itemSize = CGSize(width: 108, height: 104)
    self.collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
    super.init(frame: frame)
    setupViews()
  }

  required init?(coder: NSCoder) {
    let layout = UICollectionViewFlowLayout()
    layout.scrollDirection = .horizontal
    layout.minimumLineSpacing = 10
    layout.minimumInteritemSpacing = 10
    layout.sectionInset = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
    layout.itemSize = CGSize(width: 108, height: 104)
    self.collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
    super.init(coder: coder)
    setupViews()
  }

  func configure(sectionID: Int, title: String, body: String?, items: [Item]) {
    self.sectionID = sectionID
    self.items = items
    titleLabel.text = title
    bodyLabel.text = body
    bodyLabel.isHidden = (body?.isEmpty ?? true)
    collectionView.reloadData()
  }

  private func setupViews() {
    backgroundColor = .secondarySystemBackground
    layer.cornerRadius = 14
    layer.cornerCurve = .continuous
    layer.borderColor = UIColor.separator.withAlphaComponent(0.28).cgColor
    layer.borderWidth = 1 / UIScreen.main.scale

    rootStack.axis = .vertical
    rootStack.alignment = .fill
    rootStack.spacing = 10
    rootStack.translatesAutoresizingMaskIntoConstraints = false

    headerStack.axis = .horizontal
    headerStack.alignment = .top
    headerStack.spacing = 12
    headerStack.translatesAutoresizingMaskIntoConstraints = false

    textStack.axis = .vertical
    textStack.alignment = .fill
    textStack.spacing = 6
    textStack.translatesAutoresizingMaskIntoConstraints = false

    titleLabel.font = .preferredFont(forTextStyle: .headline)
    titleLabel.adjustsFontForContentSizeCategory = true
    titleLabel.numberOfLines = 1

    bodyLabel.font = .preferredFont(forTextStyle: .subheadline)
    bodyLabel.adjustsFontForContentSizeCategory = true
    bodyLabel.numberOfLines = 0
    bodyLabel.textColor = .secondaryLabel

    handleContainer.translatesAutoresizingMaskIntoConstraints = false

    let symbolConfig = UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold)
    handleImageView.image = UIImage(systemName: "line.3.horizontal", withConfiguration: symbolConfig)
    handleImageView.tintColor = .tertiaryLabel
    handleImageView.translatesAutoresizingMaskIntoConstraints = false

    collectionView.backgroundColor = .clear
    collectionView.alwaysBounceHorizontal = true
    collectionView.showsHorizontalScrollIndicator = false
    collectionView.translatesAutoresizingMaskIntoConstraints = false
    collectionView.dataSource = self
    collectionView.delegate = self
    collectionView.register(NestedCollectionCell.self, forCellWithReuseIdentifier: Constants.cellReuseIdentifier)

    addSubview(rootStack)
    rootStack.addArrangedSubview(headerStack)
    rootStack.addArrangedSubview(collectionView)

    headerStack.addArrangedSubview(textStack)
    headerStack.addArrangedSubview(handleContainer)

    textStack.addArrangedSubview(titleLabel)
    textStack.addArrangedSubview(bodyLabel)
    handleContainer.addSubview(handleImageView)

    NSLayoutConstraint.activate([
      rootStack.topAnchor.constraint(equalTo: topAnchor, constant: 14),
      rootStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
      rootStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
      rootStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -14),

      handleContainer.widthAnchor.constraint(equalToConstant: 28),

      handleImageView.centerXAnchor.constraint(equalTo: handleContainer.centerXAnchor),
      handleImageView.topAnchor.constraint(equalTo: handleContainer.topAnchor, constant: 2),
      handleImageView.widthAnchor.constraint(equalToConstant: 18),
      handleImageView.heightAnchor.constraint(equalToConstant: 18),

      collectionView.heightAnchor.constraint(equalToConstant: Constants.collectionHeight)
    ])
  }
}

extension ReorderableCollectionSectionView: UICollectionViewDataSource, UICollectionViewDelegate {

  func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
    items.count
  }

  func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
    guard let cell = collectionView.dequeueReusableCell(
      withReuseIdentifier: Constants.cellReuseIdentifier,
      for: indexPath
    ) as? NestedCollectionCell else {
      return UICollectionViewCell()
    }

    guard indexPath.item < items.count else { return cell }
    cell.configure(title: items[indexPath.item].title)
    return cell
  }

  func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
    delegate?.reorderableCollectionSectionView(self, didSelectItemAt: indexPath, sectionID: sectionID)
  }
}

private final class NestedCollectionCell: UICollectionViewCell {

  private let titleLabel = UILabel()

  override init(frame: CGRect) {
    super.init(frame: frame)
    setupViews()
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    setupViews()
  }

  func configure(title: String) {
    titleLabel.text = title
  }

  private func setupViews() {
    contentView.backgroundColor = .tertiarySystemBackground
    contentView.layer.cornerRadius = 12
    contentView.layer.cornerCurve = .continuous
    contentView.layer.borderColor = UIColor.separator.withAlphaComponent(0.25).cgColor
    contentView.layer.borderWidth = 1 / UIScreen.main.scale

    titleLabel.font = .preferredFont(forTextStyle: .subheadline)
    titleLabel.adjustsFontForContentSizeCategory = true
    titleLabel.textColor = .label
    titleLabel.textAlignment = .center
    titleLabel.numberOfLines = 2
    titleLabel.translatesAutoresizingMaskIntoConstraints = false

    contentView.addSubview(titleLabel)

    NSLayoutConstraint.activate([
      titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 8),
      titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -8),
      titleLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
    ])
  }
}
