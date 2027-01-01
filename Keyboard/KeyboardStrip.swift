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
    // UX05 uses a distinct mark for the keyboard. Draw once per extension,
    // independently of the host application's quotation-mark icon.
    private static let keyboardMark: UIImage = {
        let size = CGSize(width: 37, height: 37)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        return UIGraphicsImageRenderer(size: size, format: format).image { output in
            let ctx = output.cgContext
            ctx.addEllipse(in: CGRect(origin: .zero, size: size))
            ctx.clip()
            let colors = [UIColor(red: 0.74, green: 0.93, blue: 1, alpha: 1),
                          UIColor(red: 0.15, green: 0.55, blue: 1, alpha: 1),
                          UIColor(red: 0, green: 0.28, blue: 0.75, alpha: 1),
                          UIColor(red: 0, green: 0.56, blue: 1, alpha: 1)]
            let rgb = CGColorSpaceCreateDeviceRGB()
            if let blue = CGGradient(colorsSpace: rgb, colors: colors.map(\.cgColor) as CFArray,
                                     locations: [0, 0.35, 0.72, 1]) {
                ctx.drawLinearGradient(blue, start: CGPoint(x: 10, y: -2), end: CGPoint(x: 26, y: 40),
                                       options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
            let glow = UIColor(red: 0.47, green: 0.98, blue: 1, alpha: 1)
            if let light = CGGradient(colorsSpace: rgb, colors: [glow.cgColor, glow.withAlphaComponent(0).cgColor] as CFArray,
                                      locations: [0, 1]) {
                let center = CGPoint(x: 15.5, y: 41)
                ctx.drawRadialGradient(light, startCenter: center, startRadius: 2, endCenter: center, endRadius: 20, options: .drawsBeforeStartLocation)
            }
            ctx.translateBy(x: 7, y: 7)
            ctx.scaleBy(x: 23.0 / 24, y: 23.0 / 24)
            ctx.setStrokeColor(UIColor.white.cgColor)
            ctx.setLineWidth(2.2)
            ctx.setLineJoin(.round)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: 3, y: 21))
            ctx.addArc(center: CGPoint(x: 11.6, y: 11.7), radius: 9, startAngle: 2.55, endAngle: 8.15, clockwise: false)
            ctx.closePath()
            for y in [10, 14] {
                ctx.move(to: CGPoint(x: 8, y: y))
                ctx.addLine(to: CGPoint(x: 16, y: y))
            }
            ctx.strokePath()
        }
    }()
    private let disc = UIImageView()
    private let badge = UIImageView()
    private let halo = CAShapeLayer()
    private let badgeFill = CAShapeLayer()
    private(set) var signal = ReadingCue.neutral
    private var narrow: NSLayoutConstraint!
    private var wide: NSLayoutConstraint!

    init() {
        super.init(frame: .zero)
        accessibilityLabel = "Nuance"
        accessibilityHint = "Relire le passage sélectionné ou le texte visible"
        disc.image = Self.keyboardMark
        disc.contentMode = .center
        disc.isUserInteractionEnabled = false
        badge.accessibilityIdentifier = "NuanceSignalBadge"
        badge.contentMode = .center
        badge.tintColor = .white
        halo.lineWidth = 2
        halo.fillColor = nil
        disc.layer.addSublayer(halo)
        badgeFill.lineWidth = 2
        badgeFill.strokeColor = UIColor.white.cgColor
        badgeFill.path = UIBezierPath(ovalIn: CGRect(x: 1, y: 1, width: 20, height: 20)).cgPath
        addSubview(disc)
        layer.addSublayer(badgeFill)
        addSubview(badge)
        titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        titleLabel?.adjustsFontSizeToFitWidth = true
        titleLabel?.minimumScaleFactor = 0.74
        setTitleColor(GlassKey.accentText, for: .normal)
        narrow = widthAnchor.constraint(equalToConstant: 52)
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
        badgeFill.isHidden = expanded
        if expanded { narrow.isActive = false; wide.isActive = true }
        else { wide.isActive = false; narrow.isActive = true }
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let size = min(43, max(0, bounds.height - 2))
        disc.frame = CGRect(x: (bounds.width - size) / 2, y: (bounds.height - size) / 2, width: size, height: size)
        badge.frame = CGRect(x: min(bounds.width - 22, disc.frame.maxX - 16),
                             y: max(0, disc.frame.minY - 6), width: 22, height: 22)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if halo.bounds != disc.bounds {
            halo.frame = disc.bounds
            halo.path = UIBezierPath(ovalIn: disc.bounds.insetBy(dx: 1, dy: 1)).cgPath
        }
        badgeFill.frame = badge.frame
        CATransaction.commit()
        layer.shadowPath = disc.isHidden ? nil : UIBezierPath(ovalIn: disc.frame).cgPath
    }

    override var isHighlighted: Bool { didSet { alpha = isHighlighted ? 0.62 : 1 } }

    func markForReview(_ cue: ReadingCue, showsBadge: Bool = true) {
        let changed = signal != cue
        signal = cue
        let important = cue == .reserve || cue == .clarify || cue == .pause
        let color = cue.badgeColor
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        badgeFill.isHidden = !showsBadge || disc.isHidden
        badge.isHidden = badgeFill.isHidden
        badgeFill.fillColor = color.cgColor
        badge.image = UIImage(systemName: cue.symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .bold))
        let ring = cue == .pause ? UIColor(red: 1, green: 0.19, blue: 0.33, alpha: 1) : UIColor.systemOrange
        halo.strokeColor = important ? ring.cgColor : nil
        CATransaction.commit()
        layer.shadowOffset = CGSize(width: 0, height: important ? 0 : 2)
        layer.shadowColor = (important ? ring : UIColor.systemBlue).cgColor
        layer.shadowOpacity = important ? 0.52 : 0.16
        layer.shadowRadius = important ? 5 : 2
        guard changed else { return }
        layer.removeAnimation(forKey: "signal")
        guard important, !UIAccessibility.isReduceMotionEnabled, !ProcessInfo.processInfo.isLowPowerModeEnabled else { return }
        let pulse = CABasicAnimation(keyPath: "shadowOpacity")
        pulse.fromValue = layer.shadowOpacity
        pulse.toValue = 0.74
        pulse.duration = 0.3
        pulse.autoreverses = true
        layer.add(pulse, forKey: "signal")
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
    let autoPause = UIButton(type: .system)
    let autoProposal = AutoBanner()
    private var selectionReady = false
    private let middle = UIView()
    private let cueLabel = UILabel()
    private var ink = UIColor.label
    private var accent = GlassKey.accentText
    private var palette = UITraitCollection()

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
        configurePause()
        configure(history, "Contexte", "square.3.layers.3d")
        history.accessibilityIdentifier = "NuanceHistory"
        configure(keyboard, "Clavier", "keyboard")
        configure(settings, "Réglages", "slider.horizontal.3")
        keyboard.isHidden = true
        settings.showsMenuAsPrimaryAction = true
        history.accessibilityHint = "Ajouter un échange ou préciser ton intention"
    }

    func applyPalette(_ traits: UITraitCollection) {
        palette = traits
        cueLabel.textColor = review.signal.ink.resolvedColor(with: traits)
        ink = UIColor.label.resolvedColor(with: traits)
        accent = GlassKey.accentText.resolvedColor(with: traits)
        autoProposal.previewInk = accent
        for button in [history, keyboard, settings, undo, autoPause] {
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
        status.covered = { [weak self] in self?.statusCovered == true }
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
        for child in [status, suggestions, undo, autoProposal] as [UIView] {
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
        cueLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        cueLabel.accessibilityIdentifier = "NuanceSignalCaption"
        cueLabel.textAlignment = .center
        cueLabel.isAccessibilityElement = false // The button already speaks the full cue.
        cueLabel.isHidden = true
        cueLabel.translatesAutoresizingMaskIntoConstraints = false
        middle.addSubview(cueLabel)
        NSLayoutConstraint.activate([
            cueLabel.leadingAnchor.constraint(equalTo: middle.leadingAnchor),
            cueLabel.trailingAnchor.constraint(equalTo: middle.trailingAnchor),
            cueLabel.topAnchor.constraint(equalTo: middle.topAnchor, constant: 2)
        ])
    }

    // Keep the short action above completions without moving touch targets.
    func showSignal(_ signal: ReadingCue) {
        review.markForReview(signal)
        refreshCaption()
    }
    private func refreshCaption() {
        let signal = review.signal
        let visible = signal != .neutral && !suggestions.isHidden && undo.isHidden
        cueLabel.isHidden = !visible
        cueLabel.text = visible ? signal.bannerTitle : nil
        cueLabel.textColor = signal.ink.resolvedColor(with: palette)
        for case let option as UIButton in suggestions.arrangedSubviews {
            option.contentVerticalAlignment = visible ? .bottom : .center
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
        if panel || editing { showAuto(nil) }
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
        cueLabel.isHidden = true
        status.isHidden = status.text?.isEmpty != false || statusCovered
    }

    func showWords(_ controls: [UIButton]) {
        clearWords()
        guard undo.isHidden, autoProposal.isHidden else { return }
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
        refreshCaption()
        status.isHidden = !suggestions.isHidden || status.text?.isEmpty != false
    }
}

extension KeyboardStrip {
    func showUndo() {
        showAuto(nil)
        selectionReady = false
        undo.setTitle("✓ Remplacé · Annuler", for: .normal)
        undo.accessibilityHint = "Sélectionne à nouveau la phrase puis touche Annuler"
        undo.isHidden = false
        status.isHidden = true
    }
    func refreshUndo(_ state: SelectionUndo, current: DraftSnapshot, now: TimeInterval) -> Bool {
        guard state.mayKeep(current, now: now) else { return false }
        let ready = state.restoration(current, now: now) != nil
        if ready != selectionReady {
            selectionReady = ready
            undo.setTitle(ready ? "Annuler le remplacement" : "Resélectionne la phrase", for: .normal)
            undo.accessibilityHint = ready ? "Restaurer le passage d’origine" : "Sélectionne à nouveau la phrase puis touche Annuler"
        }
        return true
    }
}
