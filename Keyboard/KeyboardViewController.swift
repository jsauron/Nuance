import UIKit

final class KeyboardViewController: UIInputViewController {
    private var context = ContextBuffer()
    private var documentID: UUID?
    private var analysisTask: Task<Void, Never>?
    private var generation = 0
    private var selectedSnapshot: DraftSnapshot?
    private var importing = false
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
    private lazy var apply = button("Remplacer la sélection") { [weak self] in self?.applyRewrite() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .secondarySystemBackground
        root.axis = .vertical; root.spacing = 5
        root.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(root)
        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: view.topAnchor, constant: 5),
            root.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -5),
            root.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 5),
            root.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -5)
        ])
        let height = view.heightAnchor.constraint(equalToConstant: 310)
        height.priority = .defaultHigh; height.isActive = true
        bar.axis = .horizontal; bar.spacing = 5; bar.distribution = .fillEqually
        bar.addArrangedSubview(button("✦ Nuance") { [weak self] in self?.analyze() })
        bar.addArrangedSubview(button("Contexte") { [weak self] in self?.showContext() })
        bar.addArrangedSubview(button("Clavier") { [weak self] in self?.showKeys() })
        bar.heightAnchor.constraint(equalToConstant: 40).isActive = true
        root.addArrangedSubview(bar)
        status.font = .preferredFont(forTextStyle: .subheadline)
        status.textAlignment = .center
        status.adjustsFontSizeToFitWidth = true
        status.minimumScaleFactor = 0.75
        status.heightAnchor.constraint(greaterThanOrEqualToConstant: 24).isActive = true
        root.addArrangedSubview(status)
        detail.numberOfLines = 0; detail.font = .preferredFont(forTextStyle: .footnote)
        detail.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(detail)
        NSLayoutConstraint.activate([
            detail.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 6),
            detail.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -6),
            detail.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 6),
            detail.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -6),
            detail.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -12)
        ])
        root.addArrangedSubview(scroll); root.addArrangedSubview(apply)
        keys.axis = .vertical; keys.spacing = 4; keys.distribution = .fillEqually
        root.addArrangedSubview(keys)
        showKeys()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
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
        guard isViewLoaded else { return }
        checkDocument()
        context.clear()
        if !scroll.isHidden { showKeys() }
        else { invalidate(); refreshCue() }
    }
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        invalidate(); context.clear(); documentID = nil; detail.text = nil
        if isViewLoaded { showKeys(); status.text = nil }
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
        let sample = snapshot.draft
        guard scroll.isHidden else { return }
        let flagged = NuanceEngine.cue(sample) != nil
        status.backgroundColor = flagged ? .systemYellow : .clear
        status.textColor = flagged ? .black : .secondaryLabel
        status.text = flagged ? "Passage à relire · touche ✦ Nuance" :
            (sample.isEmpty ? "Nuance actif · écris ou sélectionne du texte" : "Touche ✦ Nuance pour analyser")

    }
    private func button(_ title: String, action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        var config = UIButton.Configuration.filled()
        config.title = title; config.baseBackgroundColor = .tertiarySystemBackground
        config.baseForegroundColor = .label; config.cornerStyle = .medium
        config.contentInsets = NSDirectionalEdgeInsets(top: 3, leading: 2, bottom: 3, trailing: 2)
        b.configuration = config
        b.titleLabel?.adjustsFontSizeToFitWidth = true
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return b
    }
    private func buildKeys() {
        for sub in keys.arrangedSubviews { keys.removeArrangedSubview(sub); sub.removeFromSuperview() }
        let rows = numeric ? ["1234567890", "@#€%&*-+=", "éèêàùç'.,?", "!:/;()ôîâë"] : ["azertyuiop", "qsdfghjklm", "wxcvbn'.,?"]
        for letters in rows {
            let row = UIStackView(); row.axis = .horizontal; row.spacing = 3; row.distribution = .fillEqually
            for char in letters {
                let value = shifted ? String(char).uppercased() : String(char)
                row.addArrangedSubview(button(value) { [weak self] in
                    guard let self else { return }
                    self.textDocumentProxy.insertText(value)
                    if self.shifted { self.shifted = false; self.buildKeys() }
                    self.refreshCue()
                })
            }
            keys.addArrangedSubview(row)
        }
        let bottom = UIStackView(); bottom.axis = .horizontal; bottom.spacing = 3; bottom.distribution = .fillEqually
        bottom.addArrangedSubview(button("🌐") { [weak self] in self?.advanceToNextInputMode() })
        bottom.addArrangedSubview(button(numeric ? "ABC" : "123") { [weak self] in guard let self else { return }; self.numeric.toggle(); self.buildKeys() })
        bottom.addArrangedSubview(button("⇧") { [weak self] in guard let self else { return }; self.shifted.toggle(); self.buildKeys() })
        bottom.addArrangedSubview(button("espace") { [weak self] in self?.textDocumentProxy.insertText(" "); self?.refreshCue() })
        bottom.addArrangedSubview(button("⌫") { [weak self] in self?.textDocumentProxy.deleteBackward(); self?.refreshCue() })
        bottom.addArrangedSubview(button("↵") { [weak self] in self?.textDocumentProxy.insertText("\n"); self?.refreshCue() })
        keys.addArrangedSubview(bottom)
    }
    private func showKeys() {
        invalidate()
        importing = false; context.clear(); detail.text = nil
        scroll.isHidden = true; apply.isHidden = true; keys.isHidden = false; buildKeys(); refreshCue()
    }
    private func showCard(_ message: String) {
        keys.isHidden = true; scroll.isHidden = false; apply.isHidden = true
        status.backgroundColor = .clear
        status.textColor = .label
        scroll.contentOffset = .zero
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
            self.detail.text = """
            Exposition : \(advice.exposure)
            \(advice.signal)

            Conseil : \(advice.counsel)

            \(advice.rewrite.isEmpty ? "" : "Proposition : " + advice.rewrite)

            \(advice.source) · \(turns.count) messages importés
            \(!original.hasSelection ? "Contexte de saisie limité. Sélectionne le texte à remplacer puis relance Nuance." : "")
            """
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
        for sub in keys.arrangedSubviews { keys.removeArrangedSubview(sub); sub.removeFromSuperview() }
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
        Vérifie les auteurs puis touche ✦ Nuance. Clavier annule et efface.
        
        """ + context.turns.map { "\($0.speaker.rawValue) · \($0.text)" }.joined(separator: "\n")
    }
}
