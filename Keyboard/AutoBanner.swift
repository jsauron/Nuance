import UIKit

final class StripStatus: UILabel {
    var covered: () -> Bool = { false }
    override var text: String? {
        didSet { isHidden = text?.isEmpty != false || covered() }
    }
}

extension KeyboardStrip {
    var statusCovered: Bool { !suggestions.isHidden || !undo.isHidden || !autoProposal.isHidden }

    var autoEnabled: Bool {
        get { !autoPause.isHidden }
        set {
            if !newValue { showAuto(nil) }
            if autoPause.isHidden == newValue { autoPause.isHidden = !newValue }
        }
    }

    func configurePause() {
        var style = UIButton.Configuration.plain()
        style.image = UIImage(systemName: "pause.circle.fill")
        style.preferredSymbolConfigurationForImage = .init(pointSize: 17, weight: .medium)
        style.imagePlacement = .top
        style.imagePadding = 1
        style.contentInsets = .zero
        var title = AttributedString("OpenAI")
        title.font = .systemFont(ofSize: 11, weight: .semibold)
        style.attributedTitle = title
        autoPause.configuration = style
        autoPause.accessibilityIdentifier = "NuanceAutoPause"
        autoPause.accessibilityLabel = "Suspendre l’analyse automatique OpenAI"
        autoPause.accessibilityHint = "Arrête les envois automatiques des deux claviers Nuance"
        autoPause.isHidden = true
        addArrangedSubview(autoPause)
        let width = autoPause.widthAnchor.constraint(equalToConstant: 50)
        width.priority = .init(999)
        width.isActive = true
    }

    func showAuto(_ text: String?, ready: Bool = false) {
        guard autoEnabled, undo.isHidden, let text, !text.isEmpty else {
            guard !autoProposal.isHidden else { return }
            autoProposal.display(nil, ready: false)
            status.isHidden = statusCovered || status.text?.isEmpty != false
            return
        }
        clearWords()
        status.isHidden = true
        autoProposal.display(text, ready: ready)
    }

    var autoCanReplace: Bool { autoProposal.ready && autoProposal.isEnabled && !autoNeedsExpansion }

    var autoNeedsExpansion: Bool {
        guard autoEnabled, !autoProposal.isHidden else { return true }
        layoutIfNeeded()
        autoProposal.layoutIfNeeded()
        return autoProposal.needsExpansion
    }
}

/// A compact preview never authorizes applying words that cannot be read in full.
/// The panel shows the whole message when the preview is too small or unselected.
final class AutoBanner: UIButton {
    var previewInk = UIColor.systemBlue {
        didSet { setNeedsLayout() }
    }
    private let phrase = UILabel()
    private let caption = UILabel()
    private let icon = UIImageView()
    private let pill = UIView()
    private(set) var ready = false
    private(set) var needsExpansion = true
    private var armed = false
    var onTap: (() -> Void)?

    init() {
        super.init(frame: .zero)
        accessibilityIdentifier = "NuanceAutoProposal"
        bindPress()
        isAccessibilityElement = true
        isHidden = true
        pill.layer.cornerCurve = .continuous
        pill.layer.cornerRadius = 13
        phrase.lineBreakMode = .byTruncatingTail
        caption.font = .systemFont(ofSize: 11, weight: .medium)
        caption.adjustsFontSizeToFitWidth = true
        caption.minimumScaleFactor = 0.84
        icon.contentMode = .center
        for child in [pill, caption, phrase, icon] {
            child.isUserInteractionEnabled = false
            child.isAccessibilityElement = false
            addSubview(child)
        }
    }

    required init?(coder: NSCoder) { nil }

    override var isHighlighted: Bool { didSet { alpha = isHighlighted ? 0.68 : 1 } }

    // A touch belongs to the exact presentation that received touchDown.
    // Even a queued touchUpInside after A → B → A must do nothing.
    private func bindPress() {
        addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.layoutIfNeeded()
            self.armed = self.isEnabled && !self.isHidden
        }, for: .touchDown)
        addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.layoutIfNeeded()
            guard self.armed else { return }
            self.armed = false
            if self.isEnabled, !self.isHidden { self.onTap?() }
        }, for: .touchUpInside)
        addAction(UIAction { [weak self] _ in
            self?.armed = false
        }, for: [.touchCancel, .touchUpOutside])
    }

    override func cancelTracking(with event: UIEvent?) {
        armed = false
        super.cancelTracking(with: event)
    }

    private func disarm() {
        guard armed else { return }
        armed = false
        if isTracking { cancelTracking(with: nil) }
    }

    override func accessibilityActivate() -> Bool {
        guard !isTracking, isEnabled, !isHidden, let onTap else { return false }
        armed = false
        onTap()
        return true
    }

    func display(_ text: String?, ready: Bool) {
        if let text, let previous = phrase.text, previous.utf8.elementsEqual(text.utf8), self.ready == ready { return }
        disarm()
        self.ready = text != nil && ready
        needsExpansion = true
        phrase.text = text
        accessibilityLabel = text
        accessibilityHint = nil
        isHidden = text == nil
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard !isHidden, let text = phrase.text else { return }
        let area = bounds.insetBy(dx: 2, dy: 3)
        let width = max(0, area.width - 31)
        let font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(
            for: .systemFont(ofSize: 14, weight: .semibold), maximumPointSize: 18, compatibleWith: traitCollection)
        phrase.font = font
        // Measure the same label at its actual weight and text size. Measuring with
        // the preview's line cap would mistake a truncated label for a valid fit.
        let limit = CGRect(x: 0, y: 0, width: max(1, width - 3), height: 4096)
        let measured = phrase.textRect(forBounds: limit, limitedToNumberOfLines: 0).size
        let unwrapped = (text as NSString).size(withAttributes: [.font: font])
        let oneLine = unwrapped.width < width - 2 && !text.contains(where: \.isNewline)
        let full = text.boundingRect(with: limit.size, options: [.usesLineFragmentOrigin, .usesFontLeading],
                                     attributes: [.font: font], context: nil)
        let lineLimit = oneLine ? area.height - 14 : min(ceil(font.lineHeight * 2), area.height - 2)
        let fits = max(measured.width, full.width) <= width && max(measured.height, full.height) <= lineLimit
        let expand = !fits || width <= 0 || text.contains(where: \.isNewline)
        if needsExpansion != expand { disarm() }
        needsExpansion = expand
        let direct = ready && !needsExpansion
        let captionHeight: CGFloat = oneLine || needsExpansion ? 14 : 0
        let ink = direct ? UIColor.white : previewInk
        pill.frame = area
        pill.backgroundColor = direct ? UIColor(red: 0.01, green: 0.32, blue: 0.71, alpha: 1) : ink.withAlphaComponent(0.13)
        let top = area.minY + max(0, (area.height - ceil(font.lineHeight) - captionHeight) * 0.35)
        caption.text = direct ? "Remplacer" : needsExpansion ? "Tout voir" : width < 100 ? "Sélectionne" : "Sélectionne le texte"
        caption.isHidden = captionHeight == 0
        caption.textColor = ink
        caption.frame = CGRect(x: 11, y: top, width: width, height: captionHeight)
        phrase.textColor = ink
        phrase.numberOfLines = caption.isHidden ? 2 : 1
        phrase.frame = CGRect(x: 11, y: caption.isHidden ? area.minY : top + captionHeight,
                              width: width, height: caption.isHidden ? area.height : max(0, area.maxY - top - captionHeight))
        icon.tintColor = ink
        icon.image = UIImage(systemName: direct ? "arrow.up.right" : "chevron.right",
                             withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold))
        icon.frame = CGRect(x: area.maxX - 23, y: area.midY - 10, width: 20, height: 20)
        accessibilityHint = direct ? "Remplace la sélection par cette proposition OpenAI" : "Affiche la proposition OpenAI complète"
    }
}
