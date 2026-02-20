import UIKit

final class ReorderableItemView: UIView {

  private let rowStack = UIStackView()
  private let textStack = UIStackView()
  private let titleLabel = UILabel()
  private let bodyLabel = UILabel()
  private let handleContainer = UIView()
  private let handleImageView = UIImageView()

  init(title: String, body: String?) {
    super.init(frame: .zero)
    setupViews()
    configure(title: title, body: body)
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    setupViews()
  }

  func configure(title: String, body: String?) {
    titleLabel.text = title
    bodyLabel.text = body
    bodyLabel.isHidden = (body?.isEmpty ?? true)
  }

  private func setupViews() {
    backgroundColor = .secondarySystemBackground
    layer.cornerRadius = 14
    layer.cornerCurve = .continuous
    layer.borderColor = UIColor.separator.withAlphaComponent(0.28).cgColor
    layer.borderWidth = 1 / UIScreen.main.scale

    rowStack.axis = .horizontal
    rowStack.alignment = .top
    rowStack.spacing = 12
    rowStack.translatesAutoresizingMaskIntoConstraints = false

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

    addSubview(rowStack)
    rowStack.addArrangedSubview(textStack)
    rowStack.addArrangedSubview(handleContainer)
    textStack.addArrangedSubview(titleLabel)
    textStack.addArrangedSubview(bodyLabel)
    handleContainer.addSubview(handleImageView)

    NSLayoutConstraint.activate([
      rowStack.topAnchor.constraint(equalTo: topAnchor, constant: 14),
      rowStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
      rowStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
      rowStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -14),

      handleContainer.widthAnchor.constraint(equalToConstant: 28),

      handleImageView.centerXAnchor.constraint(equalTo: handleContainer.centerXAnchor),
      handleImageView.topAnchor.constraint(equalTo: handleContainer.topAnchor, constant: 2),
      handleImageView.widthAnchor.constraint(equalToConstant: 18),
      handleImageView.heightAnchor.constraint(equalToConstant: 18)
    ])
  }
}
