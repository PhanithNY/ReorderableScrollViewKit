import UIKit

final class DemoStretchyHeaderView: UIView {

  private let gradientLayer = CAGradientLayer()
  private let titleLabel = UILabel()
  private let subtitleLabel = UILabel()
  private let stackView = UIStackView()

  override init(frame: CGRect) {
    super.init(frame: frame)
    setupViews()
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    setupViews()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    gradientLayer.frame = bounds
  }

  func setCollapseProgress(_ progress: CGFloat) {
    let clamped = min(1, max(0, progress))
    subtitleLabel.alpha = 1 - (clamped * 0.85)
    stackView.transform = CGAffineTransform(translationX: 0, y: -10 * clamped)
  }

  private func setupViews() {
    clipsToBounds = true

    gradientLayer.colors = [
      UIColor.systemBlue.cgColor,
      UIColor.systemTeal.cgColor
    ]
    gradientLayer.startPoint = CGPoint(x: 0, y: 0)
    gradientLayer.endPoint = CGPoint(x: 1, y: 1)
    layer.insertSublayer(gradientLayer, at: 0)

    titleLabel.font = UIFont.systemFont(ofSize: 32, weight: .bold)
    titleLabel.textColor = .white
    titleLabel.text = "Home"

    subtitleLabel.font = UIFont.systemFont(ofSize: 16, weight: .medium)
    subtitleLabel.textColor = UIColor.white.withAlphaComponent(0.9)
    subtitleLabel.numberOfLines = 2
    subtitleLabel.text = "Stretchy + pinned header\nReorderable content below"

    stackView.axis = .vertical
    stackView.spacing = 8
    stackView.translatesAutoresizingMaskIntoConstraints = false
    stackView.addArrangedSubview(titleLabel)
    stackView.addArrangedSubview(subtitleLabel)

    addSubview(stackView)

    NSLayoutConstraint.activate([
      stackView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
      stackView.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -20),
      stackView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -20)
    ])
  }
}
