import UIKit

final class KeyboardViewController: UIInputViewController {
    private var context = ContextBuffer()
    private var documentID: UUID?
    private var analysisTask: Task<Void, Never>?
    private var generation = 0
    private var selectedSnapshot: DraftSnapshot?
    private var importing = false
    private var attached = false
    private var snapshot: DraftSnapshot {
        let proxy = textDocumentProxy
        return DraftSnapshot(document: proxy.documentIdentifier, selected: proxy.selectedText,
                             before: proxy.documentContextBeforeInput, after: proxy.documentContextAfterInput)
    }
    private var rewrite = ""
    private var shifted = false
    private var numeric = false
    private let root = UIStackView()
    private let bar = UIStackView()
    private let keys = UIStackView()
    private let status = UILabel()
    private let detail = UILabel()
    private let scroll = UIScrollView()
    private let surface = CAGradientLayer()
    private lazy var barHeight = bar.heightAnchor.constraint(equalToConstant: 38)
    private lazy var statusHeight = status.heightAnchor.constraint(equalToConstant: 20)
    private weak var switchKey: GlassKey?
    private var switchWidth: NSLayoutConstraint?
    private var moreSymbols = false
    private let panel = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterial))
    private lazy var review = button("Nuance", .primary) { [weak self] in self?.analyze() }
    private lazy var apply = button("Remplacer la sélection", .primary) { [weak self] in self?.applyRewrite() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        surface.locations = [0, 0.2, 0.58, 1]
        surface.cornerCurve = .continuous
        surface.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        view.layer.insertSublayer(surface, at: 0)
        refreshPalette()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (controller: KeyboardViewController, _: UITraitCollection) in
            controller.refreshPalette()
        }
        root.axis = .vertical; root.spacing = 5
        root.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(root)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: safe.topAnchor, constant: 5),
            root.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -5),
            root.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 5),
            root.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -5)
        ])
        // Use the host's keyboard height, including during language changes.
        bar.isLayoutMarginsRelativeArrangement = true
        bar.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: 6, bottom: 0, trailing: 6)
        bar.axis = .horizontal; bar.spacing = 5; bar.distribution = .fillEqually
        bar.addArrangedSubview(review)
        bar.addArrangedSubview(button("Contexte") { [weak self] in self?.showContext() })
        bar.addArrangedSubview(button("Clavier") { [weak self] in self?.showKeys() })
        barHeight.isActive = true
        root.addArrangedSubview(bar)
        status.font = .systemFont(ofSize: 13, weight: .medium)
        status.textAlignment = .center
        status.adjustsFontSizeToFitWidth = true
        status.minimumScaleFactor = 0.75
        statusHeight.isActive = true
        root.addArrangedSubview(status)
        panel.clipsToBounds = true
        panel.layer.cornerRadius = 18
        panel.layer.cornerCurve = .continuous
        panel.layer.borderWidth = 1

        panel.contentView.addSubview(scroll)
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.indicatorStyle = .white
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: panel.contentView.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: panel.contentView.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: panel.contentView.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: panel.contentView.trailingAnchor)
        ])
        let applyHeight = apply.heightAnchor.constraint(equalToConstant: 44)
        applyHeight.priority = UILayoutPriority(999)
        applyHeight.isActive = true
        detail.numberOfLines = 0; detail.font = .preferredFont(forTextStyle: .footnote)
        detail.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(detail)
        NSLayoutConstraint.activate([
            detail.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 14),
            detail.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -14),
            detail.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 14),
            detail.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -14),
            detail.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -28)
        ])
        root.addArrangedSubview(panel); root.addArrangedSubview(apply)
        keys.axis = .vertical; keys.spacing = 6; keys.distribution = .fillEqually
        root.addArrangedSubview(keys)
        panel.isHidden = true
        apply.isHidden = true
        status.text = "Nuance"
        buildKeys()
    }

    private func refreshPalette() {
        let dark = traitCollection.userInterfaceStyle == .dark
        let values: [CGFloat] = dark ? [0.22, 0.075, 0.12, 0.055] : [0.94, 0.89, 0.87, 0.84]
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        surface.colors = values.map { UIColor(white: $0, alpha: 0.96).cgColor }
        panel.layer.borderColor = UIColor(white: dark ? 1 : 0, alpha: dark ? 0.23 : 0.12).cgColor
        CATransaction.commit()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        let area = view.safeAreaLayoutGuide.layoutFrame
        let compact = area.height < 215
        let tight = compact || area.width < 360
        let target: CGFloat = compact ? 30 : (area.height < 250 ? 34 : 38)
        if barHeight.constant != target { barHeight.constant = target }
        let caption: CGFloat = compact ? 16 : 20
        if statusHeight.constant != caption { statusHeight.constant = caption }
        let gap: CGFloat = compact ? 2 : 4
        if root.spacing != gap { root.spacing = gap }
        let keyGap: CGFloat = compact ? 3 : 6
        if keys.spacing != keyGap { keys.spacing = keyGap }
        let rowGap: CGFloat = tight ? 3 : 5
        for case let row as UIStackView in keys.arrangedSubviews where row.spacing != rowGap {
            row.spacing = rowGap
        }
        if attached, let globe = switchKey {
            let needed = needsInputModeSwitchKey
            if globe.isHidden == needed {
                switchWidth?.isActive = needed
                globe.isHidden = !needed
            }
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        surface.frame = view.bounds
        surface.cornerRadius = 16
        CATransaction.commit()
    }
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        attached = true
        view.setNeedsLayout()
        if keys.arrangedSubviews.isEmpty { buildKeys() }
        checkDocument()
        refreshCue()
    }
    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        fieldChanged()
    }
    override func selectionDidChange(_ textInput: UITextInput?) {
        super.selectionDidChange(textInput)
        fieldChanged()
    }
    private func fieldChanged() {
        guard attached, isViewLoaded else { return }
        checkDocument()
        context.clear()
        if !panel.isHidden { showKeys() }
        else { invalidate(); refreshCue() }
    }
    override func viewWillDisappear(_ animated: Bool) {
        attached = false
        super.viewWillDisappear(animated)
        invalidate(); context.clear(); documentID = nil; detail.text = nil
        importing = false
        if isViewLoaded {
            if !panel.isHidden { keys.arrangedSubviews.forEach { $0.removeFromSuperview() } }
            panel.isHidden = true
            apply.isHidden = true
            keys.isHidden = false
            review.markForReview(false)
            status.text = nil
        }
    }
    private func checkDocument() {
        let current = textDocumentProxy.documentIdentifier
        if documentID != current {
            context.clear(); invalidate(); documentID = current
            if isViewLoaded { detail.text = "Nouveau champ : contexte effacé." }
        }
    }
    private func invalidate() {
        generation += 1; analysisTask?.cancel(); analysisTask = nil; selectedSnapshot = nil; rewrite = ""
        if isViewLoaded { apply.isEnabled = false }
    }
    private func refreshCue() {
        guard attached, panel.isHidden else { return }
        let sample = snapshot.draft
        let flagged = NuanceEngine.cue(sample) != nil
        review.markForReview(flagged)
        status.textColor = flagged ? GlassKey.accentText : .secondaryLabel
        status.text = flagged ? "Passage à relire · touche Nuance" :
            (sample.isEmpty ? "Nuance actif · écris ou sélectionne du texte" : "Touche Nuance pour analyser")

    }
    private func button(_ title: String, _ style: GlassKey.Style = .pill, symbol: String? = nil,
                        action: @escaping () -> Void) -> GlassKey {
        let key = GlassKey(title, style: style, symbol: symbol)
        key.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return key
    }

    private func edit(_ value: String?) {
        if let value { textDocumentProxy.insertText(value) }
        else { textDocumentProxy.deleteBackward() }
        fieldChanged()
        // Some hosts refresh the proxy only after the key event returns.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.viewIfLoaded?.window != nil, self.panel.isHidden else { return }
            self.refreshCue()
        }
    }

    private func buildKeys() {
        keys.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let numbers = moreSymbols
            ? ["éèêëàâùûîï", "çôœäöüÿ«»…", "[]{}+=~"]
            : ["1234567890", "@#€%&*-:/;", ".,?!’()"]
        let rows = numeric ? numbers : ["azertyuiop", "qsdfghjklm", "wxcvbn'"]
        for (index, letters) in rows.enumerated() {
            let row = UIStackView()
            row.spacing = 4
            row.distribution = .fillEqually
            let controls = index == 2
            if controls && numeric {
                row.addArrangedSubview(button(moreSymbols ? "123" : "éè", .utility) { [weak self] in
                    self?.moreSymbols.toggle()
                    self?.buildKeys()
                })
            } else if controls {
                row.addArrangedSubview(button("Majuscule", .utility, symbol: shifted ? "shift.fill" : "shift") { [weak self] in
                    self?.shifted.toggle()
                    self?.buildKeys()
                })
            }
            for char in letters {
                let value = shifted ? String(char).uppercased() : String(char)
                row.addArrangedSubview(button(value, .letter) { [weak self] in
                    guard let self else { return }
                    self.edit(value)
                    if self.shifted { self.shifted = false; self.buildKeys() }
                })
            }
            if controls {
                row.addArrangedSubview(button("Effacer", .utility, symbol: "delete.left") { [weak self] in self?.edit(nil) })
            }
            keys.addArrangedSubview(row)
        }
        let bottom = UIStackView()
        bottom.spacing = 5
        let mode = button(numeric ? "ABC" : "123", .utility) { [weak self] in
            guard let self else { return }
            self.numeric.toggle()
            self.moreSymbols = false
            self.buildKeys()
        }
        let globe = GlassKey("Changer de clavier", style: .utility, symbol: "globe")
        switchKey = globe
        globe.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
        let space = button("espace", .letter) { [weak self] in self?.edit(" ") }
        space.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        let enter = button("Retour", .enter, symbol: "return") { [weak self] in self?.edit("\n") }
        for key in [mode, globe, space, enter] { bottom.addArrangedSubview(key) }
        switchWidth = globe.widthAnchor.constraint(equalTo: bottom.widthAnchor, multiplier: 0.13)
        switchWidth?.isActive = true
        NSLayoutConstraint.activate([
            mode.widthAnchor.constraint(equalTo: bottom.widthAnchor, multiplier: 0.15),

            enter.widthAnchor.constraint(equalTo: bottom.widthAnchor, multiplier: 0.2)
        ])
        keys.addArrangedSubview(bottom)
        view.setNeedsLayout()
    }
    private func showKeys() {
        invalidate()
        importing = false; context.clear(); detail.text = nil
        panel.isHidden = true; apply.isHidden = true; keys.isHidden = false; buildKeys(); refreshCue()
    }
    private func showCard(_ message: String) {
        keys.arrangedSubviews.forEach { $0.removeFromSuperview() }
        keys.isHidden = true; panel.isHidden = false; apply.isHidden = true
        review.markForReview(false)
        if !UIAccessibility.isReduceMotionEnabled {
            let reveal = CABasicAnimation(keyPath: "transform.translation.y")
            reveal.fromValue = 16
            reveal.toValue = 0
            reveal.duration = 0.22
            reveal.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.layer.add(reveal, forKey: "reveal")
        }
        status.backgroundColor = .clear
        status.textColor = .label
        scroll.contentOffset = .zero
        detail.attributedText = nil
        detail.textColor = .label
        detail.font = .preferredFont(forTextStyle: .footnote)
        detail.text = message
    }
    private func analyze() {
        checkDocument(); invalidate()
        let original = snapshot
        let draft = original.draft
        let summary = context.summary
        let turns = context.consume()
        importing = false
        status.text = summary
        guard !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            showCard("Écris un brouillon ou sélectionne le texte à analyser."); return
        }

        let token = generation

        showCard("Analyse locale…")
        analysisTask = Task { [weak self] in
            let advice = await NuanceEngine.analyze(draft, context: turns)
            guard let self, !Task.isCancelled, self.generation == token, self.viewIfLoaded?.window != nil else { return }
            guard self.snapshot == original else { self.showKeys(); return }
            let text = NSMutableAttributedString(string: "")
            func line(_ message: String, _ style: UIFont.TextStyle, _ color: UIColor) {
                guard !message.isEmpty else { return }
                let prefix = text.length == 0 ? "" : "\n\n"
                text.append(NSAttributedString(string: prefix + message, attributes: [
                    .font: UIFont.preferredFont(forTextStyle: style), .foregroundColor: color
                ]))
            }
            line("Exposition · " + advice.exposure, .headline, GlassKey.accentText)
            line(advice.signal, .subheadline, .secondaryLabel)
            line(advice.counsel, .body, .label)
            if !advice.rewrite.isEmpty {
                line("Proposition", .headline, GlassKey.accentText)
                line(advice.rewrite, .body, .label)
            }
            if !original.hasSelection {
                line("Extrait limité. Sélectionne le passage puis relance Nuance pour le remplacer.", .footnote, .secondaryLabel)
            }
            self.status.text = advice.source + " · " + summary
            self.detail.attributedText = text
            if original.canReplace(self.snapshot, with: advice.rewrite) {
                self.selectedSnapshot = original; self.rewrite = advice.rewrite
                self.apply.isHidden = false; self.apply.isEnabled = true
            }
        }
    }
    private func applyRewrite() {
        checkDocument()
        guard let original = selectedSnapshot, original.canReplace(snapshot, with: rewrite)
        else { showKeys(); status.text = "Sélection incertaine · relance Nuance"; return }
        let value = rewrite
        invalidate()
        textDocumentProxy.insertText(value)
        showKeys()
    }
    private func showContext() {
        checkDocument(); invalidate()
        importing = true
        showCard("")
        // Keyboard extension presents a small panel rather than opening other apps.
        keys.isHidden = false
        let row = UIStackView(); row.axis = .horizontal; row.spacing = 4; row.distribution = .fillEqually
        row.addArrangedSubview(button("Moi") { [weak self] in self?.importClipboard(.me) })
        row.addArrangedSubview(button("Autre") { [weak self] in self?.importClipboard(.other) })
        row.addArrangedSubview(button("Bloc") { [weak self] in self?.importClipboard(nil) })
        row.addArrangedSubview(button("Effacer") { [weak self] in self?.context.clear(); self?.updateContextLabel() })
        let rowHeight = row.heightAnchor.constraint(equalToConstant: 44)
        rowHeight.priority = UILayoutPriority(999)
        rowHeight.isActive = true
        keys.addArrangedSubview(row)
        updateContextLabel()
    }
    private func importClipboard(_ speaker: Speaker?) {
        checkDocument()
        guard importing else { return }
        // Deliberate tap only. Clipboard availability depends on platform permission.
        guard let text = UIPasteboard.general.string, !text.isEmpty else {
            detail.text = "Presse-papiers indisponible. Vérifie les autorisations ou passe par l'app Nuance."; return
        }
        if let speaker {
            guard text.count <= 1000 else { detail.text = "Message trop long (1 000 caractères maximum)."; return }
            context.add(text, as: speaker)
        } else {
            context.clear()
            context.importLabeled(text)
        }
        updateContextLabel()
    }
    private func updateContextLabel() {
        status.text = context.summary
        detail.text = """
        Colle avec Moi ou Autre, ou remplace le contexte avec Bloc (lignes « Moi: … » et « Autre: … »).
        3 derniers par personne · 1 000 caractères max. Les lignes non reconnues sont ignorées.
        Vérifie les auteurs puis touche Nuance. Clavier annule et efface.
        
        """ + context.turns.map { "\($0.speaker.rawValue) · \($0.text)" }.joined(separator: "\n")
    }
}
