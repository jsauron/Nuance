import UIKit

final class GlassKey: UIButton {
    static let accentText = UIColor(red: 0.31, green: 0.74, blue: 1, alpha: 1)
    enum Style { case letter, utility, pill, primary, enter }
    private let style: Style
    private let face = CAGradientLayer()
    private let rim = CAGradientLayer()
    private let outline = CAShapeLayer()
    private var accented: Bool { style == .primary || style == .enter }
    private var flagged = false

    init(_ title: String, style: Style, symbol: String? = nil) {
        self.style = style
        super.init(frame: .zero)
        let pill = style == .pill || style == .primary
        let light = UIColor.white
        let colors: [UIColor]
        if accented {
            let shades: [Int] = [0x96ecff, 0x188dff, 0x004fc9, 0x0060da, 0x009fff, 0x46eaff]
            colors = shades.map { rgb in
                let red = CGFloat(rgb >> 16) / 255
                let green = CGFloat((rgb >> 8) & 255) / 255
                let blue = CGFloat(rgb & 255) / 255
                return UIColor(red: red, green: green, blue: blue, alpha: 1)
            }
        } else {
            let shades: [CGFloat] = [0.38, 0.23, 0.14, 0.16, 0.21, 0.3]
            let opacity: CGFloat = style == .utility ? 0.68 : 0.87
            colors = shades.map { UIColor(white: $0, alpha: opacity) }
        }
        face.colors = colors.map(\.cgColor)
        face.locations = [0, 0.12, 0.43, 0.65, 0.91, 1]
        face.cornerCurve = .continuous
        layer.insertSublayer(face, at: 0)
        rim.colors = [0.9, 0.18, 0.04, 0.44].map { light.withAlphaComponent($0).cgColor }
        rim.locations = [0, 0.25, 0.68, 1]
        outline.fillColor = nil
        outline.strokeColor = light.cgColor
        outline.lineWidth = 1
        rim.mask = outline
        layer.addSublayer(rim)
        layer.shadowColor = (accented ? UIColor(red: 0, green: 0.52, blue: 1, alpha: 1) : UIColor.black).cgColor
        layer.shadowOffset = CGSize(width: 0, height: 2)
        layer.shadowRadius = accented ? 4 : 2
        layer.shadowOpacity = accented ? 0.35 : 0.85
        accessibilityLabel = title
        tintColor = .white
        if let symbol {
            setImage(UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .medium)), for: .normal)
        } else {
            setTitle(title, for: .normal)
            setTitleColor(.white, for: .normal)
            titleLabel?.font = .systemFont(ofSize: style == .letter ? 23 : 16,
                                           weight: style == .primary ? .bold : pill ? .semibold : .medium)
            titleLabel?.adjustsFontSizeToFitWidth = true
            titleLabel?.minimumScaleFactor = 0.65
            titleLabel?.layer.shadowColor = UIColor.black.cgColor
            titleLabel?.layer.shadowRadius = 1
            titleLabel?.layer.shadowOffset = CGSize(width: 0, height: 1)
            titleLabel?.layer.shadowOpacity = 0.55
        }
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        setContentCompressionResistancePriority(.defaultLow, for: .vertical)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        let radius = (style == .pill || style == .primary) ? bounds.height / 2 : min(10, bounds.height * 0.25)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        face.frame = bounds
        face.cornerRadius = radius
        rim.frame = bounds
        outline.frame = bounds
        outline.path = UIBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), cornerRadius: max(0, radius - 0.5)).cgPath
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: radius).cgPath
        CATransaction.commit()
    }

    override var isHighlighted: Bool {
        didSet {
            face.opacity = isHighlighted ? 0.58 : 1
            if !UIAccessibility.isReduceMotionEnabled {
                transform = isHighlighted ? CGAffineTransform(scaleX: 0.95, y: 0.95) : .identity
            }
        }
    }

    func markForReview(_ active: Bool) {
        guard flagged != active else { return }
        flagged = active
        layer.removeAnimation(forKey: "review")
        layer.shadowRadius = active ? 8 : 4
        layer.shadowOpacity = active ? 0.75 : 0.35
        accessibilityValue = active ? "Passage à relire" : nil
        guard active, !UIAccessibility.isReduceMotionEnabled else { return }
        let pulse = CABasicAnimation(keyPath: "shadowOpacity")
        pulse.fromValue = 0.28
        pulse.toValue = 1
        pulse.duration = 0.7
        pulse.autoreverses = true
        pulse.repeatCount = 2
        layer.add(pulse, forKey: "review")
    }
}
