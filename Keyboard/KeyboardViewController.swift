import UIKit

final class KeyboardViewController: UIInputViewController {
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
    private var showingProbe = false
    private var reviewStart: TimeInterval?
    private var insertionCheck: Task<Void, Never>?
    private var shifted = false
    #if QWERTY
        private let alphabet = Typing.qwerty
    #else
        private let alphabet = Typing.azerty
    #endif
    private var numeric = false
    private var showLetterPreview = true
    private var cueCalculation: Task<Void, Never>?
    private var emojiPage: Bool { numeric && symbolPage == 2 }
    private let root = UIStackView()
    private let strip = KeyboardStrip()
    private var undoState: SelectionUndo?
    private var undoExpiry: Task<Void, Never>?
    private let keys = KeyGrid()
    private let reading = UIStackView()
    private var reviewSnapshot: DraftSnapshot?
    private var fallbackTask: Task<Void, Never>?
    private var modelDeadline: Task<Void, Never>?
    private var cueTask: Task<Void, Never>?
    private var status: UILabel { strip.status }
    private lazy var reviewPanel = ReviewPanel()
    private let surface = CAGradientLayer()
    private lazy var headerHeight = strip.heightAnchor.constraint(equalToConstant: 54)
    private weak var switchKey: GlassKey?
    private var switchWidth: NSLayoutConstraint?
    private var symbolPage = 0
    private lazy var panel = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterial))
    private var review: NuanceButton { strip.review }
    private lazy var apply = button("Copier sur cet iPhone", .primary) { [weak self] in self?.copyProposal() }

    override func viewDidLoad() {
        KeyboardStage.load.mark()
        super.viewDidLoad()
        view.backgroundColor = .clear
        surface.locations = [0, 0.2, 0.58, 1]
        surface.cornerCurve = .continuous
        surface.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        view.layer.insertSublayer(surface, at: 0)
        refreshPalette()
        NotificationCenter.default.addObserver(self, selector: #selector(refreshPalette),
                                               name: UIAccessibility.reduceTransparencyStatusDidChangeNotification, object: nil)
        registerForTraitChanges([UITraitUserInterfaceStyle.self, UITraitAccessibilityContrast.self,
                                 UITraitPreferredContentSizeCategory.self]) { (controller: KeyboardViewController, _: UITraitCollection) in
            controller.refreshPalette()
        }
        root.axis = .vertical; root.spacing = 5
        root.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(root)
        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 5),
            root.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -5),
            root.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 5),
            root.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -5)
        ])
        bindStrip()
        headerHeight.isActive = true
        root.addArrangedSubview(strip)
        // The grid always sizes the keyboard. A scroll view has no intrinsic height
        // and cannot replace the grid as the sizing view in self-sizing hosts.
        let body = UIView()
        root.addArrangedSubview(body)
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
        strip.mode(panel: false)
        buildKeys()
        KeyboardStage.grid.mark()
    }

    private var fieldInk: UIColor { UIColor.label.resolvedColor(with: traitCollection) }

    @objc private func refreshPalette() {
        let dark = traitCollection.userInterfaceStyle == .dark
        let solid = UIAccessibility.isReduceTransparencyEnabled || traitCollection.accessibilityContrast == .high
        strip.applyPalette(traitCollection)
        status.textColor = lastIndicator == .neutral ? fieldInk : lastIndicator.ink.resolvedColor(with: traitCollection)
        let values: [CGFloat] = dark ? [0.11, 0.085, 0.075, 0.065] : [0.84, 0.85, 0.865, 0.875]
        status.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
            for: .systemFont(ofSize: 13, weight: .medium), maximumPointSize: 17, compatibleWith: traitCollection)
        view.setNeedsLayout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        surface.startPoint = CGPoint(x: 0.05, y: 0)
        surface.endPoint = CGPoint(x: 0.9, y: 0.9)
        surface.colors = values.map {
            UIColor(red: $0, green: $0 + 0.035, blue: $0 + 0.088, alpha: solid ? 1 : 0.96).cgColor
        }
        if !reading.arrangedSubviews.isEmpty {
            reviewPanel.applyPalette(traitCollection)
            contextPanel?.applyPalette(traitCollection)
            let tint = dark ? UIColor(red: 0.08, green: 0.13, blue: 0.21, alpha: 0.96)
                : UIColor(red: 0.97, green: 0.98, blue: 1, alpha: 0.93)
            panel.contentView.backgroundColor = solid ? .secondarySystemBackground : tint
            panel.layer.borderColor = UIColor(white: dark ? 1 : 0, alpha: dark ? 0.23 : 0.12).cgColor
        }
        CATransaction.commit()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        let area = view.safeAreaLayoutGuide.layoutFrame
        let compact = area.height < 215
        let tight = compact || area.width < 360
        let target: CGFloat = compact ? 46 : (area.height < 250 ? 52 : 56)
        if headerHeight.constant != target { headerHeight.constant = target }
        let gap: CGFloat = compact ? 3 : 8
        if root.spacing != gap { root.spacing = gap }
        let keyGap: CGFloat = compact ? 3 : 7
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
        if !numeric, keys.arrangedSubviews.count == 4,
           let third = keys.arrangedSubviews[2] as? UIStackView, third.arrangedSubviews.count >= 3 {
            let gap = rowGap * (10 - CGFloat(alphabet[2].count)) / 2 + (alphabet[2].count == 7 ? 8 : 10)
            for key in [third.arrangedSubviews[0], third.arrangedSubviews[third.arrangedSubviews.count - 2]]
                where third.customSpacing(after: key) != gap {
                third.setCustomSpacing(gap, after: key)
            }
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
    // Supply the complete grid during the host's first sizing pass on re-entry.
    // Defer all proxy reads until the extension is attached.
    override func viewWillAppear(_ animated: Bool) {
        KeyboardStage.presenting.mark()
        super.viewWillAppear(animated)
        if keys.arrangedSubviews.isEmpty { buildKeys() }
    }

    override func viewDidAppear(_ animated: Bool) {
        KeyboardStage.appear.mark()
        super.viewDidAppear(animated)
        showLetterPreview = !UserDefaults.standard.bool(forKey: "hideLetters")
        attached = true
        view.setNeedsLayout()
        if keys.arrangedSubviews.isEmpty { buildKeys() }
        checkDocument()
        KeyboardStage.document.mark()
        automaticShift()
        refreshCue()
        KeyboardStage.active.mark()
    }
    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        fieldChanged()
    }
    override func selectionDidChange(_ textInput: UITextInput?) {
        super.selectionDidChange(textInput)
        fieldChanged()
    }
    private func handlesHostNotification() -> Bool {
        checkDocument()
        // The synthetic probe has no draft. Only a change of document
        // invalidates it here. Closing it explicitly always cancels the work.
        if showingProbe { return true }
        if let undoState, undoState.mayKeep(snapshot, now: ProcessInfo.processInfo.systemUptime) { return true }
        // Keep the pending verification alive for echoes of our own insertion.
        return insertionCheck != nil && reading.isHidden
    }
    private func fieldChanged(ownEdit: Bool = false) {
        guard attached, isViewLoaded, checkLifetime() else { return }
        if editingContext { cancelPrivateEdit(); return }
        if inserting { return }
        if !ownEdit && handlesHostNotification() { return }
        if !reading.isHidden, let original = reviewSnapshot {
            let current = snapshot
            if original == current {
                if !original.hasSelection && showingResult && !rewrite.isEmpty { status.text = "Sélectionne le passage" }
                return
            }
            if showingResult, original.acceptsSelection(current, replacement: rewrite) {
                selectedSnapshot = current
                reviewSnapshot = current
                enableProposal()
                status.text = "Sélection prête"
                return
            }
            if showingResult, !rewrite.isEmpty, original.sameVisibleDraft(as: current) {
                status.text = "Sélectionne tout le passage"
                return
            }
        }
        if staged && !ownEdit {
            let current = snapshot
            if matchesContext(current) { sessionDraft = current }
            else { clearContext() }
        }
        if importing, panelDraft == snapshot { return }
        if importing { clearContext() }
        if !reading.isHidden { showKeys() }
        else {
            invalidate()
            let token = generation
            cueTask = Task { [weak self] in
                do {
                    try await Task.sleep(for: .milliseconds(Typing.localPause))
                    try Task.checkCancellation()
                    self?.refreshCue()
                    try await Task.sleep(for: .milliseconds(Typing.modelPause - Typing.localPause))
                    try Task.checkCancellation()
                } catch { return }
                guard let original = self?.automaticSnapshot(token),
                      await SemanticCue.consultAfterPause(original.draft), !Task.isCancelled else { return }
                // A late classification must neither interrupt typing nor supersede a manual review.
                let start = ContinuousClock.now
                let deadline = Task { [weak self] in
                    do { try await Task.sleep(for: .milliseconds(Typing.automaticBudget)) } catch { return }
                    guard self?.generation == token else { return }
                    self?.cueTask?.cancel()
                }
                self?.modelDeadline = deadline
                defer { deadline.cancel() }
                guard let cue = await NuanceEngine.semanticCue(original.draft), cue != .quiet,
                      start.duration(to: .now) < .milliseconds(Typing.automaticBudget),
                      !Task.isCancelled, let self, self.automaticSnapshot(token) == original else { return }
                self.displayCue(cue.question, indicator: cue.indicator, source: "IA Apple", sample: original.draft)
            }
        }
    }
    override func viewWillDisappear(_ animated: Bool) {
        KeyboardStage.leaving.mark()
        attached = false
        let discardGrid = numeric || editingContext || pendingKey != nil || activeHold != nil || repeatTask?.isCancelled == false
        stopTypingEffects()
        numeric = false
        symbolPage = 0
        resetGesture()
        if discardGrid { keys.arrangedSubviews.forEach { $0.removeFromSuperview() } }
        super.viewWillDisappear(animated)
        invalidate(); clearContext(); documentID = nil
        importing = false
        if isViewLoaded {
            reading.isHidden = true
            strip.mode(panel: false)
            if !reading.arrangedSubviews.isEmpty { apply.isHidden = true; detail.text = nil }
            keys.isHidden = false
            review.markForReview(.neutral)
            review.setTitle(nil, for: .normal)
            status.text = nil
        }
        KeyboardStage.closed.mark()
    }
    private func checkDocument() {
        let current = textDocumentProxy.documentIdentifier
        if documentID != current {
            stopTypingEffects()
            resetGesture()
            clearContext(); invalidate(); documentID = current
            if isViewLoaded && !reading.arrangedSubviews.isEmpty { detail.text = "Nouveau champ : contexte effacé." }
        }
    }
    private func invalidate() {
        // Every edit invalidates work immediately, but a hidden clean card
        // needs no further UIKit writes while both thumbs are typing.
        let resetCard = isViewLoaded && (!reading.isHidden || showingResult || !rewrite.isEmpty)
        discardUndo()
        insertionCheck?.cancel()
        insertionCheck = nil
        reviewStart = nil
        showingProbe = false
        if resetCard || lastIndicator != .neutral {
            review.markForReview(.neutral)
            review.setTitle(nil, for: .normal)
            review.accessibilityLabel = "Nuance"
            review.accessibilityHint = "Relire le passage sélectionné ou le texte visible"
            review.accessibilityValue = nil
            lastIndicator = .neutral
        }
        if resetCard {
            status.accessibilityValue = nil
            status.accessibilityIdentifier = "NuanceStatus"
        }
        if status.text != nil { status.text = nil }
        showingResult = false
        reviewSnapshot = nil
        fallbackTask?.cancel()
        fallbackTask = nil
        hideWords()
        cueCalculation?.cancel()
        cueCalculation = nil
        modelDeadline?.cancel()
        modelDeadline = nil
        cueTask?.cancel()
        cueTask = nil
        generation += 1; analysisTask?.cancel(); analysisTask = nil; selectedSnapshot = nil; rewrite = ""
        if resetCard {
            apply.isEnabled = false
            reviewPanel.clear()
        }
    }
    private func automaticSnapshot(_ token: Int) -> DraftSnapshot? {
        guard attached, viewIfLoaded?.window != nil, generation == token,
              reading.isHidden, !importing, !staged, details.isEmpty else { return nil }
        let current = snapshot
        guard current.document == documentID, !current.hasSelection else { return nil }
        return current
    }
    private func refreshCue() {
        guard attached, reading.isHidden, !editingContext else { return }
        wordTask?.cancel()
        let current = snapshot
        let sample = current.draft
        cueCalculation?.cancel()
        let revision = generation
        cueCalculation = Task { [weak self] in
            let result = await ReadingCue.compute(sample)
            guard !Task.isCancelled, let self, self.attached, self.generation == revision,
                  self.reading.isHidden, !self.editingContext, self.snapshot == current else { return }
            self.showCue(result, current: current)
        }
    }
    private func showCue(_ result: (ReadingCue, String?), current: DraftSnapshot) {
        let sample = current.draft
        guard undoState == nil, insertionCheck == nil, checkLifetime() else { return }
        let (indicator, hint) = result
        displayCue(hint, indicator: indicator, source: "Règles locales", sample: sample)
        if staged && hint == nil && sample.count <= 2000 {
            status.text = details.label.isEmpty ? "Contexte actif" : details.label
            status.textColor = GlassKey.accentText.resolvedColor(with: traitCollection)
        }
        if !sample.isEmpty && sample.count <= 2000 {
            let choice = languageChoice
            let token = generation
            wordTask = Task { [weak self] in
                do { try await Task.sleep(for: .milliseconds(185)) } catch { return }
                let language = await Typing.detectLanguage(sample, preference: choice)
                guard !Task.isCancelled, let self, self.generation == token, self.attached,
                      self.reading.isHidden, !self.editingContext, self.snapshot == current else { return }
                self.language = language
                self.showWords(current)
            }
        }
    }
    func displayCue(_ hint: String?, indicator: ReadingCue, source: String, sample: String) {
        guard undoState == nil, insertionCheck == nil else { return }
        if sample.count > 2000 { hideWords() }
        let now = ProcessInfo.processInfo.systemUptime
        if vibrations && indicator == .pause && lastIndicator != .pause && now - lastImpact >= 8 && view.window != nil {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.45)
            lastImpact = now
        }
        lastIndicator = indicator
        review.markForReview(indicator)
        review.accessibilityLabel = "Nuance"
        review.accessibilityValue = hint.map { indicator.bannerTitle + ". " + $0 + " " + source }
        status.textColor = indicator.ink.resolvedColor(with: traitCollection)
        if let hint {
            status.text = hint
        } else if sample.count > 2000 {
            status.text = "Sélectionne un extrait plus court"
        } else {
            status.text = nil
        }
    }
    private func button(_ title: String, _ style: GlassKey.Style = .pill, symbol: String? = nil,
                        action: @escaping () -> Void) -> GlassKey {
        let key = GlassKey(title, style: style, symbol: symbol)
        key.addAction(UIAction { [weak self] _ in self?.finishPending(); action() }, for: .touchUpInside)
        return key
    }

    private var wordTask: Task<Void, Never>?
    private lazy var checker = UITextChecker()
    private var lastImpact: TimeInterval = -10
    private var lastIndicator = ReadingCue.neutral

    private func hideWords() {
        wordTask?.cancel()
        wordTask = nil
        strip.clearWords()
    }

    func displaySuggestions(_ controls: [UIButton]) {
        guard reading.isHidden, !editingContext, undoState == nil else { return }
        strip.showWords(controls)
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
            control.titleLabel?.lineBreakMode = .byTruncatingTail
            control.tintColor = GlassKey.accentText
            control.addAction(UIAction { [weak self] _ in
                guard let self, self.attached, self.reading.isHidden, !self.editingContext,
                      original.canReplace(self.snapshot, with: corrected) else { return }
                self.edit(corrected)
            }, for: .touchUpInside)
            displaySuggestions([control])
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
            guard let prefix = Typing.wordPrefix(before) else { return }
            word = prefix
        }
        guard (2 ... 32).contains(word.count), word.allSatisfy({ $0.isLetter }) else { return }
        let range = NSRange(location: 0, length: word.utf16.count)
        var choices = [String]()
        if original.hasSelection,
           checker.rangeOfMisspelledWord(in: word, range: range, startingAt: 0, wrap: false, language: language) == range {
            choices = checker.guesses(forWordRange: range, in: word, language: language) ?? []
        }
        if !original.hasSelection {
            choices += checker.completions(forPartialWordRange: range, in: word, language: language) ?? []
        }
        var seen = Set<String>()
        var controls = [UIButton]()
        for candidate in choices where candidate != word && candidate.count <= 30 {
            guard seen.insert(candidate).inserted, candidate.allSatisfy({ $0.isLetter }) else { continue }
            let suffix = Typing.completionSuffix(for: word, candidate: candidate)
            guard original.hasSelection ? original.canReplace(original, with: candidate) : suffix != nil else { continue }
            let control = UIButton(type: .system)
            control.setTitle(candidate, for: .normal)
            control.titleLabel?.adjustsFontSizeToFitWidth = true
            control.titleLabel?.font = UIFontMetrics(forTextStyle: .body).scaledFont(
                for: .systemFont(ofSize: 15, weight: .medium), maximumPointSize: 18, compatibleWith: traitCollection)
            control.titleLabel?.minimumScaleFactor = 0.80
            control.tintColor = .label
            control.accessibilityHint = original.hasSelection ? "Corriger la sélection" : "Compléter"
            control.addAction(UIAction { [weak self] _ in
                guard let self, self.attached, self.reading.isHidden, self.snapshot == original else { return }
                self.hideWords()
                if original.canReplace(self.snapshot, with: candidate) { self.edit(candidate) }
                else if !original.hasSelection, let suffix { self.edit(suffix) }
            }, for: .touchUpInside)
            controls.append(control)
            if controls.count == 3 { break }
        }
        displaySuggestions(controls)
    }
    private weak var activeHold: GlassKey?
    private weak var pendingKey: GlassKey?
    private var pendingTap: (() -> Void)?
    private var cursorX: CGFloat?
    private var accentChoices: [String] = []
    private let accents = UIStackView()
    private var accentIndex = 0
    private static let variants = ["a": "àâäáãåæ", "e": "éèêë", "i": "îïíì", "o": "ôöœóòõ",
                                   "u": "ùûüú", "c": "ç", "y": "ÿý", "n": "ñ", "s": "ß"]
    private func finishPending() {
        repeatTask?.cancel()
        repeatTask = nil
        if activeHold != nil { finishHold() }
        let tap = pendingTap
        pendingTap = nil
        pendingKey = nil
        tap?()
    }
    private func finishHold() {
        let value = accentChoices.indices.contains(accentIndex) ? accentChoices[accentIndex] : nil
        resetGesture()
        if let value {
            edit(value)
            if shifted && !caps { updateShift(false) }
        }
    }
    private func resetGesture() {
        activeHold = nil
        pendingTap = nil
        pendingKey = nil
        cursorX = nil
        accents.removeFromSuperview()
        accentChoices = []
        keys.alpha = 1
    }
    func typingKey(_ title: String, hold: Bool, action: @escaping () -> Void) -> GlassKey {
        let key = GlassKey(title, style: .letter)
        key.typingActivation = { [weak self] in
            self?.finishPending()
            action()
        }
        key.addAction(UIAction { [weak self, weak key] _ in
            guard let self, let key, key.isDescendant(of: self.keys) else { return }
            let wasNumeric = self.numeric
            self.finishPending()
            // Releasing a pending numeric space restores the alphabet. Honour
            // the printable key that was actually touched before that rebuild.
            if !key.isDescendant(of: self.keys) {
                if wasNumeric && !self.numeric && !hold { action() }
                return
            }
            self.showPreview(key)
            if !hold { action(); return }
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
            press.delaysTouchesBegan = false
            press.delaysTouchesEnded = false
            key.addGestureRecognizer(press)
            key.accessibilityHint = title == "espace" ? "Maintenir et glisser pour déplacer le curseur" : "Maintenir pour les accents"
        }
        return key
    }
    @objc private func held(_ gesture: UILongPressGestureRecognizer) {
        guard attached, reading.isHidden, let key = gesture.view as? GlassKey,
              key.isDescendant(of: keys) else { return }
        // A failed or late recognizer from a different finger must not consume
        // the current accent, cursor drag or pending letter.
        guard gesture.state == .began || activeHold === key else { return }
        let point = gesture.location(in: view)
        switch gesture.state {
        case .began:
            guard pendingKey === key else { return }
            resetGesture()
            if key.accessibilityLabel == "espace" {
                guard !editingContext else { edit(" "); return }
                activeHold = key
                cursorX = point.x
                keys.alpha = 0.55
                return
            }
            guard let title = key.title(for: .normal), let variants = Self.variants[title.lowercased()] else { return }
            activeHold = key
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
            finishHold()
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
    private let preview: UILabel = {
        let label = UILabel()
        label.textAlignment = .center
        label.font = .systemFont(ofSize: 30, weight: .medium)
        label.backgroundColor = .secondarySystemBackground
        label.layer.cornerRadius = 10
        label.clipsToBounds = true
        label.isUserInteractionEnabled = false
        return label
    }()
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
    func stopTypingEffects() {
        clearSpace()
        repeatTask?.cancel()
        repeatTask = nil
        previewTask?.cancel()
        preview.removeFromSuperview()
        preview.text = nil
        shiftTime = -10
        let resetCase = shifted || caps
        caps = false
        if resetCase && !numeric { updateShift(false) }
        else { shifted = false }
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
        guard !editingContext, showLetterPreview, !UIAccessibility.isVoiceOverRunning, !numeric, let value = key.title(for: .normal),
              value.count == 1, value.first?.isLetter == true else { return }
        previewTask?.cancel()
        preview.text = value
        if preview.superview == nil { view.addSubview(preview) }
        preview.isHidden = false
        let rect = key.convert(key.bounds, to: view)
        preview.frame = CGRect(x: max(3, min(view.bounds.width - 49, rect.midX - 23)), y: max(0, rect.minY - 44), width: 46, height: 44)
        previewTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(110)) } catch { return }
            self?.preview.isHidden = true
            self?.preview.text = nil
        }
    }
    private func backspaceKey() -> GlassKey {
        let key = GlassKey("Effacer", style: .utility, symbol: "delete.left")
        key.typingActivation = { [weak self] in
            self?.finishPending()
            self?.edit(nil)
        }
        key.addAction(UIAction { [weak self] _ in
            guard let self, self.attached else { return }
            self.finishPending()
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
        if editingContext { editPrivateNote(value); return }
        guard attached, reading.isHidden, !importing else { return }
        // An expired context cancels its analysis, never an ordinary keystroke.
        _ = checkLifetime(interaction: true)
        if documentID != textDocumentProxy.documentIdentifier {
            checkDocument()
            guard value != nil else { return }
        }
        let now = ProcessInfo.processInfo.systemUptime
        let previous = previousSpace
        clearSpace()
        if staged && !matchesContext(snapshot) { clearContext() }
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
                    key.setSymbol(icon)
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
        #if QWERTY
            let currency = "-/:;()$&@\""
            let special = "_\\|~<>€£¥•"
        #else
            let currency = "-/:;()€&@\""
            let special = "_\\|~<>$£¥•"
        #endif
        let pages = [
            ["1234567890", currency, ".,?!’"],
            ["[]{}#%^*+=", special, ".,?!’"],
            ["😀😂🥹😊😍🥰😘😉😅😇", "🙂🙃🤔😌😔😭😳😬😤😴", "❤️🫶👍🙏🔥✨🎉"]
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
                row.addArrangedSubview(button(symbolPage == 0 ? "#+=" : "123", .utility) { [weak self] in
                    guard let self else { return }
                    self.symbolPage = self.symbolPage == 0 ? 1 : 0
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
                    if self.numeric && char == "’" { self.returnToLetters() }
                })
            }
            if controls {
                row.addArrangedSubview(backspaceKey())
            }
            if controls && !numeric {
                let buttons = row.arrangedSubviews
                let width = buttons[1].widthAnchor
                // System shift and delete have a small gutter on either side of the letters.
                let sideGutter: CGFloat = letters.count == 7 ? 8 : 10
                row.setCustomSpacing(row.spacing + sideGutter, after: buttons[0])
                row.setCustomSpacing(row.spacing + sideGutter, after: buttons[buttons.count - 2])
                let ratio = (10 - CGFloat(letters.count)) / 2
                for (i, key) in buttons.enumerated() where i != 1 {
                    let multiplier: CGFloat = (i == 0 || i == buttons.count - 1) ? ratio : 1
                    let offset = (i == 0 || i == buttons.count - 1) ? -sideGutter : 0
                    key.widthAnchor.constraint(equalTo: width, multiplier: multiplier, constant: offset).isActive = true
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
        let emoji = button("Émojis", .utility, symbol: "face.smiling") { [weak self] in
            guard let self else { return }
            self.caps = false
            self.shifted = false
            self.numeric = true
            self.symbolPage = 2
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
        for key in [mode, globe, emoji, space, enter] { bottom.addArrangedSubview(key) }
        emoji.isHidden = emojiPage
        if !emojiPage {
            emoji.widthAnchor.constraint(equalTo: bottom.widthAnchor, multiplier: 0.113).isActive = true
        }
        switchWidth = globe.widthAnchor.constraint(equalTo: bottom.widthAnchor, multiplier: 0.113)
        switchWidth?.isActive = true
        NSLayoutConstraint.activate([
            mode.widthAnchor.constraint(equalTo: bottom.widthAnchor, multiplier: 0.113),

            enter.widthAnchor.constraint(equalTo: bottom.widthAnchor, multiplier: 0.24)
        ])
        keys.addArrangedSubview(bottom)
        view.setNeedsLayout()
    }
    private func showKeys() {
        invalidate()
        importing = false; clearContext()
        reading.isHidden = true
        strip.mode(panel: false)
        if !reading.arrangedSubviews.isEmpty { apply.isHidden = true; detail.text = nil }
        keys.isHidden = false
        if keys.arrangedSubviews.isEmpty { buildKeys() }
        if attached { automaticShift() }
        refreshCue()
    }
    private func showCard(_ message: String) {
        mountCardIfNeeded()
        clearSpace()
        repeatTask?.cancel()
        resetGesture()
        keys.isHidden = true
        reading.isHidden = false
        strip.mode(panel: true)
        apply.isHidden = true
        view.setNeedsLayout()
        review.markForReview(.neutral)
        review.accessibilityLabel = "Nuance"
        review.accessibilityValue = nil
        review.setTitle(nil, for: .normal)
        if !UIAccessibility.isReduceMotionEnabled {
            let reveal = CABasicAnimation(keyPath: "transform.translation.y")
            reveal.fromValue = 16
            reveal.toValue = 0
            reveal.duration = 0.22
            reveal.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.layer.add(reveal, forKey: "reveal")
        }
        status.backgroundColor = .clear
        status.textColor = fieldInk
        scroll.contentOffset = .zero
        detail.attributedText = nil
        detail.textColor = fieldInk
        detail.font = .preferredFont(forTextStyle: .footnote)
        detail.text = message
    }
    private func analyze() {
        guard checkLifetime(interaction: true) else { return }
        if editingContext { finishContextEdit(save: true); return }
        if importing, panelDraft != snapshot { showKeys(); return }
        if !reading.isHidden && !importing { returnToTyping(); return }
        guard canConfirmContext, !importing || confirmPrivateBounds() else { return }
        checkDocument(); invalidate()
        if staged && !matchesContext(snapshot) { showKeys(); return }
        let original = snapshot
        let draft = original.draft
        let (options, turns) = ContextExchange.reviewInput(details)
        guard !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            if importing && hasContext { armSession() }
            else if staged { status.text = "Contexte actif · écris ton message" }
            else if importing { status.text = "Écris d’abord ton message" }
            else { status.text = "Texte indisponible"; showCard("Sélectionne le passage dans la zone de saisie, puis touche Nuance.") }
            return
        }

        let token = generation

        reviewStart = ProcessInfo.processInfo.systemUptime
        clearContext(keepingDeadline: true)
        // Carry only the two choices back to the same, unchanged draft.
        details = ReviewContext(relationship: options.relationship, intention: options.intention)
        reviewSnapshot = original
        showCard("Analyse en cours…")
        review.setTitle("Retour au clavier", for: .normal)
        review.accessibilityLabel = "Retour au clavier"
        status.text = "Relecture sur cet iPhone…"
        analysisTask = Task { [weak self] in
            let local = await NuanceEngine.initialReview(draft, details: options, context: turns)
            guard !Task.isCancelled, let self, self.generation == token, self.attached else { return }
            self.continueReview(local, original: original, options: options, turns: turns, token: token)
        }
    }
    private func continueReview(_ local: Advice, original: DraftSnapshot, options: ReviewContext,
                                turns: [Turn], token: Int) {
        guard checkLifetime() else { return }
        guard snapshot == original else { showKeys(); return }
        let draft = original.draft
        detail.text = local.rewrite.isEmpty ? local.counsel : local.rewrite
        status.text = "Règles locales · vérification en cours…"
        if draft.trimmingCharacters(in: .whitespacesAndNewlines).count == 1 {
            present(local.withReason("Texte trop court pour l’IA"), original: original, options: options, turns: turns)
            return
        }
        if turns.isEmpty && NuanceEngine.readyLocally(local, details: options) {
            present(local, original: original, options: options, turns: turns)
            return
        }
        let availability = NuanceEngine.availability
        if availability != "Disponible" {
            present(local.withReason(availability), original: original, options: options, turns: turns)
            return
        }
        fallbackTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(Typing.reviewBudget)) } catch { return }
            guard let self, !Task.isCancelled, self.generation == token, !self.showingResult else { return }
            self.analysisTask?.cancel()
            self.present(local.withReason("Délai IA dépassé"), original: original, options: options, turns: turns)
        }
        analysisTask = Task { [weak self] in
            let advice = await NuanceEngine.analyze(draft, context: turns, details: options)
            guard let self, !Task.isCancelled, self.generation == token, self.viewIfLoaded?.window != nil else { return }
            self.fallbackTask?.cancel()
            self.present(advice, original: original, options: options, turns: turns, alternative: local)
        }
    }
    // An explanation label is not a quotation. Show only a span the host supplied.
    static func passage(_ signal: String, in draft: String) -> String? {
        let candidate: String
        if let start = signal.firstIndex(of: "«"), let end = signal.lastIndex(of: "»"), start < end {
            candidate = String(signal[signal.index(after: start) ..< end]).trimmingCharacters(in: .whitespacesAndNewlines)
        } else { candidate = signal }
        guard (2 ... 100).contains(candidate.count),
              let span = draft.range(of: candidate, options: [.caseInsensitive]),
              draft[span].count < draft.count else { return nil }
        return String(draft[span])
    }

    private func present(_ advice: Advice, original: DraftSnapshot, options: ReviewContext,
                         turns: [Turn], alternative: Advice? = nil) {
        guard checkLifetime() else { return }
        guard attached, viewIfLoaded?.window != nil, !reading.isHidden, !showingResult else { return }
        guard snapshot == original else {
            showKeys()
            status.text = "Le texte a changé · relance Nuance"
            return
        }
        renderReview(advice, original: original, options: options,
                     alternative: turns.isEmpty ? alternative : nil)
        if !rewrite.isEmpty && !proposal.isEnabled && hasFullAccess { showCopyButton() }
        if UIAccessibility.isVoiceOverRunning {
            let target: UIView = proposal.isHidden ? detail : proposal
            UIAccessibility.post(notification: .layoutChanged, argument: target)
        }
    }

    // Rendering alone never queries the host or applies a suggestion.
    private func renderReview(_ advice: Advice, original: DraftSnapshot, options: ReviewContext,
                              alternative: Advice? = nil) {
        status.text = nil
        if let start = reviewStart {
            let duration = ProcessInfo.processInfo.systemUptime - start
            review.accessibilityValue = duration < 1 ? "\(Int(duration * 1000)) ms" : String(format: "%.1f s", duration)
        }
        showingResult = true
        review.setTitle("Garder mes mots", for: .normal)
        review.accessibilityLabel = "Garder mes mots"
        review.accessibilityHint = "Revenir au clavier sans modifier le message"
        let passage = Self.passage(advice.signal, in: original.draft)
        rewrite = reviewPanel.display(advice, alternative: alternative, draft: original.draft,
                                      options: options, passage: passage)
        selectedSnapshot = nil
        guard !rewrite.isEmpty else { return }
        if original.canReplace(original, with: rewrite) {
            selectedSnapshot = original
            enableProposal()
        } else {
            reviewPanel.requireSelection(ambiguous: original.hasSelection)
        }
    }

    private func previewVariant(_ value: String) -> Bool {
        guard checkLifetime(interaction: true) else { return false }
        guard attached, showingResult, !reading.isHidden, !proposal.isHidden,
              let original = reviewSnapshot, original == snapshot else { return false }
        if proposal.isEnabled {
            guard selectedSnapshot == original, original.canReplace(snapshot, with: value) else { return false }
        }
        rewrite = value
        return true
    }

    private func enableProposal() {
        apply.isHidden = true
        reviewPanel.enableReplacement()
    }

    private func showCopyButton() {
        apply.isHidden = false
        apply.isEnabled = true
    }

    private func copyProposal() {
        guard checkLifetime(interaction: true) else { return }
        checkDocument()
        guard attached, showingResult, hasFullAccess, !rewrite.isEmpty, !apply.isHidden,
              let original = reviewSnapshot, original == snapshot else { return }
        UIPasteboard.general.setItems([["public.utf8-plain-text": rewrite]],
                                      options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(60)])
        status.text = "Copie locale · colle dans la sélection"
    }
    private func applyRewrite() {
        guard checkLifetime(interaction: true) else { return }
        checkDocument()
        guard attached, showingResult, proposal.isEnabled, !proposal.isHidden,
              !rewrite.isEmpty, let original = reviewSnapshot else { return }
        let current = snapshot
        let value = rewrite
        guard original == selectedSnapshot, original.canReplace(current, with: value),
              original.canReplace(snapshot, with: value) else {
            showKeys(); status.text = "Sélection modifiée · relance Nuance"; return
        }
        commitSelection(original, value, restoring: false)
    }

    private func commitSelection(_ original: DraftSnapshot, _ value: String, restoring: Bool) {
        invalidate()
        inserting = true
        textDocumentProxy.insertText(value)
        inserting = false
        showKeys()
        // Acknowledge only what the host actually returned. Never retry.
        let token = generation
        insertionCheck = Task { [weak self] in
            // Some hosts first report the old selection, then move the caret.
            // Observe updates briefly, without issuing a second write.
            for delay in [60, 120, 220, 350] {
                do { try await Task.sleep(for: .milliseconds(delay)) } catch { return }
                guard let self, self.attached, self.generation == token, self.reading.isHidden else { return }
                if original.confirmsInsertion(self.snapshot, of: value) { break }
            }
            guard let self, self.attached, self.generation == token else { return }
            self.cueCalculation?.cancel()
            self.insertionCheck = nil
            let now = self.snapshot
            if original.confirmsInsertion(now, of: value) {
                self.hideWords()
                if restoring { self.status.text = "✓ Texte restauré" }
                else { self.showUndo(original, value, now) }
                UIAccessibility.post(notification: .announcement, argument: restoring ? "Texte restauré" : "Texte remplacé")
            } else if !restoring && now == original {
                self.showCard(value + "\n\nLa sélection est restée inchangée. Relance Nuance pour réessayer.")
                self.status.text = "Remplacement non confirmé"
                self.review.setTitle("Retour au clavier", for: .normal)
                self.review.accessibilityLabel = "Retour au clavier"
                if self.hasFullAccess {
                    self.reviewSnapshot = now
                    self.showingResult = true
                    self.rewrite = value
                    self.showCopyButton()
                }
            } else {
                self.hideWords()
                self.status.text = "Vérifie le texte dans la messagerie"
            }
        }
    }
    private var editingContext = false
    private var editBuffer = ""
    private let editLimit = ReviewContext.limit
    private var showingResult = false
    private var staged = false
    private var panelDraft: DraftSnapshot?
    private var previousChoices: ReviewContext?
    private var sessionDraft: DraftSnapshot?
    private var lifetime: ContextLifetime?
    private var sessionExpiry: Task<Void, Never>?
    private var inserting = false
    private var typingButton: UIButton? { strip.keyboard }
    private var contextButton: UIButton? { strip.history }
    private var settingsButton: UIButton? { strip.settings }
    private var hasContext: Bool { !details.isEmpty }
    private func returnToTyping() {
        guard checkLifetime() else { return }
        if attached, hasContext,
           importing || (staged && matchesContext(snapshot))
           || (reviewSnapshot == snapshot && details.hasPreferences) {
            armSession()
        } else { showKeys() }
    }
    private func armSession(restartTimer: Bool = true) {
        guard checkLifetime() else { return }
        guard !restartTimer || canConfirmContext else { return }
        guard hasContext, attached, documentID == textDocumentProxy.documentIdentifier,
              !importing || (panelDraft == snapshot && confirmPrivateBounds()) else {
            showKeys()
            return
        }
        invalidate()
        previousChoices = nil
        staged = true
        sessionDraft = snapshot
        panelDraft = nil
        importing = false
        contextPanel?.removeFromSuperview()
        contextPanel = nil
        scroll.isHidden = false
        reading.isHidden = true
        strip.mode(panel: false)
        keys.isHidden = false
        if keys.arrangedSubviews.isEmpty { buildKeys() }
        automaticShift()
        review.setTitle(nil, for: .normal)
        review.accessibilityLabel = "Nuance"
        detail.text = nil
        apply.isHidden = true
        strip.showContextState(details.label.isEmpty ? "Contexte actif" : details.label)
        status.text = details.label.isEmpty ? "Contexte actif" : details.label
        status.textColor = GlassKey.accentText.resolvedColor(with: traitCollection)
        if restartTimer { startContextTimer() }
    }
    private func editPrivateNote(_ value: String?) {
        guard checkLifetime(interaction: true) else { return }
        guard attached, documentID == textDocumentProxy.documentIdentifier else { cancelPrivateEdit(); return }
        if let value {
            if value == "\n" { finishContextEdit(save: true); return }
            if editBuffer.count + value.count <= editLimit { editBuffer += value }
        } else if !editBuffer.isEmpty { editBuffer.removeLast() }
        status.text = editBuffer.isEmpty ? "Écris ici puis touche Valider" : String(editBuffer.suffix(46))
    }

    private func beginContextEdit(text: String) {
        guard importing else { return }
        invalidate()
        clearSpace()
        editingContext = true
        editBuffer = text
        reading.isHidden = true
        keys.isHidden = false
        numeric = false
        shifted = false
        caps = false
        buildKeys()
        strip.mode(panel: false, editing: true)
        review.setTitle("Valider", for: .normal)
        review.accessibilityLabel = "Valider"
        typingButton?.setImage(UIImage(systemName: "xmark"), for: .normal)
        typingButton?.accessibilityLabel = "Annuler"
        contextButton?.isEnabled = false
        settingsButton?.isEnabled = false
        status.text = text.isEmpty ? "Note privée · valide avec ↵" : String(text.suffix(46))
        status.textColor = fieldInk
    }
    private func finishContextEdit(save: Bool) {
        guard checkLifetime(interaction: true) else { return }
        guard editingContext else { return }
        guard attached, panelDraft == snapshot, let content = contextPanel else { cancelPrivateEdit(); return }
        if save {
            guard let edited = ContextExchange(details.situation).editing(content.editingIndex, text: editBuffer) else {
                status.text = "Vérifie la note · 1 à 2 000 caractères"
                return
            }
            details.situation = edited
            content.resetConfirmation()
        }
        content.editingIndex = nil
        resetContextEditor()
        showContext()
    }

    private func cancelPrivateEdit(reason: String = "Le champ a changé. La note privée a été effacée. Touche le clavier pour reprendre.") {
        repeatTask?.cancel()
        resetGesture()
        clearContext()
        invalidate()
        showCard(reason)
        status.text = "Saisie suspendue"
    }
    private func resetContextEditor() {
        if editingContext {
            typingButton?.setImage(UIImage(systemName: "keyboard"), for: .normal)
            typingButton?.accessibilityLabel = "Clavier"
        }
        editingContext = false
        editBuffer = ""
        contextButton?.isEnabled = true
        settingsButton?.isEnabled = true
        if isViewLoaded { review.accessibilityLabel = "Nuance"; review.setTitle(nil, for: .normal) }
    }
    private func testModel() {
        guard attached, !editingContext else { return }
        invalidate()
        clearContext()
        showingProbe = true
        showCard("Test en cours avec une question fictive en français. Ton texte reste intact.")
        review.setTitle("Retour au clavier", for: .normal)
        review.accessibilityLabel = "Retour au clavier"
        status.text = "IA Apple · Test dans le clavier"
        status.accessibilityIdentifier = "NuanceModelStatus"
        let token = generation
        fallbackTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(25)) } catch { return }
            guard !Task.isCancelled, let self, self.generation == token, self.showingProbe, self.attached else { return }
            self.analysisTask?.cancel()
            self.detail.text = "Aucune réponse en 25 secondes. Les règles locales restent disponibles."
            self.status.text = "IA Apple · Délai dépassé"
        }
        analysisTask = Task { [weak self] in
            let result = await NuanceEngine.probe()
            guard let self, self.generation == token, self.showingProbe, self.attached, !Task.isCancelled else { return }
            self.fallbackTask?.cancel()
            self.status.text = "IA Apple · " + result
            self.detail.text = result.hasSuffix(" ms")
                ? "Test fictif de réassurance. Temps du modèle Apple, hors pause de frappe. Le premier appel peut être plus lent."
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
            UIAction(title: "Aperçu des lettres", state: UserDefaults.standard.bool(forKey: "hideLetters") ? .off : .on) { [weak self] _ in
                let defaults = UserDefaults.standard
                defaults.set(!defaults.bool(forKey: "hideLetters"), forKey: "hideLetters")
                self?.showLetterPreview = !defaults.bool(forKey: "hideLetters")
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
    private weak var contextPanel: ContextPanel?
    private func clearContext(keepingDeadline: Bool = false) {
        if editingContext { repeatTask?.cancel(); resetGesture(); status.text = nil }
        resetContextEditor()
        panelDraft = nil
        previousChoices = nil
        staged = false
        sessionDraft = nil
        if !keepingDeadline {
            sessionExpiry?.cancel()
            sessionExpiry = nil
            lifetime = nil
        }
        strip.showContextState(nil)
        details = ReviewContext()
        importing = false
        guard !reading.arrangedSubviews.isEmpty else { return }
        contextPanel?.removeFromSuperview()
        contextPanel = nil
        scroll.isHidden = false
    }
    private func cancelContextChanges() {
        guard attached, importing, let previousChoices, panelDraft == snapshot else {
            showKeys()
            return
        }
        details = previousChoices
        armSession(restartTimer: false)
    }

    private func showContext() {
        guard checkLifetime(interaction: true) else { return }
        if attached { checkDocument() }
        if importing && attached && panelDraft != snapshot { showKeys(); return }
        if staged && !matchesContext(snapshot) { clearContext() }
        if !importing {
            previousChoices = staged || (attached && reviewSnapshot == snapshot && details.hasPreferences) ? details : nil
        }
        invalidate()
        staged = false
        sessionDraft = nil
        panelDraft = attached ? snapshot : nil
        if sessionExpiry == nil { startContextTimer() }
        importing = true
        showCard("")
        scroll.isHidden = true
        if contextPanel == nil {
            let content = ContextPanel(in: panel.contentView, traits: traitCollection)
            contextPanel = content
            content.perform = { [weak self, weak content] action in
                guard let self, let content, self.contextPanel === content,
                      self.importing, !self.editingContext, self.checkLifetime(interaction: true) else { return }
                guard !self.attached || self.panelDraft == self.snapshot else { self.showKeys(); return }
                self.handleContext(action, in: content)
            }
            content.refresh = { [weak self] in self?.updateContextLabel() }
        }
        updateContextLabel()
    }

    private var canConfirmContext: Bool {
        if !importing || details.situation.isEmpty || contextPanel?.verified == true { return true }
        status.text = "Vérifie le texte avant de continuer"
        return false
    }

    private func handleContext(_ action: ContextPanel.Action, in content: ContextPanel) {
        switch action {
        case .apply:
            confirmContext(content)
            return
        case .erase: showKeys(); return
        case .cancel: cancelContextChanges(); return
        case let .relationship(value): details.relationship = value
        case let .intention(value): details.intention = value
        case .recall:
            if let saved = ContextPreferences.saved {
                details.relationship = saved.relationship
                details.intention = saved.intention
            }
        case .forget: ContextPreferences.forget()
        default: editExchange(action, in: content); return
        }
        updateContextLabel()
    }

    private func confirmContext(_ content: ContextPanel) {
        guard attached, canConfirmContext, panelDraft == snapshot, confirmPrivateBounds() else { return }
        if content.remember { ContextPreferences.save(details) }
        armSession()
    }

    private func editExchange(_ action: ContextPanel.Action, in content: ContextPanel) {
        let exchange = ContextExchange(details.situation)
        let result: String?
        switch action {
        case let .edit(index):
            content.editingIndex = index
            if let index {
                if exchange.isBlock { beginContextEdit(text: details.situation) }
                else if exchange.lines.indices.contains(index) { beginContextEdit(text: exchange.lines[index].text) }
            } else { beginContextEdit(text: "") }
            return
        case let .speaker(index): result = exchange.changingSpeaker(at: index)
        case let .remove(index): result = exchange.removing(index)
        default: return
        }
        guard let result else { status.text = "Contexte trop long · 2 000 caractères max."; return }
        details.situation = result
        content.resetConfirmation()
        updateContextLabel()
    }

    private func pasteButton(image: Bool) -> UIView {
        let target = PasteTarget(image: image, traits: traitCollection)
        target.receive = { [weak self, weak target] text in
            guard let self, let target, target.window != nil, self.attached, let content = self.contextPanel,
                  target.isDescendant(of: content), self.importing, !self.editingContext, self.checkLifetime(),
                  self.documentID == self.textDocumentProxy.documentIdentifier, self.panelDraft == self.snapshot else { return }
            guard let text, !text.isEmpty else {
                self.status.text = image ? "Capture illisible · essaie dans Essai privé" : "Collage indisponible · touche Écrire"
                return
            }
            guard let combined = ReviewContext.appending(text, to: self.details.situation) else {
                self.status.text = "Contexte vide ou trop long · 2 000 caractères max."
                return
            }
            self.details.situation = combined
            content.resetConfirmation()
            self.updateContextLabel()
        }
        return target
    }

    private func updateContextLabel() {
        guard importing, !editingContext else { return }
        status.text = details.situation.isEmpty ? "Contexte" : "Vérifie l’extrait avant de l’appliquer"
        contextPanel?.render(details, saved: ContextPreferences.saved != nil,
                             textPaste: pasteButton(image: false), imagePaste: pasteButton(image: true))
    }

}

private extension KeyboardViewController {
    var detail: UILabel { reviewPanel.detail }
    var proposal: UIButton { reviewPanel.proposal }
    var scroll: UIScrollView { reviewPanel.scroll }

    // Keep the first grid independent of the review and context controls.
    func mountCardIfNeeded() {
        guard reading.arrangedSubviews.isEmpty else { return }
        reading.axis = .vertical
        reading.spacing = 4
        reading.addArrangedSubview(panel)
        reading.addArrangedSubview(apply)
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
        let applyHeight = apply.heightAnchor.constraint(equalToConstant: 44)
        applyHeight.priority = UILayoutPriority(999)
        applyHeight.isActive = true
        proposal.addAction(UIAction { [weak self] _ in self?.applyRewrite() }, for: .touchUpInside)
        reviewPanel.onPreview = { [weak self] value in self?.previewVariant(value) ?? false }
        apply.isHidden = true
        refreshPalette()
    }
}

private extension KeyboardViewController {
    func startContextTimer() {
        if lifetime == nil { lifetime = ContextLifetime(at: .now) }
        guard sessionExpiry == nil else { return }
        sessionExpiry = Task { [weak self] in
            // Activity updates the deadline in memory without allocating a task per key.
            while !Task.isCancelled, let deadline = self?.lifetime?.deadline {
                do { try await Task.sleep(until: deadline, clock: .continuous) } catch { return }
                guard !Task.isCancelled, self?.checkLifetime() == true else { return }
            }
        }
    }

    func checkLifetime(interaction: Bool = false) -> Bool {
        guard lifetime?.allows(.now, interaction: interaction) == false else { return true }
        if editingContext {
            cancelPrivateEdit(reason: "La note a expiré. Touche le clavier pour reprendre.")
        } else { showKeys() }
        status.text = "Contexte expiré"
        return false
    }

    func matchesContext(_ current: DraftSnapshot) -> Bool {
        if details.situation.isEmpty { return sessionDraft?.sameComposition(as: current) == true }
        return ContextLifetime.canCarryPrivateText(from: sessionDraft, to: current)
    }

    func confirmPrivateBounds() -> Bool {
        guard !details.situation.isEmpty else { return true }
        guard ContextLifetime.canCarryPrivateText(from: panelDraft, to: snapshot) else {
            status.text = "Champ incomplet · utilise Essai privé"
            return false
        }
        return true
    }
}

private extension KeyboardViewController {
    func bindStrip() {
        review.addAction(UIAction { [weak self] _ in
            self?.finishPending()
            self?.analyze()
        }, for: .touchUpInside)
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(heldReview(_:)))
        review.addGestureRecognizer(hold)
        strip.history.addAction(UIAction { [weak self] _ in
            self?.finishPending()
            self?.showContext()
        }, for: .touchUpInside)
        strip.keyboard.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.finishPending()
            if self.editingContext { self.finishContextEdit(save: false) }
            else if self.importing { self.cancelContextChanges() }
            else { self.returnToTyping() }
        }, for: .touchUpInside)
        strip.settings.menu = UIMenu(children: [UIDeferredMenuElement.uncached { [weak self] done in
            done(self?.settingsMenu().children ?? [])
        }])
        strip.undo.addAction(UIAction { [weak self] _ in self?.restoreSelection() }, for: .touchUpInside)
    }

    @objc func heldReview(_ sender: UILongPressGestureRecognizer) {
        guard sender.state == .began, !editingContext, !importing else { return }
        finishPending()
        if showingResult { reviewPanel.toggleDetails() }
        else { analyze() }
    }

    func showUndo(_ original: DraftSnapshot, _ value: String, _ now: DraftSnapshot) {
        undoState = SelectionUndo(selection: original, insertion: value, confirmed: now,
                                  now: ProcessInfo.processInfo.systemUptime)
        guard undoState != nil else { status.text = "✓ Texte remplacé"; return }
        strip.undo.setTitle("✓ Remplacé · Annuler", for: .normal)
        strip.undo.accessibilityHint = "Sélectionne à nouveau la phrase puis touche Annuler"
        strip.undo.isHidden = false
        status.isHidden = true
        undoExpiry = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(10)) } catch { return }
            self?.discardUndo()
        }
    }

    func discardUndo() {
        guard undoState != nil else { return }
        undoState = nil
        undoExpiry?.cancel()
        undoExpiry = nil
        strip.undo.isHidden = true
    }

    func restoreSelection() {
        guard attached, reading.isHidden, !editingContext, let undoState else { return }
        let current = snapshot
        let clock = ProcessInfo.processInfo.systemUptime
        guard undoState.mayKeep(current, now: clock) else { discardUndo(); return }
        guard let value = undoState.restoration(current, now: clock), current == snapshot else {
            strip.undo.setTitle("Resélectionne la phrase", for: .normal)
            UIAccessibility.post(notification: .announcement, argument: "Resélectionne la phrase pour annuler")
            return
        }
        commitSelection(current, value, restoring: true)
    }
}

// Native paste requires a user gesture. This target never queries the general pasteboard.
private final class PasteTarget: UIView {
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
        if image {
            guard let provider = itemProviders.first(where: { $0.hasItemConformingToTypeIdentifier("public.image") }) else { receive?(nil); return }
            provider.loadDataRepresentation(forTypeIdentifier: "public.image") { [weak self] data, _ in
                Task { @MainActor [weak self] in
                    guard self?.window != nil else { return }
                    let lines: [String]?
                    if let data { lines = try? await CaptureText.recognize(data) } else { lines = nil }
                    self?.receive?(lines?.joined(separator: "\n"))
                }
            }
            return
        }
        guard let provider = itemProviders.first(where: { $0.canLoadObject(ofClass: NSString.self) }) else { receive?(nil); return }
        provider.loadObject(ofClass: NSString.self) { [weak self] item, _ in
            let text = item as? String
            DispatchQueue.main.async { self?.receive?(text) }
        }
    }
}

#if targetEnvironment(simulator) && NUANCE_GALLERY
    extension KeyboardViewController {
        // Render only in the unattached unit-test controller, with fictional content.
        func prepareGallery(_ screen: String) {
            precondition(!attached && view.window == nil)
            if ["context", "import", "relations", "intentions"].contains(screen) {
                details = ReviewContext(relationship: .friend, intention: .interestAndReserve)
                showContext()
                if screen == "import" {
                    details.situation = "Message reçu · Pour vendredi ?"
                    contextPanel?.resetConfirmation()
                    updateContextLabel()
                }
                return
            }
            if ["card", "unselected", "ambiguous", "undo"].contains(screen) {
                let draft = "Tu m’en veux ? Promis ?"
                let original = DraftSnapshot(document: UUID(), selected: screen == "unselected" ? nil : draft,
                                             before: screen == "unselected" ? draft : "", after: screen == "ambiguous" ? nil : "")
                if screen == "undo" {
                    let value = "Tu m’en veux ?"
                    let echo = DraftSnapshot(document: original.document, selected: nil, before: value, after: "")
                    showUndo(original, value, echo)
                    return
                }
                let options = ReviewContext(relationship: .friend, intention: .reserve)
                showCard("")
                renderReview(NuanceEngine.fallback(draft, details: options), original: original, options: options)
                return
            }
            let signals: [String: ReadingCue] = ["suggestion": .shorten, "pause": .pause, "review": .reserve]
            let cue = signals[screen] ?? .neutral
            displayCue(cue == .neutral ? nil : cue.bannerTitle, indicator: cue, source: "Règles locales", sample: "Dem")
            displaySuggestions(["demain", "demande", "demi"].map { word in
                let button = UIButton(type: .system)
                button.setTitle(word, for: .normal)
                button.tintColor = .label
                return button
            })
        }
    }
#endif
