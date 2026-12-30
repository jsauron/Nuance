import UIKit

// The card owns presentation only. The controller must still check the live
// selection before enabling, previewing or applying a replacement.
@MainActor
final class ReviewPanel: NSObject {
    let scroll = UIScrollView()
    let detail = UILabel()
    let proposal: UIButton = ReviewButton(frame: .zero)
    let keep = UIButton(type: .system)
    let context = UIButton(type: .system)
    var onPreview: ((String) -> Bool)?

    private let badge = UILabel()
    private let source = UILabel()
    private let heading = UIStackView()
    private let phrase = UILabel()
    private let arrow = UIImageView(image: UIImage(systemName: "arrow.up.right"))
    private let replace = UILabel()
    private let content = UIStackView()
    private let command = UIStackView()
    private let divider = UIView()
    private let hint = UILabel()
    var focusTarget: UIView { hint.isHidden ? (proposal.isEnabled ? proposal : detail) : hint }
    private let explanation = UILabel()
    private let explain = UIButton(type: .system)
    private let another = UIButton(type: .system)
    private let actions = UIStackView()
    private let card = UIStackView()
    private lazy var inset = card.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 13)
    private lazy var buttonHeight = proposal.heightAnchor.constraint(greaterThanOrEqualToConstant: 48)
    private var compact = false
    private var showingLocal = false
    private lazy var presentationTraits = scroll.traitCollection
    private var otherVersion: (text: String, origin: String)?
    private var accent = GlassKey.accentText
    private var foreground = UIColor.label

    override init() {
        super.init()
        configureLabels()
        configureActions()
        configureProposal()
        for item in [heading, hint, detail, proposal, keep, divider, actions, explanation] as [UIView] {
            card.addArrangedSubview(item)
        }
        card.axis = .vertical
        card.spacing = 10
        for item in [proposal, hint, keep, divider] as [UIView] { card.setCustomSpacing(1, after: item) }
        card.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(card)
        scroll.backgroundColor = .clear
        NSLayoutConstraint.activate([
            inset,
            card.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -10),
            card.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 13),
            card.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -13),
            card.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -26)
        ])
        clear()
        applyPalette(scroll.traitCollection)
    }
}

extension ReviewPanel {
    // The reading surface can cover the toolbar without resizing the key grid.
    // It must be a sibling of the keyboard's root for the whole card to receive taps.
    func mount(_ surface: UIStackView, in host: UIView, above grid: UIView) {
        host.addSubview(surface)
        surface.axis = .vertical
        surface.spacing = 4
        surface.translatesAutoresizingMaskIntoConstraints = false
        let normal = surface.topAnchor.constraint(equalTo: grid.topAnchor)
        normal.priority = .init(999)
        NSLayoutConstraint.activate([
            normal, surface.leadingAnchor.constraint(equalTo: grid.leadingAnchor),
            surface.trailingAnchor.constraint(equalTo: grid.trailingAnchor),
            surface.bottomAnchor.constraint(equalTo: grid.bottomAnchor)
        ])
    }

    func embed(in panel: UIVisualEffectView) {
        panel.accessibilityIdentifier = "NuanceReviewPanel"
        panel.clipsToBounds = true
        panel.layer.cornerRadius = 20
        panel.layer.cornerCurve = .continuous
        panel.layer.borderWidth = 1
        panel.contentView.addSubview(scroll)
        scroll.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: panel.contentView.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: panel.contentView.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: panel.contentView.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: panel.contentView.trailingAnchor)
        ])
    }

    // The controller knows the keyboard appearance even before the card has a window.
    func applyPalette(_ traits: UITraitCollection) {
        presentationTraits = traits
        updateLayout(traits)
        accent = GlassKey.accentText.resolvedColor(with: traits)
        foreground = UIColor.label.resolvedColor(with: traits)
        detail.textColor = heading.isHidden ? foreground : accent
        hint.textColor = accent
        explanation.textColor = foreground
        source.textColor = foreground.withAlphaComponent(traits.accessibilityContrast == .high ? 1 : 0.74)
        phrase.textColor = proposal.isEnabled ? .white : foreground
        divider.backgroundColor = UIColor.separator.resolvedColor(with: traits)
        proposal.layer.borderColor = accent.withAlphaComponent(0.5).cgColor
        for control in [keep, explain, another, context] {
            control.tintColor = accent
            control.setTitleColor(accent, for: .normal)
        }
    }

    private func configureLabels() {
        // The controller observes Dynamic Type. Use the same traits for fonts and
        // geometry, even before the card has inherited the host window's traits.
        for label in [detail, hint, phrase, explanation, source, badge] { label.numberOfLines = 0 }
        detail.accessibilityIdentifier = "NuanceReviewText"
        detail.heightAnchor.constraint(greaterThanOrEqualToConstant: 26).isActive = true
        hint.textAlignment = .natural
        hint.accessibilityIdentifier = "NuanceSelectionHint"
        explanation.accessibilityIdentifier = "NuanceExplanation"
        source.accessibilityIdentifier = "NuanceReviewSource"
        source.textAlignment = .right
        badge.textColor = .white
        badge.textAlignment = .center
        badge.layer.cornerRadius = 11
        badge.clipsToBounds = true
        badge.setContentHuggingPriority(.required, for: .horizontal)
        badge.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        source.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let minimum = badge.heightAnchor.constraint(greaterThanOrEqualToConstant: 23)
        minimum.priority = .defaultHigh
        minimum.isActive = true
        heading.alignment = .center
        heading.spacing = 8
        heading.addArrangedSubview(badge)
        heading.addArrangedSubview(source)
    }

    private func configureActions() {
        keep.accessibilityIdentifier = "NuanceKeep"
        keep.accessibilityHint = "Revenir au clavier sans modifier le message"
        context.accessibilityIdentifier = "NuanceReviewContext"
        context.setTitle(" Contexte", for: .normal)
        context.accessibilityLabel = "Contexte"
        context.setImage(UIImage(systemName: "square.3.layers.3d"), for: .normal)
        let line = divider.heightAnchor.constraint(equalToConstant: 0.5)
        line.priority = .defaultHigh
        line.isActive = true
        actions.distribution = .fillEqually
        for control in [keep, explain, another, context] {
            control.titleLabel?.numberOfLines = 0
            control.titleLabel?.textAlignment = .center
            let minimum = control.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
            minimum.priority = .defaultHigh
            minimum.isActive = true
            if control !== keep { actions.addArrangedSubview(control) }
        }
        explain.accessibilityIdentifier = "NuanceWhy"
        another.accessibilityIdentifier = "NuanceVariant"
        explain.addAction(UIAction { [weak self] _ in self?.toggleDetails() }, for: .touchUpInside)
        another.addAction(UIAction { [weak self] _ in self?.previewOtherVersion() }, for: .touchUpInside)
    }

    private func configureProposal() {
        proposal.accessibilityIdentifier = "NuanceProposal"
        proposal.layer.cornerRadius = 16
        proposal.layer.cornerCurve = .continuous
        proposal.clipsToBounds = true
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(held(_:)))
        hold.cancelsTouchesInView = true
        proposal.addGestureRecognizer(hold)
        phrase.isAccessibilityElement = false
        arrow.tintColor = .white
        arrow.contentMode = .scaleAspectFit
        replace.text = "Remplacer"
        command.accessibilityIdentifier = "NuanceReplaceCommand"
        replace.textColor = .white
        replace.textAlignment = .right
        replace.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        replace.setContentCompressionResistancePriority(.required, for: .horizontal)
        replace.isAccessibilityElement = false
        command.spacing = 5
        arrow.setContentHuggingPriority(.required, for: .horizontal)
        command.alignment = .center
        command.addArrangedSubview(replace)
        command.addArrangedSubview(arrow)
        content.addArrangedSubview(phrase)
        content.addArrangedSubview(command)
        content.alignment = .center
        content.spacing = 10
        content.isUserInteractionEnabled = false
        content.translatesAutoresizingMaskIntoConstraints = false
        proposal.addSubview(content)
        buttonHeight.priority = .defaultHigh
        let bottom = content.bottomAnchor.constraint(equalTo: proposal.bottomAnchor, constant: -10)
        bottom.priority = .init(999)
        let arrowWidth = arrow.widthAnchor.constraint(equalToConstant: 16)
        arrowWidth.priority = .defaultHigh
        NSLayoutConstraint.activate([
            buttonHeight, bottom, arrowWidth,
            content.topAnchor.constraint(equalTo: proposal.topAnchor, constant: 10),
            content.leadingAnchor.constraint(equalTo: proposal.leadingAnchor, constant: 12),
            content.trailingAnchor.constraint(equalTo: proposal.trailingAnchor, constant: -12)
        ])
    }
}

extension ReviewPanel {
    func clear() {
        otherVersion = nil
        showingLocal = false
        badge.text = nil
        source.text = nil
        hint.text = nil
        phrase.text = nil
        explanation.text = nil
        detail.attributedText = nil
        detail.text = nil
        detail.textColor = foreground
        detail.isHidden = false
        proposal.isEnabled = false
        command.isHidden = true
        keep.accessibilityValue = nil
        source.accessibilityValue = nil
        proposal.accessibilityLabel = nil
        proposal.accessibilityHint = nil
        for element in [heading, proposal, actions, hint, explanation, keep, divider] as [UIView] {
            element.isHidden = true
        }
    }

    func fit(height: CGFloat) {
        let tight = height > 0 && height < 235
        guard tight != compact else { return }
        compact = tight
        inset.constant = tight ? 5 : 13
        card.spacing = tight ? 3 : 10
        buttonHeight.constant = tight ? 44 : 48
        for item in [proposal, hint, keep, divider] as [UIView] { card.setCustomSpacing(tight ? 0 : 1, after: item) }
        updateLayout(presentationTraits)
    }

    private func updateLayout(_ traits: UITraitCollection) {
        let large = traits.preferredContentSizeCategory.isAccessibilityCategory
        // At accessibility sizes put the advice first. The source remains
        // available below the actions, without limiting the user's font size.
        if (card.arrangedSubviews.first === heading) == large {
            card.removeArrangedSubview(heading)
            card.insertArrangedSubview(heading, at: large ? card.arrangedSubviews.count : 0)
        }
        heading.axis = large ? .vertical : .horizontal
        heading.alignment = large ? .leading : .center
        source.textAlignment = large ? .left : .right
        actions.axis = large ? .vertical : .horizontal
        let stack = large || (phrase.text?.count ?? 0) > 34
        content.axis = stack ? .vertical : .horizontal
        content.alignment = stack ? .fill : .center
        let body: UIFont.TextStyle = compact ? .subheadline : .callout
        detail.font = .preferredFont(forTextStyle: heading.isHidden ? .footnote : body, compatibleWith: traits)
        phrase.font = .preferredFont(forTextStyle: .headline, compatibleWith: traits)
        hint.font = .preferredFont(forTextStyle: .headline, compatibleWith: traits)
        explanation.font = .preferredFont(forTextStyle: .subheadline, compatibleWith: traits)
        source.font = .preferredFont(forTextStyle: .caption1, compatibleWith: traits)
        badge.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(
            for: .systemFont(ofSize: 12, weight: .semibold), compatibleWith: traits)
        replace.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
            for: .systemFont(ofSize: 13, weight: .semibold), compatibleWith: traits)
        for control in [keep, explain, another, context] {
            control.titleLabel?.font = .preferredFont(forTextStyle: .subheadline, compatibleWith: traits)
        }
    }

    func display(_ advice: Advice, alternative: Advice?, draft: String, options: ReviewContext,
                 passage: String?, elapsed: TimeInterval? = nil, turns: [Turn] = []) -> String {
        clear()
        let text = ReviewPresentation(advice: advice, draft: draft, options: options, passage: passage,
                                      turns: turns, alternative: alternative)
        heading.isHidden = false
        badge.text = "  " + text.kind.rawValue + "  "
        badge.backgroundColor = text.kind.ink
        source.text = advice.source
        if let elapsed { source.accessibilityValue = elapsed < 1 ? "\(Int(elapsed * 1000)) ms" : String(format: "%.1f s", elapsed) }
        detail.textColor = accent
        detail.text = text.reason
        explanation.text = text.more
        explain.isHidden = text.more.isEmpty
        explain.setTitle("Pourquoi ?", for: .normal)
        otherVersion = text.alternative.map { ($0, text.localOrigin) }
        another.isHidden = otherVersion == nil
        another.setTitle("Version locale", for: .normal)
        actions.isHidden = false
        divider.isHidden = false
        keep.isHidden = false
        keep.setTitle(text.rewrite.isEmpty ? "Retour au clavier" : "Garder mes mots", for: .normal)
        if !text.rewrite.isEmpty {
            phrase.text = text.rewrite
            proposal.accessibilityLabel = text.rewrite
            proposal.isHidden = false
        }
        updateLayout(presentationTraits)
        scroll.contentOffset = .zero
        return text.rewrite
    }

    func enableReplacement() {
        hint.isHidden = true
        scroll.contentOffset = .zero
        phrase.textColor = .white
        proposal.layer.borderWidth = 0
        command.isHidden = false
        proposal.isEnabled = true
        proposal.accessibilityHint = "Remplacer la sélection par cette phrase"
    }

    func requireSelection(ambiguous: Bool, partial: Bool = false) {
        proposal.isEnabled = false
        proposal.accessibilityHint = nil
        phrase.textColor = foreground
        command.isHidden = true
        proposal.layer.borderWidth = 1
        hint.isHidden = false
        scroll.contentOffset = .zero
        if ambiguous { hint.text = "Sélectionne un extrait plus court puis touche Nuance." }
        else if partial { hint.text = "Sélectionne tout le passage relu." }
        else { hint.text = "Sélectionne le passage à remplacer." }
    }

    func didCopy() {
        if !hint.isHidden { hint.text = "Copie locale · colle dans la sélection" }
    }

    @objc private func held(_ recognizer: UILongPressGestureRecognizer) {
        guard recognizer.state == .began else { return }
        if otherVersion != nil { previewOtherVersion() }
        else { toggleDetails() }
    }

    private func previewOtherVersion() {
        guard !proposal.isHidden, let next = otherVersion, let current = phrase.text,
              let origin = source.text, onPreview?(next.text) == true else { return }
        otherVersion = (current, origin)
        showingLocal.toggle()
        phrase.text = next.text
        proposal.accessibilityLabel = next.text
        source.text = next.origin
        another.setTitle(showingLocal ? "Version Apple" : "Version locale", for: .normal)
        updateLayout(presentationTraits)
        scroll.contentOffset = .zero
        UIAccessibility.post(notification: .layoutChanged, argument: proposal)
    }

    @discardableResult func toggleDetails(animated: Bool = true) -> Bool {
        guard !actions.isHidden, !explain.isHidden else { return false }
        explanation.isHidden.toggle()
        explain.setTitle(explanation.isHidden ? "Pourquoi ?" : "Moins de détails", for: .normal)
        scroll.layoutIfNeeded()
        let target: UIView = explanation.isHidden ? detail : explanation
        if explanation.isHidden { scroll.contentOffset = .zero }
        else { scroll.scrollRectToVisible(target.convert(target.bounds, to: scroll), animated: animated && !UIAccessibility.isReduceMotionEnabled) }
        UIAccessibility.post(notification: .layoutChanged, argument: target)
        return true
    }
}

private final class ReviewButton: UIButton {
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

private extension ReviewPresentation.Kind {
    var ink: UIColor {
        switch self {
        case .keep: return UIColor(red: 0, green: 0.40, blue: 0.29, alpha: 1)
        case .pause: return UIColor(red: 0.72, green: 0.04, blue: 0.16, alpha: 1)
        case .proposal: return UIColor(red: 0.01, green: 0.29, blue: 0.63, alpha: 1)
        case .review: return UIColor(red: 0.66, green: 0.25, blue: 0, alpha: 1)
        }
    }
}
