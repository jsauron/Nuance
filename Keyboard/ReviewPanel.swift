import UIKit

// The card owns presentation only. The controller must still check the live
// selection before enabling, previewing or applying a replacement.
@MainActor
final class ReviewPanel: NSObject {
    let scroll = UIScrollView()
    let detail = UILabel()
    let proposal: UIButton = ReviewButton(frame: .zero)
    var onPreview: ((String) -> Bool)?

    private let badge = UILabel()
    private let source = UILabel()
    private let heading = UIStackView()
    private let phrase = UILabel()
    private let arrow = UIImageView(image: UIImage(systemName: "arrow.up.right"))
    private let hint = UILabel()
    private let explanation = UILabel()
    private let explain = UIButton(type: .system)
    private let another = UIButton(type: .system)
    private let actions = UIStackView()
    private var otherVersion: (text: String, origin: String)?
    private var accent = GlassKey.accentText
    private var foreground = UIColor.label

    override init() {
        super.init()
        configureLabels()
        configureActions()
        configureProposal()
        let card = UIStackView(arrangedSubviews: [heading, detail, hint, proposal, actions, explanation])
        card.axis = .vertical
        card.spacing = 8
        card.setCustomSpacing(2, after: proposal)
        card.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(card)
        scroll.backgroundColor = .clear
        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 10),
            card.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -10),
            card.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 13),
            card.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -13),
            card.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -26)
        ])
        clear()
        applyPalette(scroll.traitCollection)
    }

    // The controller knows the keyboard appearance even before the card has a window.
    func applyPalette(_ traits: UITraitCollection) {
        accent = GlassKey.accentText.resolvedColor(with: traits)
        foreground = UIColor.label.resolvedColor(with: traits)
        detail.textColor = heading.isHidden ? foreground : accent
        hint.textColor = accent
        explanation.textColor = foreground
        source.textColor = foreground.withAlphaComponent(traits.accessibilityContrast == .high ? 1 : 0.74)
        phrase.textColor = proposal.isEnabled ? .white : foreground
        for control in [explain, another] {
            control.tintColor = accent
            control.setTitleColor(accent, for: .normal)
        }
    }

    private func configureLabels() {
        for label in [detail, hint, phrase, explanation, source, badge] {
            label.numberOfLines = 0
            label.adjustsFontForContentSizeCategory = true
        }
        detail.accessibilityIdentifier = "NuanceReviewText"
        detail.heightAnchor.constraint(greaterThanOrEqualToConstant: 26).isActive = true
        hint.font = .preferredFont(forTextStyle: .footnote)
        hint.accessibilityIdentifier = "NuanceSelectionHint"
        explanation.font = .preferredFont(forTextStyle: .subheadline)
        explanation.accessibilityIdentifier = "NuanceExplanation"
        source.accessibilityIdentifier = "NuanceReviewSource"
        source.font = .preferredFont(forTextStyle: .caption1)
        source.textAlignment = .right
        badge.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(for: .systemFont(ofSize: 12, weight: .semibold))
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
        actions.distribution = .fillEqually
        for control in [explain, another] {
            control.titleLabel?.font = .preferredFont(forTextStyle: .subheadline)
            control.titleLabel?.adjustsFontForContentSizeCategory = true
            control.titleLabel?.numberOfLines = 0
            control.titleLabel?.textAlignment = .center
            let minimum = control.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
            minimum.priority = .defaultHigh
            minimum.isActive = true
            actions.addArrangedSubview(control)
        }
        explain.accessibilityIdentifier = "NuanceWhy"
        another.accessibilityIdentifier = "NuanceVariant"
        explain.addAction(UIAction { [weak self] _ in self?.toggleDetails() }, for: .touchUpInside)
        another.addAction(UIAction { [weak self] _ in self?.previewOtherVersion() }, for: .touchUpInside)
    }

    private func configureProposal() {
        proposal.accessibilityIdentifier = "NuanceProposal"
        proposal.layer.cornerRadius = 19
        proposal.layer.cornerCurve = .continuous
        proposal.clipsToBounds = true
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(held(_:)))
        hold.cancelsTouchesInView = true
        proposal.addGestureRecognizer(hold)
        phrase.font = .preferredFont(forTextStyle: .headline)
        phrase.isAccessibilityElement = false
        arrow.tintColor = .white
        arrow.contentMode = .scaleAspectFit
        let content = UIStackView(arrangedSubviews: [phrase, arrow])
        content.spacing = 10
        content.isUserInteractionEnabled = false
        content.translatesAutoresizingMaskIntoConstraints = false
        proposal.addSubview(content)
        let minimum = proposal.heightAnchor.constraint(greaterThanOrEqualToConstant: 46)
        minimum.priority = .defaultHigh
        let bottom = content.bottomAnchor.constraint(equalTo: proposal.bottomAnchor, constant: -10)
        bottom.priority = .init(999)
        let arrowWidth = arrow.widthAnchor.constraint(equalToConstant: 20)
        arrowWidth.priority = .defaultHigh
        NSLayoutConstraint.activate([
            minimum, bottom, arrowWidth,
            content.topAnchor.constraint(equalTo: proposal.topAnchor, constant: 10),
            content.leadingAnchor.constraint(equalTo: proposal.leadingAnchor, constant: 12),
            content.trailingAnchor.constraint(equalTo: proposal.trailingAnchor, constant: -12)
        ])
    }

    func clear() {
        otherVersion = nil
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
        proposal.accessibilityLabel = nil
        proposal.accessibilityHint = nil
        for element in [heading, proposal, actions, hint, explanation] as [UIView] {
            element.isHidden = true
        }
    }

    func display(_ advice: Advice, alternative: Advice?, draft: String, options: ReviewContext,
                 passage: String?) -> String {
        clear()
        let text = ReviewPresentation(advice: advice, draft: draft, options: options, passage: passage)
        let large = scroll.traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        heading.axis = large ? .vertical : .horizontal
        heading.alignment = large ? .leading : .center
        source.textAlignment = large ? .left : .right
        actions.axis = large ? .vertical : .horizontal
        heading.isHidden = false
        badge.text = "  " + text.title + "  "
        badge.backgroundColor = text.color
        source.text = advice.source
        detail.font = .preferredFont(forTextStyle: .callout)
        detail.textColor = accent
        detail.text = text.reason
        explanation.text = text.more
        explain.isHidden = text.more.isEmpty
        explain.setTitle("Pourquoi ?", for: .normal)
        if let alternative, text.permits(alternative, for: draft, options: options) {
            otherVersion = (alternative.rewrite, text.localOrigin)
        }
        another.isHidden = otherVersion == nil
        another.setTitle("Autre version", for: .normal)
        actions.isHidden = explain.isHidden && another.isHidden
        if !text.rewrite.isEmpty {
            phrase.text = text.rewrite
            proposal.accessibilityLabel = text.rewrite
            proposal.isHidden = false
        }
        scroll.contentOffset = .zero
        return text.rewrite
    }

    func enableReplacement() {
        hint.isHidden = true
        phrase.textColor = .white
        arrow.isHidden = false
        proposal.isEnabled = true
        proposal.accessibilityHint = "Remplacer la sélection par cette phrase"
    }

    func requireSelection(ambiguous: Bool) {
        proposal.isEnabled = false
        proposal.accessibilityHint = nil
        phrase.textColor = foreground
        arrow.isHidden = true
        hint.isHidden = false
        hint.text = ambiguous ? "Sélectionne un extrait plus court puis touche Nuance." : "Sélectionne le passage à remplacer."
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
        phrase.text = next.text
        proposal.accessibilityLabel = next.text
        source.text = next.origin
        scroll.contentOffset = .zero
        UIAccessibility.post(notification: .layoutChanged, argument: proposal)
    }

    func toggleDetails() {
        guard !actions.isHidden, !explain.isHidden else { return }
        explanation.isHidden.toggle()
        explain.setTitle(explanation.isHidden ? "Pourquoi ?" : "Moins de détails", for: .normal)
        scroll.layoutIfNeeded()
        let target: UIView = explanation.isHidden ? detail : explanation
        if explanation.isHidden { scroll.contentOffset = .zero }
        else { scroll.scrollRectToVisible(target.convert(target.bounds, to: scroll), animated: !UIAccessibility.isReduceMotionEnabled) }
        UIAccessibility.post(notification: .layoutChanged, argument: target)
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

// Draw only an action the engine actually returned. Never turn cosmetic
// punctuation into a replacement or infer a new level of intimacy.
private struct ReviewPresentation {
    let title: String
    let color: UIColor
    let reason: String
    let more: String
    let rewrite: String
    let origin: String

    var localOrigin: String {
        origin == "IA locale · Apple" ? "Conseil IA Apple · Variante locale" : "Règles locales · sans IA"
    }

    init(advice: Advice, draft: String, options: ReviewContext, passage: String?) {
        origin = advice.source
        let keep = advice.counsel.hasPrefix("Conserver · ")
        let privateNote = !options.situation.isEmpty && origin.contains("sans IA")
        let candidate = advice.rewrite
        let admissible = !keep && (1 ... 2000).contains(candidate.count) &&
            !candidate.contains(where: \.isNewline) && ReviewGuard.changesMeaningfulWords(candidate, draft: draft)
        rewrite = admissible ? candidate : ""
        (title, color) = Self.badge(advice, keep: keep, proposed: admissible)

        let tip = advice.counsel.replacingOccurrences(of: #"^(Conserver|Reformuler|Attendre) · "#,
                                                      with: "", options: .regularExpression)
        let split = tip.range(of: #"[.!?…](?=\s)"#, options: .regularExpression)
        let preview = split.map { String(tip[..<$0.upperBound]) } ?? tip
        let rest = split.map { String(tip[$0.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines) } ?? ""
        let caveat = privateNote ? "Contexte libre non interprété." : ""
        reason = [preview, caveat].filter { !$0.isEmpty }.joined(separator: " ")
        more = [passage.map { "« " + $0 + " »" } ?? "", rest].filter { !$0.isEmpty }.joined(separator: "\n")
    }

    private static func badge(_ advice: Advice, keep: Bool, proposed: Bool) -> (String, UIColor) {
        if keep { return ("Garder mes mots", UIColor(red: 0, green: 0.40, blue: 0.29, alpha: 1)) }
        if advice.counsel.hasPrefix("Attendre · ") {
            return ("Pause", UIColor(red: 0.72, green: 0.04, blue: 0.16, alpha: 1))
        }
        if proposed { return ("Suggestion", UIColor(red: 0.01, green: 0.29, blue: 0.63, alpha: 1)) }
        return ("À relire", UIColor(red: 0.66, green: 0.25, blue: 0, alpha: 1))
    }

    // An optional second version must be the local candidate computed for
    // this exact draft before Apple returned a distinct first suggestion.
    func permits(_ other: Advice, for draft: String, options: ReviewContext) -> Bool {
        let value = other.rewrite
        guard !rewrite.isEmpty, options.isEmpty, other.source.hasPrefix("Règles locales"),
              origin == "IA locale · Apple" || origin == "Conseil local · Variante IA Apple",
              (1 ... 2000).contains(value.count), !other.counsel.hasPrefix("Conserver · "),
              LocalReview.words(rewrite) != LocalReview.words(value) else { return false }
        return ReviewGuard.changesMeaningfulWords(value, draft: draft) &&
            ReviewGuard.safeRewrite(value, draft: draft) &&
            ReviewGuard.privateOutput(value, draft: draft, sources: [])
    }
}
