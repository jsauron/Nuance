import UIKit

private final class ContextScroll: UIScrollView {
    override func touchesShouldCancel(in view: UIView) -> Bool {
        view is UIControl || super.touchesShouldCancel(in: view)
    }
}

/// A short-lived view. The controller owns the session and validates every action.
final class ContextPanel: UIView {
    enum Action {
        case relationship(Relationship), intention(Intention)
        case cancel, apply, erase, recall, forget
        case edit(Int?), speaker(Int), remove(Int)
    }

    var perform: ((Action) -> Void)?
    var editingIndex: Int?
    private(set) var remember = false
    private(set) var verified = false
    private var returnToPreview = false
    private weak var previewHeader: UILabel?
    private let scroll = ContextScroll()
    private let list = UIStackView()
    private let footer = UIStackView()
    private lazy var footerHeight = footer.heightAnchor.constraint(equalToConstant: 44)
    private let tint = GlassKey.accentText
    private let blue = UIColor(red: 0, green: 0.35, blue: 0.75, alpha: 1)
    private let soft = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.14, green: 0.21, blue: 0.31, alpha: 1)
            : UIColor(red: 0.9, green: 0.94, blue: 1, alpha: 1)
    }

    private var colors: UITraitCollection
    private var updates: [(UITraitCollection) -> Void] = []

    init(in container: UIView, traits: UITraitCollection? = nil) {
        colors = traits ?? container.traitCollection
        super.init(frame: .zero)
        accessibilityIdentifier = "NuanceContextPanel"
        container.addSubview(self)
        translatesAutoresizingMaskIntoConstraints = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.delaysContentTouches = false
        addSubview(scroll)
        list.axis = .vertical
        list.spacing = 3
        list.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(list)
        footer.translatesAutoresizingMaskIntoConstraints = false
        footer.spacing = 8
        addSubview(footer)
        let content = scroll.contentLayoutGuide
        NSLayoutConstraint.activate([
            topAnchor.constraint(equalTo: container.topAnchor),
            bottomAnchor.constraint(equalTo: container.bottomAnchor),
            leadingAnchor.constraint(equalTo: container.leadingAnchor),
            trailingAnchor.constraint(equalTo: container.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: topAnchor),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: footer.topAnchor, constant: -4),
            list.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 12),
            list.topAnchor.constraint(equalTo: content.topAnchor, constant: 2),
            list.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -2),
            list.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -12),
            list.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -24),
            footer.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            footer.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            footer.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
            footerHeight
        ])
    }

    required init?(coder: NSCoder) { nil }

    func applyPalette(_ traits: UITraitCollection) {
        colors = traits
        updates.forEach { $0(traits) }
    }

    private func paint(_ update: @escaping (UITraitCollection) -> Void) {
        updates.append(update)
        update(colors)
    }

    func resetConfirmation() {
        verified = false
        returnToPreview = true
    }

    func render(_ context: ReviewContext, saved: Bool, textPaste: UIView, imagePaste: UIView) {
        let offset = scroll.contentOffset.y
        resetPage()
        if !context.hasPreferences { remember = false }
        let relation = context.relationship
        let goal = context.intention
        addPicker("Relation", value: relation == .unspecified ? nil : relation.rawValue,
                  id: "NuanceRelationship") { [weak self] in
            let first: [Relationship] = [.unspecified, .new, .friend, .work]
            let options = first + Relationship.allCases.filter { !first.contains($0) }
            self?.choices("Relation", current: relation, options: options, event: Action.relationship)
        }
        addPicker("Intention", value: goal == .unspecified ? nil : goal.rawValue,
                  id: "NuanceIntention") { [weak self] in
            self?.choices("Intention", current: goal, options: Intention.allCases, event: Action.intention)
        }

        let hasText = !context.situation.isEmpty
        if hasText {
            preview(context.situation)
        } else {
            let write = action("Écrire", event: .edit(nil), fill: soft)
            write.setImage(UIImage(systemName: "pencil"), for: .normal)
            row([write, textPaste, imagePaste], equal: true)
        }
        if context.hasPreferences {
            let save = check("Mémoriser uniquement la relation et l’intention", selected: remember)
            save.addAction(UIAction { [weak self, weak save] _ in
                guard let self, let save, save.isDescendant(of: self) else { return }
                self.remember.toggle()
                self.updateCheck(save, selected: self.remember)
            }, for: .touchUpInside)
            list.addArrangedSubview(save)
        }
        if saved {
            row([action("Reprendre", event: .recall, fill: soft), action("Oublier", event: .forget, fill: soft)], equal: true)
        }
        note(hasText ? "Cet extrait reste dans le clavier jusqu’à la relecture ou à la fermeture."
            : "Pour une capture, copie l’image puis touche son icône de collage.")
        if !context.isEmpty { list.addArrangedSubview(action("Effacer le contexte", event: .erase)) }
        addFooter(hasChoices: !context.isEmpty, hasText: hasText)
        if returnToPreview, hasText, let header = previewHeader {
            layoutIfNeeded()
            let start = header.frame.minY
            let limit = scroll.contentSize.height - scroll.bounds.height
            scroll.contentOffset.y = max(0, min(max(offset, start), limit))
            UIAccessibility.post(notification: .layoutChanged, argument: header)
        }
        returnToPreview = false
    }

    private func resetPage() {
        updates.removeAll()
        list.arrangedSubviews.forEach { $0.removeFromSuperview() }
        footer.arrangedSubviews.forEach { $0.removeFromSuperview() }
        footerHeight.constant = 44
        scroll.contentOffset = .zero
    }

    private func addFooter(hasChoices: Bool, hasText: Bool) {
        let cancel = action("Annuler", event: .cancel, fill: soft)
        let use = action("Appliquer le contexte", event: .apply, fill: blue)
        use.accessibilityIdentifier = "NuanceApplyContext"
        footer.addArrangedSubview(cancel)
        footer.addArrangedSubview(use)
        cancel.widthAnchor.constraint(equalTo: footer.widthAnchor, multiplier: 0.30).isActive = true
        allowApply(hasChoices && (!hasText || verified))
    }

    private func allowApply(_ enabled: Bool) {
        guard let use = footer.arrangedSubviews.last as? UIButton else { return }
        use.isEnabled = enabled
        use.backgroundColor = enabled ? blue : UIColor.tertiarySystemFill.resolvedColor(with: colors)
    }

    private func choices<Value: RawRepresentable & Equatable>(
        _ title: String, current: Value, options: [Value], event: (Value) -> Action
    ) where Value.RawValue == String {
        resetPage()
        footerHeight.constant = 0
        let close = control("Fermer")
        close.addAction(UIAction { [weak self] _ in self?.refresh?() }, for: .touchUpInside)
        let heading = textLabel(title, style: .headline)
        heading.accessibilityTraits.insert(.header)
        row([heading, close])
        var cells = [UIView]()
        for (index, choice) in options.enumerated() {
            let name = index == 0 ? "Non précisée" : choice.rawValue
            cells.append(choiceButton(name, selected: choice == current, event: event(choice)))
            if cells.count == 2 {
                row(cells, equal: true)
                cells.removeAll()
            }
        }
        if !cells.isEmpty { row(cells + [UIView()], equal: true) }
        UIAccessibility.post(notification: .layoutChanged, argument: list.arrangedSubviews.first)
    }

    var refresh: (() -> Void)?

    private func preview(_ text: String) {
        let exchange = ContextExchange(text)
        let turns = ContextExchange.confirmedTurns(in: text)
        let count = turns.count == 1 ? "1 message" : "\(turns.count) messages"
        previewHeader = note(turns.isEmpty ? "Aperçu · Texte libre" : "Aperçu · \(count)")
        if exchange.isBlock {
            note(text, primary: true)
            row([action("Modifier le texte", event: .edit(0)), action("Effacer le texte", event: .remove(0))], equal: true)
        } else {
            for (index, line) in exchange.lines.enumerated() {
                addBubble(line, index: index)
            }
        }
        let hasAuthors = exchange.lines.contains { $0.speaker != nil }
        let title = hasAuthors ? "J’ai vérifié le texte et les auteurs" : "J’ai vérifié le texte"
        let consent = check(title, selected: verified)
        consent.accessibilityIdentifier = "NuanceVerifyContext"
        consent.addAction(UIAction { [weak self, weak consent] _ in
            guard let self, let consent, consent.isDescendant(of: self) else { return }
            self.verified.toggle()
            self.updateCheck(consent, selected: self.verified)
            self.allowApply(self.verified)
        }, for: .touchUpInside)
        list.addArrangedSubview(consent)
        if !exchange.isBlock, exchange.lines.count < 6 {
            list.addArrangedSubview(action("Ajouter une ligne", event: .edit(nil), fill: soft))
        }
    }

    private func addBubble(_ line: ContextExchange.Line, index: Int) {
        let mine = line.speaker == .me
        let name = mine ? "Moi" : (line.speaker == .other ? "Message reçu" : "Préciser l’auteur")
        let speaker = action(name, event: .speaker(index))
        speaker.accessibilityHint = "Changer l’auteur de cette ligne"
        let edit = action("Modifier", event: .edit(index))
        let remove = action("Effacer", event: .remove(index))
        remove.accessibilityLabel = "Effacer la ligne \(index + 1)"
        row([speaker, UIView(), edit, remove])
        let bubble = textLabel(line.text, color: mine ? .white : .label)
        let container = UIStackView(arrangedSubviews: [bubble])
        container.directionalLayoutMargins = .init(top: 9, leading: 12, bottom: 9, trailing: 12)
        container.isLayoutMarginsRelativeArrangement = true
        paint { [blue, soft] in container.backgroundColor = mine ? blue : soft.resolvedColor(with: $0) }
        container.layer.cornerRadius = 12
        let inset = UIView()
        inset.widthAnchor.constraint(equalToConstant: 26).isActive = true
        row(mine ? [inset, container] : [container, inset])
    }
}

private extension ContextPanel {
    func choiceButton(_ name: String, selected: Bool, event: Action) -> UIButton {
        let cell = action("", event: event, fill: selected ? blue : soft)
        cell.accessibilityLabel = name
        if selected { cell.accessibilityTraits.insert(.selected) }
        let label = textLabel((selected ? "✓  " : "") + name, color: selected ? .white : .label)
        label.isAccessibilityElement = false
        label.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(for: .systemFont(ofSize: 14, weight: .semibold))
        label.translatesAutoresizingMaskIntoConstraints = false
        cell.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 10),
            label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -8),
            label.topAnchor.constraint(equalTo: cell.topAnchor, constant: 5),
            label.bottomAnchor.constraint(equalTo: cell.bottomAnchor, constant: -5)
        ])
        return cell
    }

    func action(_ title: String, event: Action, fill: UIColor? = nil) -> UIButton {
        let button = control(title, fill: fill)
        button.addAction(UIAction { [weak self, weak button] _ in
            guard let self, let button, button.isDescendant(of: self) else { return }
            if case .forget = event { self.remember = false }
            self.perform?(event)
        }, for: .touchUpInside)
        return button
    }

    func control(_ title: String, fill: UIColor? = nil) -> UIButton {
        let button = UIButton(type: .system)
        button.accessibilityLabel = title
        if !title.isEmpty { button.setTitle(title, for: .normal) }
        button.titleLabel?.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
            for: .systemFont(ofSize: 14, weight: .semibold), maximumPointSize: 19)
        button.titleLabel?.adjustsFontForContentSizeCategory = true
        button.titleLabel?.adjustsFontSizeToFitWidth = true
        button.titleLabel?.minimumScaleFactor = 0.75
        paint { [blue, tint] traits in
            let background = button.isEnabled ? fill : .tertiarySystemFill
            button.backgroundColor = background?.resolvedColor(with: traits)
            button.tintColor = fill == blue ? .white : tint.resolvedColor(with: traits)
            button.setTitleColor(button.tintColor, for: .normal)
            button.setTitleColor(UIColor.secondaryLabel.resolvedColor(with: traits), for: .disabled)
        }
        button.layer.cornerRadius = 12
        button.layer.cornerCurve = .continuous
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        button.widthAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        return button
    }

    func check(_ title: String, selected: Bool) -> UIButton {
        let check = control("  " + title)
        check.accessibilityLabel = title
        paint { check.setTitleColor(UIColor.label.resolvedColor(with: $0), for: .normal) }
        check.contentHorizontalAlignment = .leading
        check.titleLabel?.numberOfLines = 0
        check.titleLabel?.font = .preferredFont(forTextStyle: .footnote)
        updateCheck(check, selected: selected)
        return check
    }

    func updateCheck(_ check: UIButton?, selected: Bool) {
        check?.setImage(UIImage(systemName: selected ? "checkmark.square.fill" : "square"), for: .normal)
        check?.accessibilityValue = selected ? "Coché" : "Non coché"
    }

    func addPicker(_ name: String, value: String?, id: String, open: @escaping () -> Void) {
        let button = control("")
        button.accessibilityIdentifier = id
        button.accessibilityLabel = name
        button.accessibilityValue = value ?? "Non précisée"
        let nameLabel = textLabel(name)
        let selection = textLabel(value ?? "Choisir", color: tint)
        selection.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(for: .systemFont(ofSize: 15, weight: .semibold))
        selection.textAlignment = .right
        let arrow = UIImageView(image: UIImage(systemName: "chevron.right"))
        arrow.setContentHuggingPriority(.required, for: .horizontal)
        arrow.setContentCompressionResistancePriority(.required, for: .horizontal)
        let stack = UIStackView(arrangedSubviews: [nameLabel, selection, arrow])
        nameLabel.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        stack.spacing = 6
        stack.alignment = .center
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(stack)
        let separator = UIView()
        paint { [tint] traits in
            arrow.tintColor = tint.resolvedColor(with: traits)
            separator.backgroundColor = UIColor.separator.resolvedColor(with: traits)
        }
        separator.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(separator)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: button.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: button.trailingAnchor),
            stack.topAnchor.constraint(equalTo: button.topAnchor, constant: 4),
            stack.bottomAnchor.constraint(equalTo: button.bottomAnchor, constant: -4),
            nameLabel.widthAnchor.constraint(lessThanOrEqualTo: button.widthAnchor, multiplier: 0.38),
            separator.leadingAnchor.constraint(equalTo: button.leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: button.trailingAnchor),
            separator.bottomAnchor.constraint(equalTo: button.bottomAnchor),
            separator.heightAnchor.constraint(equalToConstant: 0.5)
        ])
        button.addAction(UIAction { _ in open() }, for: .touchUpInside)
        list.addArrangedSubview(button)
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
