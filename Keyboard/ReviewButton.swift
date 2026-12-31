import UIKit

final class ReviewButton: UIButton {
    private let shades = CAGradientLayer()

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if shades.superlayer == nil { layer.insertSublayer(shades, at: 0) }
        shades.frame = bounds
        shades.startPoint = CGPoint(x: 0, y: 0)
        shades.endPoint = CGPoint(x: 1, y: 1)
        shades.colors = [UIColor(red: 0.01, green: 0.39, blue: 0.79, alpha: 1).cgColor,
                         UIColor(red: 0.01, green: 0.25, blue: 0.65, alpha: 1).cgColor]
        shades.opacity = isEnabled ? 1 : 0.09
        CATransaction.commit()
    }

    override var isEnabled: Bool { didSet { setNeedsLayout() } }
    override var isHighlighted: Bool { didSet { alpha = isHighlighted ? 0.8 : 1 } }
}

extension ReviewPresentation.Kind {
    var ink: UIColor {
        switch self {
        case .keep: return UIColor(red: 0, green: 0.40, blue: 0.29, alpha: 1)
        case .pause: return UIColor(red: 0.72, green: 0.04, blue: 0.16, alpha: 1)
        case .proposal: return UIColor(red: 0.01, green: 0.29, blue: 0.63, alpha: 1)
        case .review: return UIColor(red: 0.66, green: 0.25, blue: 0, alpha: 1)
        }
    }
}
