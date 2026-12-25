import UIKit

// The indicator describes the available action, not an assessment of a person.
extension ReadingCue {
    var bannerTitle: String {
        switch self {
        case .neutral: return "Aucun signal"
        case .shorten: return "Suggestion"
        case .reserve, .clarify: return "À relire"
        case .pause: return "Pause"
        }
    }

    var symbol: String {
        switch self {
        case .neutral: return "checkmark"
        case .shorten: return "sparkle"
        case .reserve, .clarify: return "exclamationmark"
        case .pause: return "pause.fill"
        }
    }

    var badgeColor: UIColor {
        switch self {
        case .neutral: return UIColor(red: 0.01, green: 0.44, blue: 0.31, alpha: 1)
        case .shorten: return UIColor(red: 0.03, green: 0.26, blue: 0.68, alpha: 1)
        case .reserve, .clarify: return UIColor(red: 0.73, green: 0.30, blue: 0, alpha: 1)
        case .pause: return UIColor(red: 0.79, green: 0.03, blue: 0.16, alpha: 1)
        }
    }

    var ink: UIColor {
        switch self {
        case .neutral: return .secondaryLabel
        case .shorten: return GlassKey.accentText
        case .reserve, .clarify: return UIColor { $0.userInterfaceStyle == .dark
                ? UIColor(red: 1, green: 0.75, blue: 0.48, alpha: 1)
                : UIColor(red: 0.53, green: 0.19, blue: 0, alpha: 1) }
        case .pause: return UIColor { $0.userInterfaceStyle == .dark
                ? UIColor(red: 1, green: 0.63, blue: 0.61, alpha: 1)
                : UIColor(red: 0.68, green: 0.04, blue: 0.08, alpha: 1) }
        }
    }
}

final class NuanceButton: UIButton {
    private let disc = UIImageView()
    private let badge = UIImageView()
    private(set) var signal = ReadingCue.neutral
    private var narrow: NSLayoutConstraint!
    private var wide: NSLayoutConstraint!

    init() {
        super.init(frame: .zero)
        accessibilityLabel = "Nuance"
        accessibilityHint = "Relire le passage sélectionné ou le texte visible"
        disc.image = UIImage(named: "Mark", in: Bundle(for: NuanceButton.self), compatibleWith: nil)
        disc.clipsToBounds = true
        badge.contentMode = .center
        badge.tintColor = .white
        badge.layer.borderWidth = 1.5
        badge.layer.borderColor = UIColor.white.cgColor
        badge.layer.cornerRadius = 9
        addSubview(disc)
        addSubview(badge)
        titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        titleLabel?.adjustsFontSizeToFitWidth = true
        titleLabel?.minimumScaleFactor = 0.74
        setTitleColor(GlassKey.accentText, for: .normal)
        narrow = widthAnchor.constraint(equalToConstant: 48)
        wide = widthAnchor.constraint(equalToConstant: 136)
        narrow.isActive = true
        markForReview(.neutral)
    }

    required init?(coder: NSCoder) { nil }

    override func setTitle(_ title: String?, for state: UIControl.State) {
        super.setTitle(title, for: state)
        guard state == .normal, narrow != nil else { return }
        let expanded = title?.isEmpty == false
        disc.isHidden = expanded
        badge.isHidden = expanded
        if expanded { narrow.isActive = false; wide.isActive = true }
        else { wide.isActive = false; narrow.isActive = true }
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let size = min(38, max(0, bounds.height - 9))
        disc.frame = CGRect(x: (bounds.width - size) / 2, y: (bounds.height - size) / 2, width: size, height: size)
        disc.layer.cornerRadius = size * 0.45
        badge.frame = CGRect(x: disc.frame.maxX - 13, y: max(0, disc.frame.minY - 5), width: 18, height: 18)
        layer.shadowPath = disc.isHidden ? nil : UIBezierPath(ovalIn: disc.frame).cgPath
    }

    override var isHighlighted: Bool { didSet { alpha = isHighlighted ? 0.62 : 1 } }

    func markForReview(_ cue: ReadingCue) {
        let changed = signal != cue
        signal = cue
        let important = cue == .reserve || cue == .clarify || cue == .pause
        let color = cue.badgeColor
        badge.backgroundColor = color
        badge.image = UIImage(systemName: cue.symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 9, weight: .bold))
        disc.layer.borderColor = color.cgColor
        disc.layer.borderWidth = important ? 1.8 : 0
        layer.shadowOffset = CGSize(width: 0, height: 2)
        layer.shadowColor = color.cgColor
        layer.shadowOpacity = important ? 0.35 : 0
        layer.shadowRadius = 5
        guard changed else { return }
        layer.removeAnimation(forKey: "signal")
        guard important, !UIAccessibility.isReduceMotionEnabled, !ProcessInfo.processInfo.isLowPowerModeEnabled else { return }
        let pulse = CABasicAnimation(keyPath: "shadowOpacity")
        pulse.fromValue = 0.35
        pulse.toValue = 0.74
        pulse.duration = 0.3
        pulse.autoreverses = true
        layer.add(pulse, forKey: "signal")
    }
}

final class StripStatus: UILabel {
    var covered: () -> Bool = { false }
    override var text: String? {
        didSet { isHidden = text?.isEmpty != false || covered() }
    }
}

final class KeyboardStrip: UIStackView {
    let review = NuanceButton()
    let status = StripStatus()
    let suggestions = UIStackView()
    let history = UIButton(type: .system)
    let keyboard = UIButton(type: .system)
    let settings = UIButton(type: .system)
    let undo = UIButton(type: .system)
    private let middle = UIView()
    private var ink = UIColor.label
    private var accent = GlassKey.accentText

    init() {
        super.init(frame: .zero)
        axis = .horizontal
        isLayoutMarginsRelativeArrangement = true
        directionalLayoutMargins = .init(top: 0, leading: 4, bottom: 0, trailing: 4)
        layer.cornerCurve = .continuous
        layer.cornerRadius = 18
        layer.shadowColor = UIColor(red: 0.06, green: 0.19, blue: 0.38, alpha: 1).cgColor
        layer.shadowOpacity = 0.12
        layer.shadowRadius = 4
        layer.shadowOffset = .init(width: 0, height: 2)
        addArrangedSubview(review)
        addArrangedSubview(middle)
        configureMiddle()
        configure(history, "Contexte", "square.3.layers.3d")
        history.accessibilityIdentifier = "NuanceHistory"
        configure(keyboard, "Clavier", "keyboard")
        configure(settings, "Réglages", "slider.horizontal.3")
        keyboard.isHidden = true
        settings.showsMenuAsPrimaryAction = true
        history.accessibilityHint = "Ajouter un échange ou préciser ton intention"
    }

    func applyPalette(_ traits: UITraitCollection) {
        ink = UIColor.label.resolvedColor(with: traits)
        accent = GlassKey.accentText.resolvedColor(with: traits)
        for button in [history, keyboard, settings, undo] {
            button.tintColor = accent
            button.setTitleColor(accent, for: .normal)
        }
        for case let button as UIButton in suggestions.arrangedSubviews {
            button.setTitleColor(ink, for: .normal)
        }
        review.setTitleColor(accent, for: .normal)
        if history.accessibilityValue != nil { history.backgroundColor = accent.withAlphaComponent(0.15) }
        if traits.accessibilityContrast == .high {
            backgroundColor = UIColor.systemBackground.resolvedColor(with: traits)
        } else {
            backgroundColor = traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.12, green: 0.18, blue: 0.27, alpha: 1)
                : UIColor(red: 0.97, green: 0.985, blue: 1, alpha: 1)
        }
    }

    private func configureMiddle() {
        status.covered = { [weak self] in self?.suggestions.isHidden == false || self?.undo.isHidden == false }
        status.accessibilityIdentifier = "NuanceStatus"
        status.numberOfLines = 2
        status.textAlignment = .center
        status.adjustsFontSizeToFitWidth = true
        status.minimumScaleFactor = 0.8
        status.isHidden = true
        suggestions.accessibilityIdentifier = "NuanceSuggestions"
        suggestions.isHidden = true
        suggestions.distribution = .fillEqually
        suggestions.spacing = 1
        undo.tintColor = GlassKey.accentText
        undo.isHidden = true
        undo.titleLabel?.adjustsFontSizeToFitWidth = true
        undo.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        undo.accessibilityLabel = "Annuler le remplacement"
        for child in [status, suggestions, undo] as [UIView] {
            middle.addSubview(child)
            child.translatesAutoresizingMaskIntoConstraints = false
            child.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            NSLayoutConstraint.activate([
                child.topAnchor.constraint(equalTo: middle.topAnchor),
                child.leadingAnchor.constraint(equalTo: middle.leadingAnchor),
                child.trailingAnchor.constraint(equalTo: middle.trailingAnchor),
                child.bottomAnchor.constraint(equalTo: middle.bottomAnchor)
            ])
        }
    }

    required init(coder: NSCoder) { fatalError() }

    private func configure(_ button: UIButton, _ name: String, _ symbol: String) {
        button.accessibilityLabel = name
        button.tintAdjustmentMode = .normal
        button.tintColor = GlassKey.accentText
        button.setImage(UIImage(systemName: symbol), for: .normal)
        button.setPreferredSymbolConfiguration(.init(pointSize: 18, weight: .semibold), forImageIn: .normal)
        addArrangedSubview(button)
        let width = button.widthAnchor.constraint(equalToConstant: 44)
        width.priority = .init(999)
        width.isActive = true
    }

    func mode(panel: Bool, editing: Bool = false) {
        keyboard.isHidden = !panel && !editing
        settings.isHidden = panel || editing
        history.isHidden = editing
    }

    func showContextState(_ label: String?) {
        history.accessibilityValue = label
        history.backgroundColor = label == nil ? .clear : accent.withAlphaComponent(0.15)
        history.layer.cornerRadius = 15
        history.setImage(UIImage(systemName: label == nil ? "square.3.layers.3d" : "square.3.layers.3d.top.filled"), for: .normal)
    }

    func clearWords() {
        guard !suggestions.isHidden || !suggestions.arrangedSubviews.isEmpty else { return }
        suggestions.arrangedSubviews.forEach { $0.removeFromSuperview() }
        suggestions.isHidden = true
        status.isHidden = status.text?.isEmpty != false || !undo.isHidden
    }

    func showWords(_ controls: [UIButton]) {
        clearWords()
        guard undo.isHidden else { return }
        let available = middle.bounds.width
        var widest: CGFloat = 0
        for button in controls.prefix(3) {
            let width = max(widest, button.intrinsicContentSize.width + 8, 44)
            let count = CGFloat(suggestions.arrangedSubviews.count)
            guard width * (count + 1) + count * suggestions.spacing <= available else { continue }
            widest = width
            if count > 0 {
                let divider = UIView()
                divider.backgroundColor = .separator
                divider.isUserInteractionEnabled = false
                button.addSubview(divider)
                divider.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([
                    divider.widthAnchor.constraint(equalToConstant: 0.5),
                    divider.heightAnchor.constraint(equalToConstant: 20),
                    divider.leadingAnchor.constraint(equalTo: button.leadingAnchor),
                    divider.centerYAnchor.constraint(equalTo: button.centerYAnchor)
                ])
            }
            button.setTitleColor(ink, for: .normal)
            suggestions.addArrangedSubview(button)
        }
        suggestions.isHidden = suggestions.arrangedSubviews.isEmpty
        status.isHidden = !suggestions.isHidden || status.text?.isEmpty != false
    }
}
