import UIKit

final class GlassKey: UIButton {
    static let accentText = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.31, green: 0.74, blue: 1, alpha: 1)
            : UIColor(red: 0, green: 0.26, blue: 0.67, alpha: 1)
    }
    enum Style { case letter, utility, pill, primary, enter }
    private let style: Style
    var acceptsTypingGap: Bool { style == .letter }
    var typingActivation: (() -> Void)?
    override func accessibilityActivate() -> Bool {
        guard let typingActivation else { return super.accessibilityActivate() }
        typingActivation()
        return true
    }
    private var paintedBounds = CGRect.null
    private let face = CAGradientLayer()
    private let rim = CAGradientLayer()
    private let outline = CAShapeLayer()
    private var accented: Bool { style == .primary || style == .enter }
    private var indicator = ReadingCue.neutral
    private var flagged: Bool { indicator != .neutral }

    init(_ title: String, style: Style, symbol: String? = nil) {
        self.style = style
        super.init(frame: .zero)
        let pill = style == .pill || style == .primary
        let light = UIColor.white
        face.locations = [0, 0.12, 0.43, 0.65, 0.91, 1]
        face.cornerCurve = .continuous
        layer.insertSublayer(face, at: 0)
        rim.colors = [0.9, 0.18, 0.04, 0.44].map { light.withAlphaComponent($0).cgColor }
        rim.locations = [0, 0.25, 0.68, 1]
        outline.fillColor = nil
        outline.strokeColor = light.cgColor
        outline.lineWidth = 1
        rim.mask = outline
        // Avoid compositing a masked gradient for every printable key.
        if style != .letter { layer.addSublayer(rim) }
        layer.shadowColor = (accented ? UIColor(red: 0, green: 0.52, blue: 1, alpha: 1) : UIColor.black).cgColor
        layer.shadowOffset = CGSize(width: 0, height: 2)
        layer.shadowRadius = accented ? 4 : 2

        accessibilityLabel = title
        tintColor = accented ? .white : .label
        if let symbol {
            setImage(UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .medium)), for: .normal)
        } else {
            setTitle(title, for: .normal)
            setTitleColor(accented ? .white : .label, for: .normal)
            titleLabel?.font = .systemFont(ofSize: style == .letter ? 23 : 16,
                                           weight: style == .primary ? .bold : pill ? .semibold : .medium)
            titleLabel?.adjustsFontSizeToFitWidth = true
            titleLabel?.minimumScaleFactor = 0.65
            titleLabel?.layer.shadowColor = UIColor.black.cgColor
            titleLabel?.layer.shadowRadius = 1
            titleLabel?.layer.shadowOffset = CGSize(width: 0, height: 1)

        }
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        refreshPalette()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (key: GlassKey, _: UITraitCollection) in
            key.refreshPalette()
        }
    }

    private func refreshPalette() {
        let dark = traitCollection.userInterfaceStyle == .dark
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let colors: [UIColor]
        if accented {
            let shades: [Int]
            switch indicator {
            case .neutral: shades = [0x96ecff, 0x188dff, 0x004fc9, 0x0060da, 0x009fff, 0x46eaff]
            case .reserve: shades = [0xE1C9FF, 0xA864FA, 0x6728B8, 0x7030BB, 0x9655DE, 0xD4B2FF]
            case .shorten: shades = [0xFFF1A8, 0xFFE477, 0xF4C536, 0xF4C536, 0xF9D85A, 0xFFF3BC]
            case .clarify: shades = [0xFFD6A3, 0xFFAC5D, 0xFF9237, 0xFF9337, 0xFFAC50, 0xFFE0B8]
            case .pause: shades = [0xFFB1B5, 0xF3495C, 0xB80E33, 0xBC1039, 0xF23550, 0xFF99AC]
            }
            setTitleColor(indicator == .shorten || indicator == .clarify ? .black : .white, for: .normal)
            colors = shades.map { rgb in
                let red = CGFloat(rgb >> 16) / 255
                let green = CGFloat((rgb >> 8) & 255) / 255
                let blue = CGFloat(rgb & 255) / 255
                return UIColor(red: red, green: green, blue: blue, alpha: 1)
            }
        } else {
            let shades: [CGFloat]
            if dark {
                shades = [0.38, 0.23, 0.14, 0.16, 0.21, 0.3]
            } else if style == .utility {
                shades = [0.93, 0.87, 0.79, 0.8, 0.85, 0.91]
            } else {
                shades = [1, 1, 0.98, 0.96, 0.94, 0.98]
            }
            let opacity: CGFloat = style == .utility ? 0.68 : 0.87
            colors = shades.map { UIColor(white: $0, alpha: opacity) }
        }
        if accented { layer.shadowColor = colors[2].cgColor }
        face.colors = colors.map(\.cgColor)
        layer.shadowOpacity = accented ? (flagged ? 0.75 : 0.35) : (dark ? 0.85 : 0.22)
        titleLabel?.layer.shadowOpacity = accented ? 0.55 : 0
        CATransaction.commit()
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 1, bounds.height > 1, bounds != paintedBounds else { return }
        paintedBounds = bounds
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
            guard oldValue != isHighlighted else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            face.opacity = isHighlighted ? 0.58 : 1
            CATransaction.commit()
            if style != .letter && !UIAccessibility.isReduceMotionEnabled {
                transform = isHighlighted ? CGAffineTransform(scaleX: 0.95, y: 0.95) : .identity
            }
        }
    }

    func markForReview(_ cue: ReadingCue) {
        guard indicator != cue else { return }
        indicator = cue
        refreshPalette()
        let active = flagged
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
