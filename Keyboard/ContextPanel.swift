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
        case mask(Int), move(Int, Int), merge(Int)
    }

    var perform: ((Action) -> Void)?
    var editingIndex: Int?
    private(set) var remember = false
    private(set) var verified = false
    private var returnToPreview = false
    private var displayed = ReviewContext()
    private weak var consent: UIButton?
    private weak var previewAnchor: UIView?
    private weak var preferences: UIView?
    private var focusIndex: Int?
    private var compact: Bool?
    private var adapt: [(Bool) -> Void] = []
    private let scroll = ContextScroll()
    let list = UIStackView()
    private let footer = UIStackView()
    private let tint = GlassKey.accentText
    let blue = UIColor(red: 0, green: 0.35, blue: 0.75, alpha: 1)
    let soft = UIColor { traits in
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
        list.spacing = 2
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
            footer.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
            footer.heightAnchor.constraint(equalToConstant: 44)
        ])
    }

    required init?(coder: NSCoder) { nil }

    func applyPalette(_ traits: UITraitCollection) {
        colors = traits
        updates.forEach { $0(traits) }
        setNeedsLayout()
    }

    func paint(_ update: @escaping (UITraitCollection) -> Void) {
        updates.append(update)
        update(colors)
    }

    // Swift String equality also accepts canonically equivalent spellings.
    func isVerified(for text: String) -> Bool {
        verified && displayed.situation.utf8.elementsEqual(text.utf8)
    }

    func showPreferences() {
        guard let preferences else { return }
        previewAnchor = preferences
        returnToPreview = true
        setNeedsLayout()
    }

    func resetConfirmation() {
        verified = false
        consent?.isEnabled = false
        updateCheck(consent, selected: false)
        allowApply(false)
        returnToPreview = true
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let tight = bounds.height < 180 && !colors.preferredContentSizeCategory.isAccessibilityCategory
        if compact != tight {
            compact = tight
            adapt.forEach { $0(tight) }
        }
        guard returnToPreview, let anchor = previewAnchor, !scroll.bounds.isEmpty else { return }
        returnToPreview = false
        scroll.layoutIfNeeded()
        list.layoutIfNeeded()
        let limit = scroll.contentSize.height - scroll.bounds.height
        let top = anchor.convert(anchor.bounds, to: scroll).minY - 2
        scroll.contentOffset.y = max(0, min(top, limit))
        UIAccessibility.post(notification: .layoutChanged, argument: anchor)
    }

    func render(_ context: ReviewContext, saved: Bool, textPaste: UIView, imagePaste: UIView) {
        let changed = !displayed.situation.utf8.elementsEqual(context.situation.utf8)
        if changed || displayed != context { verified = false }
        displayed = context
        resetPage()
        if !context.hasPreferences { remember = false }
        let exchange = ContextExchange(context.situation)
        if !context.situation.isEmpty {
            previewAnchor = preview(exchange, text: context.situation, focusing: focusIndex)
            returnToPreview = returnToPreview || changed
        } else { returnToPreview = false }
        focusIndex = nil
        addPickers(context)
        if !exchange.isBlock, exchange.lines.count < ContextExchange.limit {
            let write = action("Écrire", event: .edit(nil), fill: soft)
            write.accessibilityIdentifier = "NuanceContextWrite"
            write.setImage(UIImage(systemName: "pencil"), for: .normal)
            row([write, textPaste, imagePaste], equal: true)
        }
        addPreferences(context, saved: saved)
        addFooter()
        setNeedsLayout()
    }

    private func addPickers(_ context: ReviewContext) {
        let relation = context.relationship
        let goal = context.intention
        let relationship = picker("Relation", value: relation == .unspecified ? nil : relation.rawValue,
                                  id: "NuanceRelationship") { [weak self] in
            let first: [Relationship] = [.friend, .work, .unspecified, .recent]
            let options = first + Relationship.allCases.filter { !first.contains($0) }
            self?.choices("Relation", current: relation, options: options, unset: .unspecified, event: Action.relationship)
        }
        let intention = picker("Intention", value: goal == .unspecified ? nil : goal.rawValue,
                               id: "NuanceIntention") { [weak self] in
            let first: [Intention] = [.interestAndReserve, .reserve, .unspecified, .interest]
            let options = first + Intention.allCases.filter { !first.contains($0) }
            self?.choices("Intention", current: goal, options: options, unset: .unspecified, event: Action.intention)
        }
        let fields = UIStackView(arrangedSubviews: [relationship, intention])
        fields.axis = .vertical
        fields.spacing = 2
        list.addArrangedSubview(fields)
        preferences = fields
        adapt.append { tight in
            fields.axis = tight ? .horizontal : .vertical
            fields.distribution = tight ? .fillEqually : .fill
            fields.spacing = tight ? 8 : 2
        }
    }

    private func addPreferences(_ context: ReviewContext, saved: Bool) {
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
        if !context.isEmpty { list.addArrangedSubview(action("Effacer le contexte", event: .erase)) }
        note(context.situation.isEmpty ? "Pour une capture, copie l’image puis touche son icône de collage."
            : "L’extrait reste dans le clavier jusqu’à la relecture ou à la fermeture.")
    }

    private func resetPage() {
        updates.removeAll()
        list.arrangedSubviews.forEach { $0.removeFromSuperview() }
        footer.arrangedSubviews.forEach { $0.removeFromSuperview() }
        adapt.removeAll()
        compact = nil
        previewAnchor = nil
        consent = nil
        scroll.contentOffset = .zero
    }

    private func addFooter() {
        let cancel = action("Annuler", event: .cancel, fill: soft)
        let use = action("Appliquer le contexte", event: .apply, fill: blue)
        use.accessibilityIdentifier = "NuanceApplyContext"
        footer.addArrangedSubview(cancel)
        footer.addArrangedSubview(use)
        cancel.widthAnchor.constraint(equalTo: footer.widthAnchor, multiplier: 0.30).isActive = true
        allowApply(!displayed.isEmpty && (displayed.situation.isEmpty || verified))
    }

    private func allowApply(_ enabled: Bool) {
        guard let use = footer.arrangedSubviews.last as? UIButton else { return }
        use.isEnabled = enabled
        use.backgroundColor = enabled ? blue : UIColor.tertiarySystemFill.resolvedColor(with: colors)
    }

    private func choices<Value: RawRepresentable & Equatable>(
        _ title: String, current: Value, options: [Value], unset: Value, event: (Value) -> Action
    ) where Value.RawValue == String {
        resetPage()
        addFooter()
        let close = control("Fermer")
        close.addAction(UIAction { [weak self, weak close] _ in
            guard let self, close?.isDescendant(of: self) == true else { return }
            self.refresh?()
        }, for: .touchUpInside)
        let heading = textLabel(title, style: .headline)
        heading.accessibilityTraits.insert(.header)
        row([heading, close])
        var cells = [UIView]()
        for choice in options {
            let name = choice == unset ? "Non précisée" : choice.rawValue
            cells.append(choiceButton(name, selected: choice == current, event: event(choice)))
            if cells.count == 2 {
                row(cells, equal: true)
                cells.removeAll()
            }
        }
        if !cells.isEmpty { row(cells + [UIView()], equal: true) }
        UIAccessibility.post(notification: .layoutChanged, argument: heading)
    }

    var refresh: (() -> Void)?

    func addConfirmation(_ title: String, valid: Bool) {
        let button = check(title, selected: verified)
        consent = button
        button.isEnabled = valid
        button.accessibilityIdentifier = "NuanceVerifyContext"
        button.addAction(UIAction { [weak self, weak button] _ in
            guard let self, let button, button === self.consent,
                  button.isEnabled, button.isDescendant(of: self) else { return }
            self.verified.toggle()
            self.updateCheck(button, selected: self.verified)
            self.allowApply(self.verified)
        }, for: .touchUpInside)
        list.addArrangedSubview(button)
    }
}

extension ContextPanel {
    private func choiceButton(_ name: String, selected: Bool, event: Action) -> UIButton {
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
            guard let self, let button, button.isEnabled, button.isDescendant(of: self) else { return }
            if case .forget = event { self.remember = false }
            self.focusIndex = event.targetLine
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

    private func check(_ title: String, selected: Bool) -> UIButton {
        let check = control("  " + title)
        check.accessibilityLabel = title
        paint { check.setTitleColor(UIColor.label.resolvedColor(with: $0), for: .normal) }
        check.contentHorizontalAlignment = .leading
        check.titleLabel?.numberOfLines = 0
        check.titleLabel?.font = .preferredFont(forTextStyle: .footnote)
        updateCheck(check, selected: selected)
        return check
    }

    private func updateCheck(_ check: UIButton?, selected: Bool) {
        check?.setImage(UIImage(systemName: selected ? "checkmark.square.fill" : "square"), for: .normal)
        check?.accessibilityValue = selected ? "Coché" : "Non coché"
    }

    private func picker(_ name: String, value: String?, id: String, open: @escaping () -> Void) -> UIButton {
        let button = control("")
        button.accessibilityIdentifier = id
        button.accessibilityLabel = name
        button.accessibilityValue = value ?? "Non précisée"
        let nameLabel = textLabel(name)
        let selection = textLabel(value ?? "Choisir", color: tint)
        let fields = UIStackView(arrangedSubviews: [nameLabel, selection])
        adapt.append { tight in
            fields.axis = tight ? .vertical : .horizontal
            fields.spacing = tight ? 0 : 4
            nameLabel.font = .preferredFont(forTextStyle: tight ? .caption1 : .subheadline)
            selection.textAlignment = tight ? .left : .right
            selection.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(
                for: .systemFont(ofSize: tight ? 13 : 15, weight: .semibold))
        }
        let arrow = UIImageView(image: UIImage(systemName: "chevron.right"))
        arrow.setContentHuggingPriority(.required, for: .horizontal)
        arrow.setContentCompressionResistancePriority(.required, for: .horizontal)
        let stack = UIStackView(arrangedSubviews: [fields, arrow])
        nameLabel.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        stack.spacing = 4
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
            separator.leadingAnchor.constraint(equalTo: button.leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: button.trailingAnchor),
            separator.bottomAnchor.constraint(equalTo: button.bottomAnchor),
            separator.heightAnchor.constraint(equalToConstant: 0.5)
        ])
        button.addAction(UIAction { [weak self, weak button] _ in
            guard let self, button?.isDescendant(of: self) == true else { return }
            open()
        }, for: .touchUpInside)
        return button
    }

    func reveal(_ view: UIView, focus: UIView? = nil) {
        layoutIfNeeded()
        let target = view.convert(view.bounds, to: scroll)
        scroll.scrollRectToVisible(target, animated: false)
        UIAccessibility.post(notification: .layoutChanged, argument: focus ?? view)
    }
}
