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
    #if QWERTY
    private let alphabet = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
    #else
    private let alphabet = ["azertyuiop", "qsdfghjklm", "wxcvbn"]
    #endif
    private var numeric = false
    private let root = UIStackView()
    private let bar = UIStackView()
    private let keys = KeyGrid()
    private let reading = UIStackView()
    private var reviewSnapshot: DraftSnapshot?
    private var fallbackTask: Task<Void, Never>?
    private var cueTask: Task<Void, Never>?
    private let status = UILabel()
    private let detail = UILabel()
    private let scroll = UIScrollView()
    private let surface = CAGradientLayer()
    private lazy var barHeight = bar.heightAnchor.constraint(equalToConstant: 38)
    private lazy var statusHeight = status.heightAnchor.constraint(equalToConstant: 20)
    private weak var switchKey: GlassKey?
    private var switchWidth: NSLayoutConstraint?
    private var symbolPage = 0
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
        bar.axis = .horizontal; bar.spacing = 5; bar.distribution = .fill
        bar.addArrangedSubview(review)
        let history = button("Contexte", symbol: "text.bubble") { [weak self] in self?.showContext() }
        history.accessibilityHint = "Ajouter des messages ou préciser ton intention"
        contextButton = history
        let typing = button("Clavier", symbol: "keyboard") { [weak self] in
            guard let self else { return }
            if self.editingContext { self.finishContextEdit(save: false) }
            else { self.showKeys() }
        }
        let settings = button("Réglages", symbol: "gearshape") {}
        settingsButton = settings
        settings.menu = UIMenu(children: [UIDeferredMenuElement.uncached { [weak self] completion in
            completion(self?.settingsMenu().children ?? [])
        }])
        settings.showsMenuAsPrimaryAction = true
        for control in [history, typing, settings] {
            bar.addArrangedSubview(control)
            control.widthAnchor.constraint(equalToConstant: 46).isActive = true
        }
        review.setTitle("✦  Nuance", for: .normal)
        barHeight.isActive = true
        root.addArrangedSubview(bar)
        status.font = .systemFont(ofSize: 13, weight: .medium)
        status.textAlignment = .center
        status.adjustsFontSizeToFitWidth = true
        status.minimumScaleFactor = 0.75
        statusHeight.isActive = true
        let strip = UIView()
        root.addArrangedSubview(strip)
        suggestions.distribution = .fillEqually
        suggestions.isHidden = true
        for child: UIView in [status, suggestions] {
            child.translatesAutoresizingMaskIntoConstraints = false
            strip.addSubview(child)
            NSLayoutConstraint.activate([
                child.leadingAnchor.constraint(equalTo: strip.leadingAnchor),
                child.trailingAnchor.constraint(equalTo: strip.trailingAnchor),
                child.topAnchor.constraint(equalTo: strip.topAnchor),
                child.bottomAnchor.constraint(equalTo: strip.bottomAnchor)
            ])
        }
        panel.clipsToBounds = true
        panel.layer.cornerRadius = 18
        panel.layer.cornerCurve = .continuous
        panel.layer.borderWidth = 1

        panel.contentView.addSubview(scroll)
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.indicatorStyle = .default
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
        // The grid always sizes the keyboard. A scroll view has no intrinsic height
        // and cannot replace the grid as the sizing view in self-sizing hosts.
        let body = UIView()
        root.addArrangedSubview(body)
        reading.axis = .vertical
        reading.spacing = 4
        reading.addArrangedSubview(panel)
        reading.addArrangedSubview(apply)
        panel.accessibilityIdentifier = "NuanceReviewPanel"
        detail.accessibilityIdentifier = "NuanceReviewText"
        keys.accessibilityIdentifier = "NuanceKeyGrid"
        for child in [keys as UIView, reading as UIView] {
            body.addSubview(child)
            child.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                child.topAnchor.constraint(equalTo: body.topAnchor),
                child.bottomAnchor.constraint(equalTo: body.bottomAnchor),
                child.leadingAnchor.constraint(equalTo: body.leadingAnchor),
                child.trailingAnchor.constraint(equalTo: body.trailingAnchor)
            ])
        }
        let minimum = body.heightAnchor.constraint(greaterThanOrEqualToConstant: 144)
        minimum.priority = UILayoutPriority(749)
        minimum.isActive = true
        keys.axis = .vertical; keys.spacing = 6; keys.distribution = .fillEqually
        reading.isHidden = true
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
        let caption: CGFloat = compact ? 20 : 27
        if statusHeight.constant != caption { statusHeight.constant = caption }
        let gap: CGFloat = compact ? 2 : 4
        if root.spacing != gap { root.spacing = gap }
        let keyGap: CGFloat = compact ? 3 : 6
        if keys.spacing != keyGap { keys.spacing = keyGap }
        let rowGap: CGFloat = tight ? 3 : 5
        for case let row as UIStackView in keys.arrangedSubviews where row.spacing != rowGap {
            row.spacing = rowGap
        }
        if !numeric, keys.arrangedSubviews.count == 4, alphabet[1].count == 9 {
            let row = keys.arrangedSubviews[1]
            let inset = (max(0, area.width - 10) + rowGap) / 20
            if row.layoutMargins.left != inset { row.layoutMargins = UIEdgeInsets(top: 0, left: inset, bottom: 0, right: inset) }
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
        automaticShift()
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
    private func fieldChanged(ownEdit: Bool = false) {
        guard attached, isViewLoaded else { return }
        if editingContext { cancelPrivateEdit(); return }
        if inserting { return }
        if !ownEdit { checkDocument() }
        if !reading.isHidden, let reviewSnapshot, reviewSnapshot == snapshot { return }
        if (staged && !ownEdit && sessionDraft != snapshot) || importing { clearContext() }
        if !reading.isHidden { showKeys() }
        else {
            invalidate()
            let token = generation
            cueTask = Task { [weak self] in
                do {
                    try await Task.sleep(for: .milliseconds(160))
                    try Task.checkCancellation()
                    self?.refreshCue()
                    try await Task.sleep(for: .milliseconds(940))
                    try Task.checkCancellation()
                } catch { return }
                guard let original = self?.automaticSnapshot(token),
                      SemanticCue.shouldConsult(original.draft),
                      let cue = await NuanceEngine.semanticCue(original.draft),
                      !Task.isCancelled, let self,
                      self.automaticSnapshot(token) == original else { return }
                self.displayCue(cue.question, indicator: cue.indicator, source: "IA Apple", sample: original.draft)
            }
        }
    }
    override func viewWillDisappear(_ animated: Bool) {
        attached = false
        stopTypingEffects()
        numeric = false
        symbolPage = 0
        keys.arrangedSubviews.forEach { $0.removeFromSuperview() }
        resetGesture()
        lastIndicator = .neutral
        super.viewWillDisappear(animated)
        invalidate(); clearContext(); documentID = nil; detail.text = nil
        importing = false
        if isViewLoaded {
            reading.isHidden = true
            apply.isHidden = true
            keys.isHidden = false
            review.markForReview(.neutral)
            review.setTitle("✦  Nuance", for: .normal)
            status.text = nil
        }
    }
    private func checkDocument() {
        let current = textDocumentProxy.documentIdentifier
        if documentID != current {
            stopTypingEffects()
            resetGesture()
            clearContext(); invalidate(); documentID = current
            if isViewLoaded { detail.text = "Nouveau champ : contexte effacé." }
        }
    }
    private func invalidate() {
        showingResult = false
        reviewSnapshot = nil
        fallbackTask?.cancel()
        fallbackTask = nil
        hideWords()
        cueTask?.cancel()
        cueTask = nil
        generation += 1; analysisTask?.cancel(); analysisTask = nil; selectedSnapshot = nil; rewrite = ""
        if isViewLoaded && apply.isEnabled { apply.isEnabled = false }
    }
    private func automaticSnapshot(_ token: Int) -> DraftSnapshot? {
        guard attached, viewIfLoaded?.window != nil, generation == token,
              reading.isHidden, !importing, !staged, context.turns.isEmpty else { return nil }
        let current = snapshot
        guard current.document == documentID, !current.hasSelection else { return nil }
        return current
    }
    private func refreshCue() {
        guard attached, reading.isHidden, !editingContext else { return }
        wordTask?.cancel()
        let current = snapshot
        let sample = current.draft
        let (indicator, hint) = ReadingCue.local(sample)
        displayCue(hint, indicator: indicator, source: "Règles locales", sample: sample)
        if hint == nil && !sample.isEmpty && sample.count <= 2000 {
            let choice = languageChoice
            let token = generation
            wordTask = Task { [weak self] in
                do { try await Task.sleep(for: .milliseconds(110)) } catch { return }
                let language = await Typing.detectLanguage(sample, preference: choice)
                guard !Task.isCancelled, let self, self.generation == token, self.attached,
                      self.reading.isHidden, !self.editingContext, self.snapshot == current else { return }
                self.language = language
                self.showWords(current)
            }
        }
    }
    private func displayCue(_ hint: String?, indicator: ReadingCue, source: String, sample: String) {
        if hint != nil { hideWords() }
        let now = ProcessInfo.processInfo.systemUptime
        if vibrations && indicator == .pause && lastIndicator != .pause && now - lastImpact >= 8 && view.window != nil {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.45)
            lastImpact = now
        }
        lastIndicator = indicator
        review.markForReview(indicator)
        review.setTitle(hint == nil ? "✦  Nuance" : "✦  " + indicator.rawValue + "  ›", for: .normal)
        review.accessibilityValue = hint.map { indicator.rawValue + ". " + $0 }
        status.textColor = indicator.ink
        if let hint {
            status.text = "● " + source + " · " + hint
        } else if sample.count > 2000 {
            status.text = "Sélectionne un extrait plus court"
        } else {
            status.text = sample.isEmpty ? "Écris ton message" : source + " · Touche Nuance pour un conseil"

        }

    }
    private func button(_ title: String, _ style: GlassKey.Style = .pill, symbol: String? = nil,
                        action: @escaping () -> Void) -> GlassKey {
        let key = GlassKey(title, style: style, symbol: symbol)
        key.addAction(UIAction { [weak self] _ in self?.finishPending(); action() }, for: .touchUpInside)
        return key
    }

    private var wordTask: Task<Void, Never>?
    private let suggestions = UIStackView()
    private lazy var checker = UITextChecker()
    private var lastImpact: TimeInterval = -10
    private var lastIndicator = ReadingCue.neutral

    private func hideWords() {
        wordTask?.cancel()
        wordTask = nil
        guard !suggestions.isHidden || !suggestions.arrangedSubviews.isEmpty else { return }
        suggestions.arrangedSubviews.forEach { $0.removeFromSuperview() }
        suggestions.isHidden = true
        status.isHidden = false
    }
    private func correctedPhrase(_ text: String) -> String? {
        guard text.count <= 52, !text.contains(where: \.isNewline),
              text.allSatisfy({ $0.isLetter || $0 == " " }) else { return nil }
        var parts = text.components(separatedBy: " ")
        guard parts.count <= 7 else { return nil }
        for i in parts.indices {
            let word = parts[i]
            guard word.count >= 4, word.lowercased() == word else { continue }
            let range = NSRange(location: 0, length: word.utf16.count)
            if checker.rangeOfMisspelledWord(in: word, range: range, startingAt: 0, wrap: false, language: language) == range,
               let first = checker.guesses(forWordRange: range, in: word, language: language)?.first,
               first.allSatisfy({ $0.isLetter }) { parts[i] = first }
        }
        let candidate = parts.joined(separator: " ")
        return ReviewGuard.safeRewrite(candidate, draft: text) ? candidate : nil
    }
    private func showWords(_ original: DraftSnapshot) {
        guard original.before != nil, let after = original.after,
              textDocumentProxy.autocorrectionType != .no,
              textDocumentProxy.spellCheckingType != .no else { return }
        if original.hasSelection, let selected = original.selected, selected.contains(" ") {
            guard let corrected = correctedPhrase(selected) else { return }
            let control = UIButton(type: .system)
            control.setTitle("Corriger · " + corrected, for: .normal)
            control.addAction(UIAction { [weak self] _ in
                guard let self, self.attached, self.reading.isHidden, !self.editingContext,
                      original.canReplace(self.snapshot, with: corrected) else { return }
                self.edit(corrected)
            }, for: .touchUpInside)
            suggestions.addArrangedSubview(control)
            status.isHidden = true
            suggestions.isHidden = false
            return
        }
        if original.hasSelection {
            guard original.before?.last?.isLetter != true, after.first?.isLetter != true else { return }
        }
        let word: String
        if let selected = original.selected, !selected.isEmpty {
            word = selected
        } else {
            guard after.first?.isLetter != true, let before = original.before else { return }
            let suffix = before.reversed().prefix(while: { $0.isLetter })
            word = String(suffix.reversed())
            guard before.count > word.count || before.count < 32 else { return }
        }
        guard (2...32).contains(word.count), word.allSatisfy({ $0.isLetter }) else { return }
        let range = NSRange(location: 0, length: word.utf16.count)
        let miss = checker.rangeOfMisspelledWord(in: word, range: range, startingAt: 0, wrap: false, language: language)
        var choices = [String]()
        if miss == range {
            choices = checker.guesses(forWordRange: range, in: word, language: language) ?? []
        }
        if !original.hasSelection {
            choices += checker.completions(forPartialWordRange: range, in: word, language: language) ?? []
        }
        var seen = Set<String>()
        for candidate in choices where candidate != word && candidate.count <= 30 {
            guard seen.insert(candidate).inserted, candidate.allSatisfy({ $0.isLetter }) else { continue }
            let completes = candidate.lowercased().hasPrefix(word.lowercased()) && candidate.count > word.count
            let control = UIButton(type: .system)
            control.setTitle(candidate, for: .normal)
            control.titleLabel?.adjustsFontSizeToFitWidth = true
            control.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
            control.tintColor = GlassKey.accentText
            control.accessibilityHint = original.hasSelection ? "Corriger la sélection" : completes ? "Compléter" : "Sélectionne ce mot pour le corriger"
            control.addAction(UIAction { [weak self] _ in
                guard let self, self.attached, self.reading.isHidden, self.snapshot == original else { return }
                self.hideWords()
                if original.canReplace(self.snapshot, with: candidate) { self.edit(candidate) }
                else if !original.hasSelection && completes { self.edit(String(candidate.dropFirst(word.count))) }
                else { self.status.text = "Sélectionne le mot puis touche la correction" }
            }, for: .touchUpInside)
            suggestions.addArrangedSubview(control)
            if suggestions.arrangedSubviews.count == 3 { break }
        }
        if !suggestions.arrangedSubviews.isEmpty {
            status.isHidden = true
            suggestions.isHidden = false
        }
    }
    private weak var pendingKey: GlassKey?
    private var pendingTap: (() -> Void)?
    private var cursorX: CGFloat?
    private var accentChoices: [String] = []
    private let accents = UIStackView()
    private var accentIndex = 0
    private static let variants = ["a":"àâäáãåæ", "e":"éèêë", "i":"îïíì", "o":"ôöœóòõ",
                                   "u":"ùûüú", "c":"ç", "y":"ÿý", "n":"ñ", "s":"ß"]
    private func finishPending() {
        let tap = pendingTap
        pendingTap = nil
        pendingKey = nil
        tap?()
    }
    private func resetGesture() {
        pendingTap = nil
        pendingKey = nil
        cursorX = nil
        accents.removeFromSuperview()
        accentChoices = []
        keys.alpha = 1
    }
    private func typingKey(_ title: String, hold: Bool, action: @escaping () -> Void) -> GlassKey {
        let key = GlassKey(title, style: .letter)
        key.typingActivation = action
        key.addAction(UIAction { [weak self, weak key] _ in
            guard let self, let key else { return }
            self.finishPending()
            guard key.isDescendant(of: self.keys) else { return }
            if !hold { action(); self.showPreview(key); return }
            self.showPreview(key)
            self.pendingKey = key
            self.pendingTap = action
        }, for: .touchDown)
        if hold {
            key.addAction(UIAction { [weak self, weak key] _ in
                guard let self, let key, self.pendingKey === key else { return }
                self.finishPending()
            }, for: [.touchUpInside, .touchUpOutside])
            key.addAction(UIAction { [weak self, weak key] _ in
                guard let self, let key, self.pendingKey === key else { return }
                self.pendingTap = nil
                self.pendingKey = nil
            }, for: .touchCancel)
            let press = UILongPressGestureRecognizer(target: self, action: #selector(held(_:)))
            press.minimumPressDuration = 0.32
            press.allowableMovement = 18
            press.cancelsTouchesInView = false
            press.delaysTouchesEnded = false
            key.addGestureRecognizer(press)
            key.accessibilityHint = title == "espace" ? "Maintenir et glisser pour déplacer le curseur" : "Maintenir pour les accents"
        }
        return key
    }
    @objc private func held(_ gesture: UILongPressGestureRecognizer) {
        guard attached, reading.isHidden, let key = gesture.view as? GlassKey,
              key.isDescendant(of: keys) else { return }
        let point = gesture.location(in: view)
        switch gesture.state {
        case .began:
            guard pendingKey === key else { return }
            resetGesture()
            if key.accessibilityLabel == "espace" {
                guard !editingContext else { return }
                cursorX = point.x
                keys.alpha = 0.55
                return
            }
            guard let title = key.title(for: .normal), let variants = Self.variants[title.lowercased()] else { return }
            accentChoices = variants.map { shifted ? String($0).uppercased() : String($0) }
            accents.arrangedSubviews.forEach { $0.removeFromSuperview() }
            accents.distribution = .fillEqually
            accents.backgroundColor = .secondarySystemBackground
            accents.layer.cornerRadius = 9
            accents.clipsToBounds = true
            accents.isUserInteractionEnabled = false
            let width = min(view.bounds.width - 10, CGFloat(accentChoices.count) * 37)
            let x = max(5, min(point.x - 18, view.bounds.width - width - 5))
            accents.frame = CGRect(x: x, y: max(0, key.convert(key.bounds, to: view).minY - 44), width: width, height: 42)
            for value in accentChoices {
                let label = UILabel()
                label.font = .systemFont(ofSize: 23)
                label.textAlignment = .center
                label.text = value
                accents.addArrangedSubview(label)
            }
            view.addSubview(accents)
            highlightAccent(0)
        case .changed:
            if let x = cursorX {
                let steps = Int((point.x - x) / 10)
                if steps != 0 {
                    cursorX = x + CGFloat(steps) * 10
                    textDocumentProxy.adjustTextPosition(byCharacterOffset: steps)
                }
            } else if !accentChoices.isEmpty {
                let relative = (point.x - accents.frame.minX) / max(1, accents.bounds.width)
                highlightAccent(min(accentChoices.count - 1, max(0, Int(relative * CGFloat(accentChoices.count)))))
            }
        case .ended:
            let value = accentChoices.isEmpty ? nil : accentChoices[accentIndex]
            resetGesture()
            if let value {
                edit(value)
                if shifted && !caps { updateShift(false) }
            }
        case .failed, .cancelled:
            if cursorX != nil || !accentChoices.isEmpty { resetGesture() }
        default: break
        }
    }
    private func highlightAccent(_ index: Int) {
        accentIndex = index
        for (i, item) in accents.arrangedSubviews.enumerated() {
            item.backgroundColor = i == index ? .systemBlue : .clear
            (item as? UILabel)?.textColor = i == index ? .white : .label
        }
    }
    private var caps = false
    private var shiftTime = -10.0
    private var spaceTime = -10.0
    private var previousSpace: DraftSnapshot?
    private var spaceExpiry: Task<Void, Never>?
    private var repeatTask: Task<Void, Never>?
    private var previewTask: Task<Void, Never>?
    private let preview = UILabel()
    private var language = "fr_FR"
    private var languageChoice: String { UserDefaults.standard.string(forKey: "spelling") ?? "auto" }
    private var vibrations: Bool { !UserDefaults.standard.bool(forKey: "muteImpact") }
    private var regularField: Bool {
        switch textDocumentProxy.keyboardType ?? .default {
        case .default, .twitter: return true
        default: return false
        }
    }
    private func clearSpace() {
        previousSpace = nil
        spaceExpiry?.cancel()
        spaceExpiry = nil
    }
    private func stopTypingEffects() {
        clearSpace()
        repeatTask?.cancel()
        repeatTask = nil
        previewTask?.cancel()
        preview.removeFromSuperview()
        preview.text = nil
        shiftTime = -10
        caps = false
        shifted = false
    }
    private func automaticShift() {
        guard !numeric, !caps, regularField, !editingContext,
              textDocumentProxy.autocapitalizationType != UITextAutocapitalizationType.none,
              let before = textDocumentProxy.documentContextBeforeInput else { return }
        let enabled = Typing.startsSentence(before)
        if shifted != enabled { updateShift(enabled) }
    }
    private func shiftTapped() {
        let now = ProcessInfo.processInfo.systemUptime
        if caps { caps = false; updateShift(false); shiftTime = -10 }
        else if now - shiftTime < 0.32 {
            caps = true
            updateShift(true)
            shiftTime = -10
        } else { updateShift(!shifted); shiftTime = now }
    }
    private func showPreview(_ key: GlassKey) {
        guard !editingContext, !UserDefaults.standard.bool(forKey: "hideLetters"), !UIAccessibility.isVoiceOverRunning, !numeric, let value = key.title(for: .normal),
              value.count == 1, value.first?.isLetter == true else { return }
        previewTask?.cancel()
        preview.text = value
        preview.textAlignment = .center
        preview.font = .systemFont(ofSize: 30, weight: .medium)
        preview.backgroundColor = .secondarySystemBackground
        preview.layer.cornerRadius = 10
        preview.clipsToBounds = true
        preview.isUserInteractionEnabled = false
        let rect = key.convert(key.bounds, to: view)
        preview.frame = CGRect(x: max(3, min(view.bounds.width - 49, rect.midX - 23)), y: max(0, rect.minY - 44), width: 46, height: 44)
        view.addSubview(preview)
        previewTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(110)) } catch { return }
            self?.preview.removeFromSuperview()
            self?.preview.text = nil
        }
    }
    private func backspaceKey() -> GlassKey {
        let key = GlassKey("Effacer", style: .utility, symbol: "delete.left")
        key.typingActivation = { [weak self] in self?.edit(nil) }
        key.addAction(UIAction { [weak self] _ in
            guard let self, self.attached else { return }
            self.finishPending()
            self.repeatTask?.cancel()
            let id = self.textDocumentProxy.documentIdentifier
            let selected = self.textDocumentProxy.selectedText?.isEmpty == false
            self.edit(nil)
            guard !selected else { return }
            self.repeatTask = Task { [weak self, weak key] in
                do {
                    try await Task.sleep(for: .milliseconds(430))
                    while !Task.isCancelled, key?.isTracking == true, key?.isTouchInside == true,
                          self?.attached == true, self?.reading.isHidden == true,
                          self?.textDocumentProxy.documentIdentifier == id,
                          self?.textDocumentProxy.selectedText?.isEmpty != false {
                        self?.edit(nil)
                        try await Task.sleep(for: .milliseconds(95))
                    }
                } catch { return }
            }
        }, for: .touchDown)
        key.addAction(UIAction { [weak self] _ in self?.repeatTask?.cancel() },
                      for: [.touchCancel, .touchUpInside, .touchUpOutside, .touchDragExit])
        return key
    }
    private func edit(_ value: String?) {
        shiftTime = -10
        if editingContext {
            guard attached, documentID == textDocumentProxy.documentIdentifier else { cancelPrivateEdit(); return }
            if let value {
                if value == "\n" { finishContextEdit(save: true); return }
                if editBuffer.count + value.count <= editLimit { editBuffer += value }
            } else if !editBuffer.isEmpty { editBuffer.removeLast() }
            status.text = editBuffer.isEmpty ? "Écris ici puis touche Valider" : String(editBuffer.suffix(46))
            return
        }
        guard attached, reading.isHidden, !importing else { return }
        if documentID != textDocumentProxy.documentIdentifier {
            checkDocument()
            guard value != nil else { return }
        }
        let now = ProcessInfo.processInfo.systemUptime
        let previous = previousSpace
        clearSpace()
        if staged && sessionDraft != snapshot { clearContext() }
        inserting = true
        if value == " ", regularField, !numeric, textDocumentProxy.selectedText?.isEmpty != false {
            let current = snapshot
            if let previous, now - spaceTime < 0.38, Typing.canFinish(previous, current), snapshot == current {
                // Only the space just inserted by this keyboard is eligible.
                textDocumentProxy.deleteBackward()
                if snapshot == previous { textDocumentProxy.insertText(". ") }
            } else {
                textDocumentProxy.insertText(" ")
                previousSpace = current
                spaceTime = now
                spaceExpiry = Task { [weak self] in
                    do { try await Task.sleep(for: .milliseconds(390)) } catch { return }
                    self?.previousSpace = nil
                }
            }
        } else if let value {
            let output = numeric && regularField && textDocumentProxy.selectedText?.isEmpty != false
                ? Typing.punctuation(value, before: textDocumentProxy.documentContextBeforeInput ?? "", language: language) : value
            textDocumentProxy.insertText(output)
        } else { textDocumentProxy.deleteBackward() }
        inserting = false
        if staged { sessionDraft = snapshot }
        fieldChanged(ownEdit: true)
        if value == " " || value == "\n" || value == nil { automaticShift() }
    }

    private func updateShift(_ enabled: Bool) {
        shifted = enabled
        for case let row as UIStackView in keys.arrangedSubviews.prefix(3) {
            for case let key as GlassKey in row.arrangedSubviews {
                if key.accessibilityLabel == "Majuscule" {
                    let icon = caps ? "capslock.fill" : enabled ? "shift.fill" : "shift"
                    key.setImage(UIImage(systemName: icon, withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .medium)), for: .normal)
                } else if let title = key.title(for: .normal), title.count == 1 {
                    let value = enabled ? title.uppercased() : title.lowercased()
                    key.setTitle(value, for: .normal)
                    key.accessibilityLabel = value
                }
            }
        }
    }

    private func returnToLetters() {
        guard numeric else { return }
        numeric = false
        symbolPage = 0
        buildKeys()
        automaticShift()
    }

    private func buildKeys() {
        repeatTask?.cancel()
        resetGesture()
        keys.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let pages = [
            ["1234567890", "-/:;()€&@\"", ".,?!’"],
            ["[]{}#%^*+=", "_\\|~<>$£¥•", ".,?!’"],
            ["éèêëàâùûîï", "çôœäöüÿ«»…", ".,?!’"]
        ]
        let numbers = pages[symbolPage]
        let rows = numeric ? numbers : alphabet
        for (index, letters) in rows.enumerated() {
            let row = UIStackView()
            row.spacing = 4
            row.distribution = .fillEqually
            let controls = index == 2
            if !numeric && letters.count < 10 {
                // Keep the letter pitch close to the ten-key first row.
                if !controls {
                    row.isLayoutMarginsRelativeArrangement = true
                    row.layoutMargins = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
                } else {
                    row.distribution = .fill
                }
            }
            if controls && numeric {
                row.addArrangedSubview(button(["#+=", "éè", "123"][symbolPage], .utility) { [weak self] in
                    guard let self else { return }
                    self.symbolPage = (self.symbolPage + 1) % 3
                    self.buildKeys()
                })
            } else if controls {
                row.addArrangedSubview(button("Majuscule", .utility, symbol: shifted ? "shift.fill" : "shift") { [weak self] in
                    guard let self else { return }
                    self.shiftTapped()
                })
            }
            for char in letters {
                let value = shifted ? String(char).uppercased() : String(char)
                row.addArrangedSubview(typingKey(value, hold: !numeric && Self.variants[String(char)] != nil) { [weak self] in
                    guard let self else { return }
                    self.edit(self.shifted ? String(char).uppercased() : String(char))
                    if self.shifted && !self.caps { self.updateShift(false) }
                    if self.numeric && (char == "’" || (self.symbolPage == 2 && char.isLetter)) { self.returnToLetters() }
                })
            }
            if controls {
                row.addArrangedSubview(backspaceKey())
            }
            if controls && !numeric {
                let buttons = row.arrangedSubviews
                let width = buttons[1].widthAnchor
                let ratio = (10 - CGFloat(letters.count)) / 2
                for (i, key) in buttons.enumerated() where i != 1 {
                    let multiplier: CGFloat = (i == 0 || i == buttons.count - 1) ? ratio : 1
                    key.widthAnchor.constraint(equalTo: width, multiplier: multiplier).isActive = true
                }
            }
            keys.addArrangedSubview(row)
        }
        let bottom = UIStackView()
        bottom.spacing = 5
        let mode = button(numeric ? "ABC" : "123", .utility) { [weak self] in
            guard let self else { return }
            self.caps = false
            self.shifted = false
            self.numeric.toggle()
            self.symbolPage = 0
            self.buildKeys()
        }
        let globe = GlassKey("Changer de clavier", style: .utility, symbol: "globe")
        switchKey = globe
        globe.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
        let space = typingKey("espace", hold: true) { [weak self] in
            self?.edit(" ")
            self?.returnToLetters()
        }
        space.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        let enter = button("↵", .enter) { [weak self] in self?.edit("\n") }
        enter.accessibilityLabel = "Retour"
        enter.accessibilityHint = "Insérer un saut de ligne"
        enter.titleLabel?.font = .systemFont(ofSize: 25, weight: .semibold)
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
        importing = false; clearContext(); detail.text = nil
        reading.isHidden = true; apply.isHidden = true; keys.isHidden = false; buildKeys(); refreshCue()
    }
    private func showCard(_ message: String) {
        clearSpace()
        repeatTask?.cancel()
        resetGesture()
        keys.isHidden = true
        reading.isHidden = false
        apply.isHidden = true
        view.setNeedsLayout()
        review.markForReview(.neutral)
        review.accessibilityLabel = "Nuance"
        review.setTitle("✦  Nuance", for: .normal)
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
        if editingContext { finishContextEdit(save: true); return }
        if !reading.isHidden && !importing { showKeys(); return }
        checkDocument(); invalidate()
        if staged {
            if sessionDraft != snapshot { clearContext(); showKeys(); return }
            showContext()
            status.text = "Vérifie les extraits · touche Nuance pour confirmer"
            return
        }
        let original = snapshot
        let draft = original.draft
        let options = details
        let summary = context.turns.isEmpty ? "Avec précisions" : context.summary
        guard !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            if importing { status.text = "Écris d’abord ta réponse, puis ajoute le contexte" }
            else { status.text = "Texte indisponible"; showCard("Sélectionne le passage dans la zone de saisie, puis touche Nuance.") }
            return
        }

        let token = generation

        let turns = context.consume()
        clearContext()
        reviewSnapshot = original
        showCard("Analyse en cours…")
        review.setTitle("Retour au clavier", for: .normal)
        review.accessibilityLabel = "Retour au clavier"
        let local = NuanceEngine.fallback(draft, context: turns, details: options)
        detail.text = local.rewrite.isEmpty ? local.counsel : "Proposition locale\n" + local.rewrite + "\n\n" + local.counsel
        status.text = "Règles locales · vérification en cours…"
        if NuanceEngine.availability != "Disponible" {
            present(local.withReason(NuanceEngine.availability), original: original, options: options, summary: summary, turns: turns)
            return
        }
        fallbackTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(15)) } catch { return }
            guard let self, !Task.isCancelled, self.generation == token, !self.showingResult else { return }
            self.analysisTask?.cancel()
            self.present(local.withReason("Délai IA dépassé"), original: original, options: options, summary: summary, turns: turns)
        }
        analysisTask = Task { [weak self] in
            let advice = await NuanceEngine.analyze(draft, context: turns, details: options)
            guard let self, !Task.isCancelled, self.generation == token, self.viewIfLoaded?.window != nil else { return }
            self.fallbackTask?.cancel()
            self.present(advice, original: original, options: options, summary: summary, turns: turns)
        }
    }
    private func present(_ advice: Advice, original: DraftSnapshot, options: ReviewContext,
                         summary: String, turns: [Turn]) {
        guard attached, viewIfLoaded?.window != nil, !reading.isHidden, !showingResult else { return }
        guard snapshot == original else {
            showKeys()
            status.text = "Le texte a changé · relance Nuance"
            return
        }
        let text = NSMutableAttributedString(string: "")
        func line(_ message: String, _ style: UIFont.TextStyle, _ color: UIColor) {
            guard !message.isEmpty else { return }
            let prefix = text.length == 0 ? "" : "\n"
            let paragraph = NSMutableParagraphStyle()
            paragraph.paragraphSpacingBefore = 7
            paragraph.lineSpacing = 2
            text.append(NSAttributedString(string: prefix + message, attributes: [
                .paragraphStyle: paragraph, .font: UIFont.preferredFont(forTextStyle: style), .foregroundColor: color
            ]))
        }
        if !options.situation.isEmpty && advice.source.contains("sans IA") {
            line("Les règles locales n’ont pas interprété la situation libre.", .footnote, .secondaryLabel)
        }
        if !advice.rewrite.isEmpty {
            let label = advice.signal == "Lisibilité" ? "Ponctuation" : (advice.rewrite.count < original.draft.count ? "Version courte" : "Autre formulation")
            line(label, .subheadline, GlassKey.accentText)
            line(advice.rewrite, .body, .label)
        }
        line(advice.counsel, .body, .label)
        line(advice.signal, .subheadline, GlassKey.accentText)
        if advice.rewrite.isEmpty {
            line("Pas de variante suffisamment fidèle. Ton texte est intact.", .footnote, .secondaryLabel)
        }
        line("Exposition · " + advice.exposure, .footnote, .secondaryLabel)
        if original.hasSelection && !advice.rewrite.isEmpty && !original.canReplace(snapshot, with: advice.rewrite) {
            line("Sélection non vérifiable. Tu peux lire la proposition sans modifier le texte.", .footnote, .secondaryLabel)
        }
        if !original.hasSelection && !advice.rewrite.isEmpty {
            line("Extrait limité. Sélectionne le passage puis relance Nuance pour le remplacer.", .footnote, .secondaryLabel)
        }
        self.status.text = advice.source
        if !turns.isEmpty || !options.isEmpty { line(summary, .footnote, .secondaryLabel) }
        if !turns.isEmpty {
            line(advice.source.contains("sans IA") ? "Extraits fournis aux règles locales." : "Extraits fournis à l’IA locale.", .footnote, .secondaryLabel)
        }
        self.showingResult = true
        self.review.setTitle("Garder mes mots", for: .normal)
        self.review.accessibilityLabel = "Garder mes mots"
        self.detail.attributedText = text
        self.scroll.contentOffset = .zero
        if original.canReplace(self.snapshot, with: advice.rewrite) {
            self.selectedSnapshot = original; self.rewrite = advice.rewrite
            self.apply.isHidden = false; self.apply.isEnabled = true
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
    private enum EditTarget { case situation, turn(Int), add(Speaker) }
    private var editTarget: EditTarget?
    private var editBuffer = ""
    private var editingContext: Bool { editTarget != nil }
    private var editLimit: Int {
        if case .situation? = editTarget { return 400 }
        return 1000
    }
    private var showingResult = false
    private var staged = false
    private var sessionDraft: DraftSnapshot?
    private var sessionExpiry: Task<Void, Never>?
    private var inserting = false
    private weak var contextButton: GlassKey?
    private weak var settingsButton: GlassKey?
    private var hasContext: Bool { !context.turns.isEmpty || !details.isEmpty }
    private func armSession() {
        guard importing, hasContext, attached else { return }
        invalidate()
        staged = true
        sessionDraft = snapshot
        importing = false
        contextList.arrangedSubviews.forEach { $0.removeFromSuperview() }
        contextScroll.removeFromSuperview()
        scroll.isHidden = false
        reading.isHidden = true
        keys.isHidden = false
        buildKeys()
        automaticShift()
        contextButton?.setImage(UIImage(systemName: "text.bubble.fill"), for: .normal)
        contextButton?.accessibilityValue = "Contexte en attente de confirmation"
        status.text = "Contexte en attente · touche Nuance pour vérifier"
        sessionExpiry?.cancel()
        sessionExpiry = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(120)) } catch { return }
            guard let self, self.staged else { return }
            self.clearContext()
            self.showKeys()
            self.status.text = "Contexte expiré"
        }
    }
    private func beginContextEdit(_ target: EditTarget, text: String = "") {
        guard importing else { return }
        invalidate()
        clearSpace()
        editTarget = target
        editBuffer = text
        reading.isHidden = true
        keys.isHidden = false
        numeric = false
        shifted = false
        caps = false
        buildKeys()
        review.setTitle("Valider", for: .normal)
        review.accessibilityLabel = "Valider"
        contextButton?.isEnabled = false
        settingsButton?.isEnabled = false
        status.text = text.isEmpty ? "Note privée · valide avec ↵" : String(text.suffix(46))
        status.textColor = .label
    }
    private func finishContextEdit(save: Bool) {
        guard let target = editTarget else { return }
        let text = editBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
        if save {
            switch target {
            case .situation: details.situation = text
            case .turn(let index):
                guard context.edit(index, text: text) else { status.text = "Message vide ou trop long"; return }
            case .add(let speaker):
                guard !text.isEmpty else { status.text = "Écris le message ou annule"; return }
                guard !context.isDuplicate(text, as: speaker) else { status.text = "Déjà ajouté · corrige ou annule"; return }
                context.add(text, as: speaker)
            }
        }
        resetContextEditor()
        showContext()
    }
    private func cancelPrivateEdit() {
        repeatTask?.cancel()
        resetGesture()
        clearContext()
        invalidate()
        showCard("Le champ a changé. La note privée a été effacée. Touche le clavier pour reprendre.")
        status.text = "Saisie suspendue"
    }
    private func resetContextEditor() {
        editTarget = nil
        editBuffer = ""
        contextButton?.isEnabled = true
        settingsButton?.isEnabled = true
        if isViewLoaded { review.accessibilityLabel = "Nuance" }
    }
    private func testModel() {
        guard attached, !editingContext else { return }
        invalidate()
        clearContext()
        showCard("Test en cours avec une question fictive en français. Ton texte reste intact.")
        review.setTitle("Retour au clavier", for: .normal)
        review.accessibilityLabel = "Retour au clavier"
        status.text = "IA Apple · Test dans le clavier"
        status.accessibilityIdentifier = "NuanceModelStatus"
        let token = generation
        fallbackTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(25)) } catch { return }
            guard let self, self.generation == token else { return }
            self.analysisTask?.cancel()
            self.detail.text = "Aucune réponse en 25 secondes. Les règles locales restent disponibles."
            self.status.text = "IA Apple · Délai dépassé"
        }
        analysisTask = Task { [weak self] in
            let result = await NuanceEngine.probe()
            guard let self, self.generation == token, self.attached, !Task.isCancelled else { return }
            self.fallbackTask?.cancel()
            self.status.text = "IA Apple · " + result
            self.detail.text = result == "Génération confirmée"
                ? "Le modèle a répondu depuis ce clavier. Une relecture peut encore utiliser les règles locales si le conseil généré ne passe pas les vérifications."
                : "Le clavier utilise les règles locales. " + result + ". Compare avec le test dans Nuance → Confidentialité."
            if ProcessInfo.processInfo.environment["NUANCE_EPHEMERAL_SIM"] == "1" {
                print("MODEL_PROBE", result)
            }
        }
    }
    private func settingsMenu() -> UIMenu {
        let languageActions = [("auto", "Automatique"), ("fr_FR", "Français"), ("en_US", "English")].map { code, title in
            UIAction(title: title, state: languageChoice == code ? .on : .off) { [weak self] _ in
                UserDefaults.standard.set(code, forKey: "spelling")
                self?.refreshCue()
            }
        }
        return UIMenu(children: [
            UIAction(title: "Tester l’IA du clavier", image: UIImage(systemName: "brain")) { [weak self] _ in self?.testModel() },
            UIMenu(title: "Langue des corrections", children: languageActions),
            UIAction(title: "Vibration sur Pause", state: vibrations ? .on : .off) { [weak self] _ in
                guard let self else { return }
                UserDefaults.standard.set(self.vibrations, forKey: "muteImpact")
            },
            UIAction(title: "Aperçu des lettres", state: UserDefaults.standard.bool(forKey: "hideLetters") ? .off : .on) { _ in
                let defaults = UserDefaults.standard
                defaults.set(!defaults.bool(forKey: "hideLetters"), forKey: "hideLetters")
            },
            UIAction(title: "Expiration des choix après 24 h", state: ContextPreferences.expires ? .on : .off) { _ in
                ContextPreferences.expires.toggle()
            },
            UIAction(title: "Oublier les choix de ce clavier", attributes: .destructive) { [weak self] _ in
                ContextPreferences.forget()
                if self?.importing == true { self?.updateContextLabel() }
            },
            UIAction(title: "Accès complet · " + (attached ? (hasFullAccess ? "actif" : "inactif") : "à vérifier"), attributes: .disabled) { _ in },
            UIAction(title: "IA locale · " + NuanceEngine.availability, attributes: .disabled) { _ in }
        ])
    }

    private var details = ReviewContext()
    private let contextScroll = UIScrollView()
    private let contextList = UIStackView()
    private func clearContext() {
        if editingContext { repeatTask?.cancel(); resetGesture(); status.text = nil }
        resetContextEditor()
        staged = false
        sessionDraft = nil
        sessionExpiry?.cancel()
        sessionExpiry = nil
        contextButton?.setImage(UIImage(systemName: "text.bubble"), for: .normal)
        contextButton?.accessibilityValue = nil
        context.clear()
        details = ReviewContext()
        importing = false
        contextList.arrangedSubviews.forEach { $0.removeFromSuperview() }
        contextScroll.removeFromSuperview()
        scroll.isHidden = false
    }
    private func showContext() {
        if attached { checkDocument() }
        invalidate()
        if staged && sessionDraft != snapshot { clearContext() }
        staged = false
        sessionDraft = nil
        sessionExpiry?.cancel()
        importing = true
        showCard("")
        contextScroll.contentOffset = .zero
        scroll.isHidden = true
        contextScroll.translatesAutoresizingMaskIntoConstraints = false
        if contextScroll.superview == nil {
            panel.contentView.addSubview(contextScroll)
            NSLayoutConstraint.activate([
                contextScroll.leadingAnchor.constraint(equalTo: panel.contentView.leadingAnchor),
                contextScroll.trailingAnchor.constraint(equalTo: panel.contentView.trailingAnchor),
                contextScroll.topAnchor.constraint(equalTo: panel.contentView.topAnchor),
                contextScroll.bottomAnchor.constraint(equalTo: panel.contentView.bottomAnchor)
            ])
        }
        if contextList.superview == nil {
            contextList.axis = .vertical
            contextList.spacing = 8
            contextList.translatesAutoresizingMaskIntoConstraints = false
            contextScroll.addSubview(contextList)
            let content = contextScroll.contentLayoutGuide
            NSLayoutConstraint.activate([
                contextList.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 8),
                contextList.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -8),
                contextList.topAnchor.constraint(equalTo: content.topAnchor, constant: 8),
                contextList.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -8),
                contextList.widthAnchor.constraint(equalTo: contextScroll.frameLayoutGuide.widthAnchor, constant: -16)
            ])
        }
        updateContextLabel()
    }

    private func pasteButton(_ label: String, speaker: Speaker?, situation: Bool = false) -> UIView {
        let target = PasteTarget(label: label)
        target.receive = { [weak self, weak target] text in
            guard let self, let target, target.window != nil, self.attached,
                  self.importing, !self.editingContext, self.documentID == self.textDocumentProxy.documentIdentifier else { return }
            guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                self.status.text = "Collage indisponible · saisis le texte ci-dessous"
                return
            }
            if situation {
                guard text.count <= 400 else { self.status.text = "400 caractères maximum"; return }
                self.details.situation = text
                self.updateContextLabel()
            } else { self.acceptPaste(text, speaker: speaker) }
        }
        return target
    }
    private func acceptPaste(_ text: String, speaker: Speaker?) {
        if let speaker {
            guard text.count <= 1000 else { status.text = "1 000 caractères maximum par message"; return }
            guard !context.isDuplicate(text, as: speaker) else {
                status.text = "Doublon · ce message est déjà dans le contexte"
                return
            }
            context.add(text, as: speaker)
        } else {
            var incoming = ContextBuffer()
            incoming.importLabeled(text)
            guard !incoming.turns.isEmpty else {
                status.text = "Utilise une ligne « Moi: … » ou « Autre: … » par message"
                return
            }
            context = incoming
        }
        updateContextLabel()
        if Set(context.turns.map { $0.speaker.rawValue + LocalReview.normalized($0.text) }).count != context.turns.count {
            status.text = "Doublon possible · vérifie les bulles"
        }
    }

    private func updateContextLabel() {
        guard importing else { return }
        contextList.arrangedSubviews.forEach { $0.removeFromSuperview() }
        status.text = context.turns.isEmpty ? "Contexte facultatif · pour cette réponse" : context.summary + " · Vérifie puis touche Nuance"
        func row(_ buttons: [UIView]) {
            let line = UIStackView(arrangedSubviews: buttons)
            line.spacing = 5
            line.distribution = .fillEqually
            line.heightAnchor.constraint(equalToConstant: 38).isActive = true
            contextList.addArrangedSubview(line)
        }
        func note(_ text: String) {
            let label = UILabel()
            label.font = .preferredFont(forTextStyle: .footnote)
            label.textColor = .secondaryLabel
            label.numberOfLines = 0
            label.text = text
            contextList.addArrangedSubview(label)
        }
        row([
            pasteButton("Reçu", speaker: .other),
            pasteButton("Envoyé", speaker: .me),
            pasteButton("Échange", speaker: nil)
        ])
        let relation = button(details.relationship.rawValue + " ⌄") {}
        relation.showsMenuAsPrimaryAction = true
        relation.menu = UIMenu(children: Relationship.allCases.map { option in
            UIAction(title: option == .unspecified ? "Sans précision" : option.rawValue,
                     state: details.relationship == option ? .on : .off) { [weak self] _ in
                guard let self, self.importing else { return }
                self.details.relationship = option
                self.updateContextLabel()
            }
        })
        let goal = button(details.intention.rawValue + " ⌄") {}
        goal.showsMenuAsPrimaryAction = true
        goal.menu = UIMenu(children: Intention.allCases.map { option in
            UIAction(title: option == .unspecified ? "Sans précision" : option.rawValue,
                     state: details.intention == option ? .on : .off) { [weak self] _ in
                guard let self, self.importing else { return }
                self.details.intention = option
                self.updateContextLabel()
            }
        })
        row([relation, goal])
        if hasContext {
            row([button("Écrire avec ce contexte", .primary) { [weak self] in self?.armSession() }])
            note("Bulle pleine pendant 2 min. Touche Nuance pour confirmer les extraits avant analyse.")
        }
        row([button("+ Reçu") { [weak self] in self?.beginContextEdit(.add(.other)) },
             button("+ Envoyé") { [weak self] in self?.beginContextEdit(.add(.me)) },
             button("Situation") { [weak self] in
                 guard let self else { return }
                 self.beginContextEdit(.situation, text: self.details.situation)
             }])
        if ContextPreferences.saved != nil {
            row([
                button("Reprendre") { [weak self] in
                    guard let self else { return }
                    guard let saved = ContextPreferences.saved else { self.updateContextLabel(); return }
                    self.details.relationship = saved.relationship
                    self.details.intention = saved.intention
                    self.updateContextLabel()
                },
                button("Oublier") { [weak self] in
                    ContextPreferences.forget()
                    self?.updateContextLabel()
                }
            ])
            note("Choix enregistrés sur ce clavier · aucune réactivation automatique")
        }
        for (index, turn) in context.turns.enumerated() {
            let mine = turn.speaker == .me
            let bubble = UIStackView()
            bubble.axis = .vertical
            bubble.spacing = 2
            bubble.isLayoutMarginsRelativeArrangement = true
            bubble.layoutMargins = UIEdgeInsets(top: 2, left: 12, bottom: 10, right: 12)
            bubble.layer.cornerRadius = 16
            bubble.backgroundColor = mine ? UIColor.systemBlue.withAlphaComponent(0.17) : .secondarySystemBackground
            let author = UIButton(type: .system)
            author.setTitle(mine ? "Moi ⇄" : "Autre ⇄", for: .normal)
            author.accessibilityHint = "Changer l’auteur"
            author.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                guard self.context.swapAuthor(index) else {
                    self.status.text = "Déjà trois messages pour cet auteur"
                    return
                }
                self.updateContextLabel()
            }, for: .touchUpInside)
            let remove = UIButton(type: .system)
            remove.setImage(UIImage(systemName: "xmark.circle"), for: .normal)
            remove.accessibilityLabel = "Supprimer le message"
            remove.addAction(UIAction { [weak self] _ in
                self?.context.remove(index)
                self?.updateContextLabel()
            }, for: .touchUpInside)
            let change = UIButton(type: .system)
            change.setTitle("Modifier", for: .normal)
            change.addAction(UIAction { [weak self] _ in
                guard let self, self.context.turns.indices.contains(index) else { return }
                self.beginContextEdit(.turn(index), text: self.context.turns[index].text)
            }, for: .touchUpInside)
            let actions = UIStackView(arrangedSubviews: [author, UIView(), change, remove])
            actions.heightAnchor.constraint(equalToConstant: 34).isActive = true
            remove.widthAnchor.constraint(equalToConstant: 40).isActive = true
            bubble.addArrangedSubview(actions)
            let label = UILabel()
            label.numberOfLines = 0
            label.font = .preferredFont(forTextStyle: .subheadline)
            label.text = turn.text
            bubble.addArrangedSubview(label)
            let gap = UIView()
            gap.widthAnchor.constraint(equalToConstant: 32).isActive = true
            let line = UIStackView(arrangedSubviews: mine ? [gap, bubble] : [bubble, gap])
            contextList.addArrangedSubview(line)
        }
        if !details.situation.isEmpty { note("Situation · " + details.situation + "\nInterprétée uniquement par l’IA locale.") }
        row([
            details.situation.isEmpty ? pasteButton("Situation", speaker: nil, situation: true) :
                button("Retirer la note") { [weak self] in
                    self?.details.situation = ""
                    self?.updateContextLabel()
                },
            button("Effacer") { [weak self] in
                self?.clearContext()
                self?.showContext()
            }
        ])
        if details.hasPreferences {
            row([button("Mémoriser relation et intention") { [weak self] in
                guard let self else { return }
                ContextPreferences.save(self.details)
                self.updateContextLabel()
            }])
        }
        note("3 messages par personne. Touche l’auteur pour le corriger. Échange remplace les messages avec les lignes Moi: … et Autre: … valides. Pour une capture, ouvre Essai privé dans Nuance.")
        note("Clavier efface la session. Seuls les deux choix mémorisés restent sur cet appareil.")
    }

}

// Keep the visual spacing, but split the gaps between neighbouring keys.
private final class KeyGrid: UIStackView {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        guard arrangedSubviews.count == 4, !isHidden, isUserInteractionEnabled,
              alpha > 0.01, bounds.contains(point),
              hit == nil || hit === self || hit is UIStackView else { return hit }
        var closest: GlassKey?
        var distance = CGFloat.infinity
        for case let row as UIStackView in arrangedSubviews where !row.isHidden {
            let local = row.convert(point, from: self)
            for case let key as GlassKey in row.arrangedSubviews where !key.isHidden && key.isEnabled {
                let frame = key.frame
                let dx = max(0, frame.minX - local.x, local.x - frame.maxX)
                let dy = max(0, frame.minY - local.y, local.y - frame.maxY)
                let squared = dx * dx + dy * dy
                if squared < distance {
                    closest = key
                    distance = squared
                }
            }
        }
        guard let closest, closest.acceptsTypingGap else { return hit }
        return closest
    }
}

private extension ReadingCue {
    var ink: UIColor {
        switch self {
        case .neutral: return .secondaryLabel
        case .reserve: return UIColor { $0.userInterfaceStyle == .dark
            ? UIColor(red: 0.84, green: 0.73, blue: 1, alpha: 1)
            : UIColor(red: 0.36, green: 0.12, blue: 0.64, alpha: 1) }
        case .clarify: return UIColor { $0.userInterfaceStyle == .dark
            ? .systemOrange : UIColor(red: 0.68, green: 0.22, blue: 0, alpha: 1) }
        case .shorten: return UIColor { $0.userInterfaceStyle == .dark
            ? .systemYellow : UIColor(red: 0.50, green: 0.26, blue: 0, alpha: 1) }
        case .pause: return UIColor { $0.userInterfaceStyle == .dark
            ? UIColor(red: 1, green: 0.63, blue: 0.61, alpha: 1)
            : UIColor(red: 0.68, green: 0.04, blue: 0.08, alpha: 1) }
        }
    }
}

// Native paste requires a user gesture. This target never queries the general pasteboard.
private final class PasteTarget: UIView {
    var receive: ((String?) -> Void)?
    init(label: String) {
        super.init(frame: .zero)
        pasteConfiguration = UIPasteConfiguration(forAccepting: NSString.self)
        let configuration = UIPasteControl.Configuration()
        configuration.displayMode = .iconOnly
        let paste = UIPasteControl(configuration: configuration)
        paste.target = self
        paste.accessibilityLabel = "Coller · " + label
        let caption = UILabel()
        caption.text = label
        caption.font = .systemFont(ofSize: 13, weight: .medium)
        caption.adjustsFontSizeToFitWidth = true
        caption.minimumScaleFactor = 0.72
        let row = UIStackView(arrangedSubviews: [paste, caption])
        row.spacing = 3
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor), row.bottomAnchor.constraint(equalTo: bottomAnchor),
            row.leadingAnchor.constraint(equalTo: leadingAnchor), row.trailingAnchor.constraint(equalTo: trailingAnchor),
            paste.widthAnchor.constraint(equalToConstant: 38)
        ])
    }
    required init?(coder: NSCoder) { fatalError() }
    override func paste(itemProviders: [NSItemProvider]) {
        guard let provider = itemProviders.first(where: { $0.canLoadObject(ofClass: NSString.self) }) else { receive?(nil); return }
        provider.loadObject(ofClass: NSString.self) { [weak self] item, _ in
            let text = item as? String
            DispatchQueue.main.async { self?.receive?(text) }
        }
    }
}
