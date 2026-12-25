import UIKit
#if targetEnvironment(simulator) && NUANCE_SWITCH_TRACE
    import os
#endif

// Closed vocabulary. Only the disposable keyboard test emits these events.
enum KeyboardStage: String {
    case load, grid, appear, document, active, leaving, closed

    func mark() {
        #if targetEnvironment(simulator) && NUANCE_SWITCH_TRACE
            let ticks = Int(ProcessInfo.processInfo.systemUptime * 1000)
            let logger = Logger(subsystem: "nuance.simulator", category: "KeyboardStartup")
            logger.notice("NUANCE_STAGE \(self.rawValue, privacy: .public) \(ticks, privacy: .public)")
        #endif
    }
}

final class GlassKey: UIButton {
    static let accentText = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.31, green: 0.74, blue: 1, alpha: 1)
            : UIColor(red: 0, green: 0.26, blue: 0.67, alpha: 1)
    }
    // Keep the fixed letter grid independent of Dynamic Type. Only scale
    // toolbar actions within the space provided by the host.
    private func refreshTitleFont() {
        guard style == .primary || style == .pill else { return }
        let base = UIFont.systemFont(ofSize: 16, weight: .semibold)
        titleLabel?.font = UIFontMetrics(forTextStyle: .headline).scaledFont(
            for: base, maximumPointSize: 21, compatibleWith: traitCollection)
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
    private let rim: CAGradientLayer?
    var hasRim: Bool { rim != nil }
    private var accented: Bool { style == .primary || style == .enter }
    private var indicator = ReadingCue.neutral
    private var flagged: Bool { indicator != .neutral }

    init(_ title: String, style: Style, symbol: String? = nil) {
        self.style = style
        rim = style == .letter ? nil : Self.makeRim()
        super.init(frame: .zero)
        let pill = style == .pill || style == .primary
        face.locations = [0, 0.12, 0.43, 0.65, 0.91, 1]
        face.cornerCurve = .continuous
        layer.insertSublayer(face, at: 0)
        if let rim { layer.addSublayer(rim) }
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
        NotificationCenter.default.addObserver(self, selector: #selector(refreshPalette),
                                               name: UIAccessibility.reduceTransparencyStatusDidChangeNotification, object: nil)
        refreshTitleFont()
        refreshPalette()
        if pill {
            registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (key: GlassKey, _: UITraitCollection) in
                key.refreshTitleFont()
            }
        }
        registerForTraitChanges([UITraitUserInterfaceStyle.self, UITraitAccessibilityContrast.self]) { (key: GlassKey, _: UITraitCollection) in
            key.refreshPalette()
        }
    }

    private static func makeRim() -> CAGradientLayer {
        let rim = CAGradientLayer()
        rim.colors = [0.9, 0.18, 0.04, 0.44].map { UIColor.white.withAlphaComponent($0).cgColor }
        rim.locations = [0, 0.25, 0.68, 1]
        let outline = CAShapeLayer()
        outline.fillColor = nil
        outline.strokeColor = UIColor.white.cgColor
        outline.lineWidth = 1
        rim.mask = outline
        return rim
    }

    @objc private func refreshPalette() {
        let dark = traitCollection.userInterfaceStyle == .dark
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let colors: [UIColor]
        if accented {
            let shades: [Int]
            switch indicator {
            case .neutral: shades = [0x6EAFFF, 0x226AD4, 0x1253B8, 0x104FB4, 0x1764CD, 0x63A2FA]
            case .reserve, .shorten, .clarify:
                shades = [0xFFDAAC, 0xFFB567, 0xFFA34E, 0xFF9F45, 0xFFB86B, 0xFFDEB5]
            case .pause: shades = [0xFF96A1, 0xC12440, 0xAF1030, 0xA80F2E, 0xBD2441, 0xF58494]
            }
            setTitleColor(flagged && indicator != .pause ? .black : .white, for: .normal)
            colors = shades.map { rgb in
                let red = CGFloat(rgb >> 16) / 255
                let green = CGFloat((rgb >> 8) & 255) / 255
                let blue = CGFloat(rgb & 255) / 255
                return UIColor(red: red, green: green, blue: blue, alpha: 1)
            }
        } else {
            let solid = traitCollection.accessibilityContrast == .high || UIAccessibility.isReduceTransparencyEnabled
            let utility = style == .utility
            let shades: [CGFloat]
            if dark {
                shades = utility ? [0.29, 0.24, 0.22, 0.22, 0.23, 0.26] : [0.39, 0.34, 0.31, 0.31, 0.32, 0.35]
            } else {
                shades = utility ? [0.88, 0.84, 0.80, 0.80, 0.81, 0.84] : [1, 1, 0.99, 0.98, 0.97, 0.98]
            }
            colors = shades.map { value in
                UIColor(red: value, green: min(1, value + 0.015), blue: min(1, value + 0.045),
                        alpha: solid ? 1 : 0.93)
            }
        }
        if accented { layer.shadowColor = colors[2].cgColor }
        face.colors = colors.map(\.cgColor)
        layer.shadowOpacity = accented ? (flagged ? 0.40 : 0.25) : (dark ? 0.42 : 0.15)
        titleLabel?.layer.shadowOpacity = 0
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
        if let rim, let outline = rim.mask as? CAShapeLayer {
            rim.frame = bounds
            outline.frame = bounds
            outline.path = UIBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), cornerRadius: max(0, radius - 0.5)).cgPath
        }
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
        layer.shadowRadius = active ? 5 : 4
        layer.shadowOpacity = active ? 0.4 : 0.25
        accessibilityValue = active ? cue.bannerTitle : nil
        guard active, !UIAccessibility.isReduceMotionEnabled else { return }
        let pulse = CABasicAnimation(keyPath: "shadowOpacity")
        pulse.fromValue = 0.28
        pulse.toValue = 0.64
        pulse.duration = 0.7
        pulse.autoreverses = true
        pulse.repeatCount = 2
        layer.add(pulse, forKey: "review")
    }
}

extension ReadingCue {
    var ink: UIColor {
        switch self {
        case .neutral: return .secondaryLabel
        case .reserve, .shorten, .clarify: return UIColor { $0.userInterfaceStyle == .dark
                ? UIColor(red: 1, green: 0.75, blue: 0.48, alpha: 1)
                : UIColor(red: 0.53, green: 0.19, blue: 0, alpha: 1) }
        case .pause: return UIColor { $0.userInterfaceStyle == .dark
                ? UIColor(red: 1, green: 0.63, blue: 0.61, alpha: 1)
                : UIColor(red: 0.68, green: 0.04, blue: 0.08, alpha: 1) }
        }
    }

    var bannerTitle: String {
        switch self {
        case .neutral: return "Nuance"
        case .reserve, .shorten, .clarify: return "À relire"
        case .pause: return "Pause"
        }
    }
}

// Keep the visual spacing, but split the gaps between neighbouring keys.
final class KeyGrid: UIStackView {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        guard arrangedSubviews.count == 4, !isHidden, isUserInteractionEnabled,
              alpha > 0.01, bounds.contains(point),
              hit == nil || hit === self || hit is UIStackView else { return hit }
        var closest: GlassKey?
        var distance = CGFloat.infinity
        for case let row as UIStackView in arrangedSubviews where !row.isHidden {
            let local = row.convert(point, from: self)
            for case let key as GlassKey in row.arrangedSubviews where !key.isHidden && key.isEnabled {
                let frame = key.frame
                let dx = max(0, frame.minX - local.x, local.x - frame.maxX)
                let dy = max(0, frame.minY - local.y, local.y - frame.maxY)
                let squared = dx * dx + dy * dy
                if squared < distance {
                    closest = key
                    distance = squared
                }
            }
        }
        guard let closest, closest.acceptsTypingGap else { return hit }
        return closest
    }
}
