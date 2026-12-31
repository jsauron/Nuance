import UIKit

/// Single-use consent for one immutable preview. Does not read the proxy or open a connection.
/// The controller owns the session and must revalidate the draft and context on confirmation.
@MainActor
final class RemotePreview: UIView {
    private let scroll = UIScrollView()
    private let list = UIStackView()
    private let include = UIButton(type: .system)
    private let confirm = UIButton(type: .system)
    private let cancel = UIButton(type: .system)
    private let incoming = UIStackView()
    private var disclosure: UILabel?
    private let receivedText: String
    private var confirmOnce: ((String) -> Void)?
    private var cancelOnce: (() -> Void)?
    private let blue = UIColor(red: 0, green: 0.34, blue: 0.74, alpha: 1)

    init(draft: String, received: String, relation: String, intention: String,
         onConfirm: @escaping (String) -> Void, onCancel: @escaping () -> Void) {
        receivedText = !received.isEmpty && MacInput.fits(draft, received, relation, intention) && RemotePrivacy.allows(draft: draft, received: received) ? received : ""
        cancelOnce = onCancel
        super.init(frame: .zero)
        accessibilityIdentifier = "NuanceRemotePreview"
        installScroll()
        let title = label("Relecture OpenAI", style: .headline)
        title.accessibilityTraits.insert(.header)
        list.addArrangedSubview(title)
        let valid = (relation.isEmpty || Relationship(rawValue: relation) != nil) &&
            (intention.isEmpty || Intention(rawValue: intention) != nil)
        if valid && MacInput.fits(draft, "", relation, intention) && RemotePrivacy.allows(draft) {
            confirmOnce = onConfirm
            render(draft, relation: relation, intention: intention, hasReceived: !received.isEmpty)
        } else {
            let blocked = label("Ce texte reste sur l’iPhone. Retire les informations sensibles ou sélectionne un passage plus court.", style: .body)
            blocked.accessibilityIdentifier = "NuanceRemoteBlocked"
            list.addArrangedSubview(blocked)
        }
        configure(cancel, title: "Retour pour modifier", id: "NuanceRemoteCancel")
        cancel.addAction(UIAction { [weak self] _ in self?.back() }, for: .touchUpInside)
        list.addArrangedSubview(cancel)
    }

    required init?(coder: NSCoder) { nil }

    override func willMove(toSuperview newSuperview: UIView?) {
        super.willMove(toSuperview: newSuperview)
        if newSuperview == nil { finish() }
    }

    private func installScroll() {
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.contentInsetAdjustmentBehavior = .never
        addSubview(scroll)
        list.translatesAutoresizingMaskIntoConstraints = false
        list.axis = .vertical
        list.spacing = 6
        scroll.addSubview(list)
        let content = scroll.contentLayoutGuide
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: topAnchor),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            list.topAnchor.constraint(equalTo: content.topAnchor, constant: 10),
            list.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -6),
            list.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 12),
            list.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -12),
            list.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -24)
        ])
    }

    private func render(_ draft: String, relation: String, intention: String, hasReceived: Bool) {
        let tags = [relation, intention].filter { !$0.isEmpty }
        if !tags.isEmpty {
            let choices = label(tags.joined(separator: " · "), style: .subheadline)
            choices.textColor = GlassKey.accentText
            list.addArrangedSubview(choices)
        }
        bubble(draft, in: UIStackView(), outgoing: true)
        if !receivedText.isEmpty {
            configure(include, title: "Inclure le dernier message reçu", id: "NuanceRemoteInclude")
            include.contentHorizontalAlignment = .leading
            include.addAction(UIAction { [weak self] _ in self?.toggle() }, for: .touchUpInside)
            list.addArrangedSubview(include)
            bubble(receivedText, in: incoming, outgoing: false)
            updateInclusion(false)
        } else if hasReceived {
            list.addArrangedSubview(label("Le message reçu reste sur l’iPhone.", style: .footnote))
        }
        let note = "Ton Mac transmet cet aperçu à OpenAI. Retire les détails sensibles. Pour prévenir les abus, OpenAI peut conserver ces données jusqu’à 30 jours par défaut."
        let disclosure = label(note, style: .footnote)
        self.disclosure = disclosure
        disclosure.accessibilityIdentifier = "NuanceRemoteDisclosure"
        list.addArrangedSubview(disclosure)
        configure(confirm, title: "Envoyer une fois à OpenAI", id: "NuanceRemoteConfirm", filled: true)
        confirm.addAction(UIAction { [weak self] _ in self?.send() }, for: .touchUpInside)
        list.addArrangedSubview(confirm)
    }

    private func bubble(_ text: String, in box: UIStackView, outgoing: Bool) {
        let speaker = label(outgoing ? "Brouillon" : "Message reçu", style: .caption1)
        let message = label(text, style: .callout)
        message.accessibilityIdentifier = outgoing ? "NuanceRemoteDraft" : "NuanceRemoteReceived"
        if outgoing {
            speaker.textColor = .white
            message.textColor = .white
        }
        box.backgroundColor = outgoing ? blue : .secondarySystemFill
        box.layer.cornerRadius = 14
        box.layer.cornerCurve = .continuous
        box.axis = .vertical
        box.spacing = 2
        box.isLayoutMarginsRelativeArrangement = true
        box.directionalLayoutMargins = .init(top: 7, leading: 11, bottom: 7, trailing: 11)
        box.addArrangedSubview(speaker)
        box.addArrangedSubview(message)
        if outgoing { list.addArrangedSubview(box) }
        else {
            // A hidden arranged stack can retain a zero-height constraint on its first reveal.
            box.isHidden = true
            list.addSubview(box)
        }
    }

    private func label(_ text: String, style: UIFont.TextStyle) -> UILabel {
        let result = UILabel()
        result.text = text
        result.numberOfLines = 0
        result.font = .preferredFont(forTextStyle: style)
        result.adjustsFontForContentSizeCategory = true
        result.textColor = .label
        return result
    }

    private func configure(_ button: UIButton, title: String, id: String, filled: Bool = false) {
        var style: UIButton.Configuration = filled ? .filled() : .plain()
        style.title = title
        style.titleLineBreakMode = .byWordWrapping
        style.imagePadding = 7
        style.cornerStyle = .large
        style.baseForegroundColor = filled ? .white : GlassKey.accentText
        if filled { style.baseBackgroundColor = blue }
        button.configuration = style
        button.accessibilityIdentifier = id
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
    }

    private func toggle() {
        guard confirmOnce != nil else { return }
        updateInclusion(!include.isSelected)
        setNeedsLayout()
        layoutIfNeeded()
        if include.isSelected {
            scroll.scrollRectToVisible(incoming.convert(incoming.bounds, to: scroll), animated: false)
        }
        UIAccessibility.post(notification: .layoutChanged, argument: include.isSelected ? incoming.arrangedSubviews.last : include)
    }

    private func updateInclusion(_ selected: Bool) {
        include.isSelected = selected
        include.configuration?.image = UIImage(systemName: selected ? "checkmark.square.fill" : "square")
        include.accessibilityValue = selected ? "Inclus" : "Exclu"
        if selected, let index = list.arrangedSubviews.firstIndex(of: include) {
            incoming.isHidden = false
            list.insertArrangedSubview(incoming, at: index + 1)
        } else if !incoming.isHidden {
            list.removeArrangedSubview(incoming)
            incoming.isHidden = true
        }
    }

    private var replyFits: Bool {
        guard let disclosure, !incoming.isHidden, let message = incoming.arrangedSubviews.last as? UILabel,
              !message.isHidden, message.text == receivedText, message.bounds.width > 0,
              incoming.bounds.contains(message.frame), incoming.frame.maxY <= disclosure.frame.minY else { return false }
        let required = message.sizeThatFits(CGSize(width: message.bounds.width, height: .greatestFiniteMagnitude))
        return message.bounds.height >= max(message.font.lineHeight, required.height).rounded(.down)
    }

    private func send() {
        let action = confirmOnce
        guard !include.isSelected || replyFits else { back(); return }
        let selectedText = include.isSelected ? receivedText : ""
        finish()
        action?(selectedText)
    }

    private func back() {
        let action = cancelOnce
        finish()
        action?()
    }

    private func finish() {
        confirmOnce = nil
        cancelOnce = nil
        confirm.isEnabled = false
        include.isEnabled = false
        cancel.isEnabled = false
    }
}
