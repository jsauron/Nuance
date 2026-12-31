import UIKit

// The preview is local to the panel. All changes go through the controller
// and the same ContextExchange operations that determine availability here.
extension ContextPanel {
    func preview(_ exchange: ContextExchange, text: String, focusing index: Int?) -> UIView {
        let visible = exchange.lines.filter { !$0.isMasked }
        let attributed = visible.contains { $0.speaker != nil }
        let count = visible.count == 1 ? "1 message" : "\(visible.count) messages"
        let issue = exchange.issue ?? (visible.isEmpty ? "Ajoute un message ou efface l’extrait." : nil)
        let kind = attributed ? count : "Texte libre"
        let header = note(issue == nil ? "Aperçu · \(kind)" : "Aperçu · À corriger")
        header.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(for: .systemFont(ofSize: 13, weight: .semibold))
        header.accessibilityTraits.insert(.header)
        if let issue {
            let hint = note(issue, primary: true)
            hint.accessibilityIdentifier = "NuanceContextIssue"
        }
        if let notice = exchange.gapNotice { note(notice, primary: true) }
        var anchor: UIView = header
        if exchange.isBlock {
            note(text, primary: true)
            row([action("Modifier le texte", event: .edit(0), fill: soft),
                 action("Effacer le texte", event: .remove(0), fill: soft)], equal: true)
        } else {
            for (position, line) in exchange.lines.enumerated() {
                let bubble = addBubble(line, at: position, in: exchange)
                if issue == nil, let index, min(index, exchange.lines.count - 1) == position { anchor = bubble }
            }
        }
        let title = attributed ? "J’ai vérifié le texte, l’ordre et les auteurs" : "J’ai vérifié le texte libre"
        addConfirmation(title, valid: issue == nil)
        return anchor
    }

    private func addBubble(_ line: ContextExchange.Line, at index: Int, in exchange: ContextExchange) -> UIButton {
        let canChange = exchange.changingSpeaker(at: index) != nil
        let speaker = bubble(line, at: index, canChange: canChange)
        let options = control("")
        options.accessibilityIdentifier = "NuanceContextOptions\(index)"
        options.accessibilityLabel = "Options de la ligne \(index + 1)"
        options.accessibilityHint = "Modifier, masquer, déplacer, fusionner ou retirer la ligne"
        options.setImage(UIImage(systemName: "ellipsis.circle"), for: .normal)
        options.widthAnchor.constraint(equalToConstant: 44).isActive = true
        let items = line.speaker == .me ? [options, speaker] : [speaker, options]
        let lineRow = UIStackView(arrangedSubviews: items)
        lineRow.alignment = .top
        let group = UIStackView(arrangedSubviews: [lineRow])
        group.axis = .vertical
        group.spacing = 3
        list.addArrangedSubview(group)
        let (tools, firstTool) = lineTools(index, in: exchange)
        options.addAction(UIAction { [weak self, weak options, weak group] _ in
            guard let self, let options, let group, group.isDescendant(of: self) else { return }
            let open = tools.superview == nil
            options.accessibilityValue = open ? "Ouvertes" : "Fermées"
            options.setImage(UIImage(systemName: open ? "xmark.circle" : "ellipsis.circle"), for: .normal)
            if open {
                group.addArrangedSubview(tools)
                self.reveal(tools, focus: firstTool)
            } else {
                tools.removeFromSuperview()
                self.reveal(options)
            }
        }, for: .touchUpInside)
        return speaker
    }

    private func bubble(_ line: ContextExchange.Line, at index: Int, canChange: Bool) -> UIButton {
        let mine = line.speaker == .me
        let emphasized = mine && canChange
        let button = action("", event: .speaker(index), fill: emphasized ? blue : soft)
        let author = mine ? "Moi" : (line.speaker == .other ? "Message reçu" : "Sans auteur")
        let quote = line.isQuotation ? " · Citation" : ""
        let name = line.isMasked ? "Masqué" : author + quote
        let caption = "\(index + 1) · \(name)"
        let ink: UIColor = emphasized ? .white : .label
        let title = textLabel(caption, style: .caption1, color: ink)
        title.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(for: .systemFont(ofSize: 12, weight: .bold))
        let body = textLabel(line.isMasked ? "Exclu de la relecture" : line.text, color: ink)
        let heading = UIStackView(arrangedSubviews: [title])
        if canChange {
            let swap = UIImageView(image: UIImage(systemName: "arrow.left.arrow.right"))
            swap.preferredSymbolConfiguration = .init(pointSize: 12, weight: .semibold)
            swap.setContentHuggingPriority(.required, for: .horizontal)
            swap.setContentCompressionResistancePriority(.required, for: .horizontal)
            heading.addArrangedSubview(swap)
            heading.alignment = .center
        }
        let content = UIStackView(arrangedSubviews: [heading, body])
        content.axis = .vertical
        content.isUserInteractionEnabled = false
        content.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: button.topAnchor, constant: 6),
            content.bottomAnchor.constraint(equalTo: button.bottomAnchor, constant: -6),
            content.leadingAnchor.constraint(equalTo: button.leadingAnchor, constant: 12),
            content.trailingAnchor.constraint(equalTo: button.trailingAnchor, constant: -12)
        ])
        button.accessibilityLabel = caption
        button.accessibilityValue = body.text
        button.accessibilityHint = canChange ? "Toucher pour changer l’auteur" : nil
        button.accessibilityIdentifier = "NuanceContextSpeaker\(index)"
        button.isEnabled = canChange
        return button
    }

    private func lineTools(_ index: Int, in exchange: ContextExchange) -> (UIStackView, UIButton) {
        func tool(_ title: String, _ id: String, _ event: Action, when available: Bool) -> UIButton {
            let button = action(title, event: event, fill: soft)
            button.accessibilityIdentifier = "NuanceContext\(id)\(index)"
            button.accessibilityLabel = "\(title) la ligne \(index + 1)"
            button.isEnabled = available
            return button
        }
        let edit = tool("Modifier", "Edit", .edit(index), when: !exchange.lines[index].isMasked)
        let mask = tool("Masquer", "Mask", .mask(index), when: exchange.masking(index) != nil)
        mask.accessibilityHint = "Remplace le texte par une mention masquée et l’exclut de la relecture."
        let remove = tool("Retirer", "Remove", .remove(index), when: exchange.removing(index) != nil)
        let up = tool("Monter", "Up", .move(index, -1), when: exchange.moving(index, by: -1) != nil)
        let down = tool("Descendre", "Down", .move(index, 1), when: exchange.moving(index, by: 1) != nil)
        let merge = tool("Fusionner", "Merge", .merge(index), when: exchange.mergingWithPrevious(index) != nil)
        merge.accessibilityHint = "Réunit cette ligne et la précédente."
        let tools = UIStackView()
        tools.axis = .vertical
        tools.spacing = 2
        for items in [[edit, mask, remove], [up, down, merge]] {
            let group = UIStackView(arrangedSubviews: items)
            group.distribution = .fillEqually
            group.spacing = 4
            tools.addArrangedSubview(group)
        }
        return (tools, edit.isEnabled ? edit : remove)
    }

    func textLabel(_ text: String, style: UIFont.TextStyle = .subheadline, color: UIColor = .label) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = .preferredFont(forTextStyle: style)
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        paint { label.textColor = color.resolvedColor(with: $0) }
        return label
    }

    func row(_ cells: [UIView], equal: Bool = false) {
        let row = UIStackView(arrangedSubviews: cells)
        row.spacing = 6
        row.alignment = equal ? .fill : .center
        if equal { row.distribution = .fillEqually }
        list.addArrangedSubview(row)
    }

    @discardableResult
    func note(_ text: String, primary: Bool = false) -> UILabel {
        let label = textLabel(text, style: primary ? .subheadline : .footnote, color: primary ? .label : .secondaryLabel)
        list.addArrangedSubview(label)
        return label
    }
}

extension ContextPanel.Action {
    // Preserve orientation after a change without retaining a copy of the line.
    var targetLine: Int? {
        switch self {
        case let .speaker(index), let .mask(index), let .remove(index): index
        case let .edit(index): index
        case let .merge(index): index - 1
        case let .move(index, offset): index + offset
        default: nil
        }
    }
}

// Native paste requires a user gesture. This target never queries the general pasteboard.
final class PasteTarget: UIView {
    private var revision = UUID()
    var receive: ((String?) -> Void)?
    private let image: Bool
    init(image: Bool, traits: UITraitCollection) {
        self.image = image
        let label = image ? "Capture" : "Coller"
        super.init(frame: .zero)
        pasteConfiguration = UIPasteConfiguration(acceptableTypeIdentifiers: [image ? "public.image" : "public.text"])
        let configuration = UIPasteControl.Configuration()
        configuration.displayMode = .iconOnly
        let paste = UIPasteControl(configuration: configuration)
        paste.target = self
        paste.accessibilityLabel = image ? "Coller une capture" : "Coller le texte"
        let caption = UILabel()
        caption.text = label
        caption.font = .systemFont(ofSize: 13, weight: .medium)
        caption.adjustsFontSizeToFitWidth = true
        caption.minimumScaleFactor = 0.72
        let row = UIStackView(arrangedSubviews: [paste, caption])
        row.spacing = 2
        row.layer.cornerRadius = 12
        let applyColors: (UITraitCollection) -> Void = { appearance in
            let accent = GlassKey.accentText.resolvedColor(with: appearance)
            caption.textColor = accent
            row.backgroundColor = accent.withAlphaComponent(0.10)
        }
        applyColors(traits)
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (target: PasteTarget, _: UITraitCollection) in
            applyColors(target.traitCollection)
        }
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor), row.bottomAnchor.constraint(equalTo: bottomAnchor),
            row.leadingAnchor.constraint(equalTo: leadingAnchor), row.trailingAnchor.constraint(equalTo: trailingAnchor),
            paste.widthAnchor.constraint(equalToConstant: 44)
        ])
    }
    required init?(coder: NSCoder) { fatalError() }
    override func paste(itemProviders: [NSItemProvider]) {
        let request = UUID()
        revision = request
        if image {
            guard let provider = itemProviders.first(where: { $0.hasItemConformingToTypeIdentifier("public.image") }) else { receive?(nil); return }
            provider.loadDataRepresentation(forTypeIdentifier: "public.image") { [weak self] data, _ in
                Task { @MainActor [weak self] in
                    guard self?.revision == request, self?.window != nil else { return }
                    let lines: [String]?
                    if let data { lines = try? await CaptureText.recognize(data) } else { lines = nil }
                    guard self?.revision == request, self?.window != nil else { return }
                    self?.receive?(lines?.joined(separator: "\n"))
                }
            }
            return
        }
        guard let provider = itemProviders.first(where: { $0.canLoadObject(ofClass: NSString.self) }) else { receive?(nil); return }
        provider.loadObject(ofClass: NSString.self) { [weak self] item, _ in
            let text = item as? String
            DispatchQueue.main.async {
                guard self?.revision == request, self?.window != nil else { return }
                self?.receive?(text)
            }
        }
    }
}

extension ContextPanel.Action {
    func updating(_ exchange: ContextExchange) -> String? {
        switch self {
        case let .speaker(index): return exchange.changingSpeaker(at: index)
        case let .remove(index): return exchange.removing(index)
        case let .mask(index): return exchange.masking(index)
        case let .move(index, offset): return exchange.moving(index, by: offset)
        case let .merge(index): return exchange.mergingWithPrevious(index)
        default: return nil
        }
    }
}
