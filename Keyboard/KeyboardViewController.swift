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
    private let bar = UIStackView()
    private let keys = KeyGrid()
    private let reading = UIStackView()
    private var reviewSnapshot: DraftSnapshot?
    private var fallbackTask: Task<Void, Never>?
    private var modelDeadline: Task<Void, Never>?
    private var cueTask: Task<Void, Never>?
    private let status = StatusLabel()
    private let detail = UILabel()
    private let proposal = UIButton(type: .custom)
    private let phrase = UILabel()
    private let insertIcon = UIImageView(image: UIImage(systemName: "arrow.up.left.circle.fill"))
    private let selectionHint = UILabel()
    private let scroll = UIScrollView()
    private let surface = CAGradientLayer()
    private let header = UIStackView()
    private lazy var headerHeight = header.heightAnchor.constraint(equalToConstant: 56)
    private lazy var compactReview = review.widthAnchor.constraint(equalToConstant: 44)
    private lazy var statusHeight = status.heightAnchor.constraint(equalToConstant: 20)
    private weak var switchKey: GlassKey?
    private var switchWidth: NSLayoutConstraint?
    private var symbolPage = 0
    private let panel = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterial))
    private lazy var review = button("Nuance", .primary) { [weak self] in self?.analyze() }
    private lazy var apply = button("Copier sur cet iPhone", .primary) { [weak self] in self?.copyProposal() }

    override func viewDidLoad() {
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
        suggestions.accessibilityIdentifier = "NuanceSuggestions"
        suggestions.spacing = 4
        suggestions.distribution = .fillEqually
        suggestions.isHidden = true
        bar.addArrangedSubview(suggestions)
        let history = button("Contexte", symbol: "ellipsis.bubble") { [weak self] in self?.showContext() }
        history.accessibilityHint = "Ajouter des messages ou préciser ton intention"
        contextButton = history
        let typing = button("Clavier", symbol: "keyboard") { [weak self] in
            guard let self else { return }
            if self.editingContext { self.finishContextEdit(save: false); return }
            self.returnToTyping()
        }
        typingButton = typing
        let settings = button("Réglages", symbol: "gearshape") {}
        settingsButton = settings
        settings.menu = UIMenu(children: [UIDeferredMenuElement.uncached { [weak self] completion in
            completion(self?.settingsMenu().children ?? [])
        }])
        settings.showsMenuAsPrimaryAction = true
        for control in [history, typing, settings] {
            control.tintAdjustmentMode = .normal
            control.tintColor = GlassKey.accentText
            control.setPreferredSymbolConfiguration(UIImage.SymbolConfiguration(pointSize: 19, weight: .semibold), forImageIn: .normal)
            bar.addArrangedSubview(control)
            control.widthAnchor.constraint(equalToConstant: 46).isActive = true
        }
        review.setTitle("✦  Nuance", for: .normal)
        // One fixed envelope. Suggestions share the toolbar with the star.
        // A caption, when present, cannot move or compress the key grid.
        header.axis = .vertical
        header.addArrangedSubview(bar)
        header.addArrangedSubview(status)
        headerHeight.isActive = true
        root.addArrangedSubview(header)
        status.accessibilityIdentifier = "NuanceStatus"
        review.accessibilityHint = "Relire le passage sélectionné ou le texte visible"
        status.textAlignment = .center
        status.adjustsFontSizeToFitWidth = true
        status.minimumScaleFactor = 0.75
        statusHeight.priority = .init(999)
        statusHeight.isActive = true
        status.isHidden = true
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
        detail.adjustsFontForContentSizeCategory = true
        selectionHint.adjustsFontForContentSizeCategory = true
        proposal.accessibilityIdentifier = "NuanceProposal"
        proposal.isHidden = true
        proposal.backgroundColor = GlassKey.accentText.withAlphaComponent(0.11)
        proposal.layer.cornerRadius = 14
        proposal.addAction(UIAction { [weak self] _ in self?.applyRewrite() }, for: .touchUpInside)
        phrase.font = .preferredFont(forTextStyle: .headline)
        phrase.adjustsFontForContentSizeCategory = true
        phrase.numberOfLines = 0
        phrase.isAccessibilityElement = false
        insertIcon.tintColor = GlassKey.accentText
        insertIcon.contentMode = .scaleAspectFit
        let content = UIStackView(arrangedSubviews: [phrase, insertIcon])
        content.spacing = 10
        content.isUserInteractionEnabled = false
        content.translatesAutoresizingMaskIntoConstraints = false
        proposal.addSubview(content)
        selectionHint.font = .preferredFont(forTextStyle: .footnote)
        selectionHint.textColor = GlassKey.accentText
        selectionHint.numberOfLines = 0
        selectionHint.isHidden = true
        let card = UIStackView(arrangedSubviews: [proposal, selectionHint, detail])
        card.axis = .vertical
        card.spacing = 8
        card.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(card)
        let minimumTap = proposal.heightAnchor.constraint(greaterThanOrEqualToConstant: 48)
        minimumTap.priority = .defaultHigh
        let bottom = content.bottomAnchor.constraint(equalTo: proposal.bottomAnchor, constant: -12)
        bottom.priority = .init(999)
        NSLayoutConstraint.activate([
            minimumTap, bottom,
            content.topAnchor.constraint(equalTo: proposal.topAnchor, constant: 12),
            content.leadingAnchor.constraint(equalTo: proposal.leadingAnchor, constant: 12),
            content.trailingAnchor.constraint(equalTo: proposal.trailingAnchor, constant: -12),
            insertIcon.widthAnchor.constraint(equalToConstant: 24),
            card.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 10),
            card.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -10),
            card.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 10),
            card.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -10),
            card.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -20)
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
        buildKeys()
    }

    @objc private func refreshPalette() {
        let dark = traitCollection.userInterfaceStyle == .dark
        let solid = UIAccessibility.isReduceTransparencyEnabled || traitCollection.accessibilityContrast == .high
        let values: [CGFloat] = dark ? [0.18, 0.12, 0.10, 0.08] : [0.93, 0.89, 0.86, 0.83]
        panel.contentView.backgroundColor = solid ? .secondarySystemBackground : .clear
        status.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
            for: .systemFont(ofSize: 13, weight: .medium), maximumPointSize: 17, compatibleWith: traitCollection)
        view.setNeedsLayout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        surface.colors = values.map { UIColor(red: $0, green: $0 + 0.025, blue: $0 + 0.065, alpha: solid ? 1 : 0.96).cgColor }
        panel.layer.borderColor = UIColor(white: dark ? 1 : 0, alpha: dark ? 0.23 : 0.12).cgColor
        CATransaction.commit()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        let area = view.safeAreaLayoutGuide.layoutFrame
        let compact = area.height < 215
        let tight = compact || area.width < 360
        let target: CGFloat = compact ? 46 : (area.height < 250 ? 52 : 56)
        if headerHeight.constant != target { headerHeight.constant = target }
        let caption: CGFloat = compact ? 17 : 20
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
        super.viewWillAppear(animated)
        if keys.arrangedSubviews.isEmpty { buildKeys() }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        showLetterPreview = !UserDefaults.standard.bool(forKey: "hideLetters")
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
        // The text proxy also notifies us about our own insertion, sometimes
        // after insertText returns. Leave the verification alive for this event.
        if !ownEdit, insertionCheck != nil, reading.isHidden { return }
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
            if sessionDraft?.sameComposition(as: current) == true { sessionDraft = current }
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
        attached = false
        stopTypingEffects()
        numeric = false
        symbolPage = 0
        keys.arrangedSubviews.forEach { $0.removeFromSuperview() }
        resetGesture()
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
        // Every edit invalidates work immediately, but a hidden clean card
        // needs no further UIKit writes while both thumbs are typing.
        let resetCard = isViewLoaded && (!reading.isHidden || showingResult || !rewrite.isEmpty)
        insertionCheck?.cancel()
        insertionCheck = nil
        reviewStart = nil
        if resetCard || lastIndicator != .neutral {
            review.markForReview(.neutral)
            review.setTitle("✦  Nuance", for: .normal)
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
            proposal.isHidden = true
            proposal.isEnabled = false
            proposal.accessibilityLabel = nil
            phrase.text = nil
            selectionHint.isHidden = true
            selectionHint.text = nil
            detail.isHidden = false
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
        let (indicator, hint) = result
        displayCue(hint, indicator: indicator, source: "Règles locales", sample: sample)
        if staged && hint == nil && sample.count <= 2000 {
            status.text = details.label.isEmpty ? "Contexte actif" : details.label
            status.textColor = GlassKey.accentText
        }
        if hint == nil && !sample.isEmpty && sample.count <= 2000 {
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
        if hint != nil || sample.count > 2000 { hideWords() }
        let now = ProcessInfo.processInfo.systemUptime
        if vibrations && indicator == .pause && lastIndicator != .pause && now - lastImpact >= 8 && view.window != nil {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.45)
            lastImpact = now
        }
        lastIndicator = indicator
        review.markForReview(indicator)
        review.setTitle(hint == nil ? "✦  Nuance" : indicator.bannerTitle + "  ›", for: .normal)
        review.accessibilityLabel = "Nuance"
        review.accessibilityValue = hint.map { indicator.bannerTitle + ". " + $0 + " " + source }
        status.textColor = indicator.ink
        if let hint {
            status.text = hint + " · " + source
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
        compactReview.isActive = false
        review.setTitle("✦  Nuance", for: .normal)
    }

    // Never offer a partially visible spelling change as a one-tap edit.
    func displaySuggestions(_ controls: [UIButton]) {
        hideWords()
        guard lastIndicator == .neutral, reading.isHidden, !editingContext else { return }
        let toolsWidth = bar.arrangedSubviews.suffix(3).reduce(CGFloat(0)) { $0 + $1.bounds.width }
        let available = bar.layoutMarginsGuide.layoutFrame.width - compactReview.constant - toolsWidth - 4 * bar.spacing
        var widest: CGFloat = 0
        for control in controls.prefix(3) {
            let width = max(widest, control.intrinsicContentSize.width + 8, 44)
            let count = CGFloat(suggestions.arrangedSubviews.count)
            guard width * (count + 1) + count * suggestions.spacing <= available else { continue }
            widest = width
            suggestions.addArrangedSubview(control)
        }
        guard !suggestions.arrangedSubviews.isEmpty else { return }
        review.setTitle("✦", for: .normal)
        suggestions.isHidden = false
        compactReview.isActive = true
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
        guard (2...32).contains(word.count), word.allSatisfy({ $0.isLetter }) else { return }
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
            control.backgroundColor = GlassKey.accentText.withAlphaComponent(0.07)
            control.layer.cornerRadius = 8
            control.tintColor = GlassKey.accentText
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
    private static let variants = ["a":"àâäáãåæ", "e":"éèêë", "i":"îïíì", "o":"ôöœóòõ",
                                   "u":"ùûüú", "c":"ç", "y":"ÿý", "n":"ñ", "s":"ß"]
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
        if staged && sessionDraft?.sameComposition(as: snapshot) != true { clearContext() }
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
        importing = false; clearContext(); detail.text = nil
        reading.isHidden = true
        apply.isHidden = true
        keys.isHidden = false
        if keys.arrangedSubviews.isEmpty { buildKeys() }
        if attached { automaticShift() }
        refreshCue()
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
        review.accessibilityValue = nil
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
        if importing, panelDraft != snapshot { showKeys(); return }
        if !reading.isHidden && !importing { returnToTyping(); return }
        checkDocument(); invalidate()
        if staged {
            if sessionDraft?.sameComposition(as: snapshot) != true { clearContext(); showKeys(); return }
            if !details.situation.isEmpty {
                showContext()
                status.text = "Vérifie le texte puis touche Nuance"
                return
            }
        }
        let original = snapshot
        let draft = original.draft
        let options = details
        let summary = options.label.isEmpty ? "Avec contexte" : options.label
        guard !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            if importing && hasContext { armSession() }
            else if staged { status.text = "Contexte actif · écris ton message" }
            else if importing { status.text = "Écris d’abord ton message" }
            else { status.text = "Texte indisponible"; showCard("Sélectionne le passage dans la zone de saisie, puis touche Nuance.") }
            return
        }

        let token = generation

        reviewStart = ProcessInfo.processInfo.systemUptime
        let turns: [Turn] = []
        clearContext()
        // Carry only the two choices back to the same, unchanged draft.
        details = ReviewContext(relationship: options.relationship, intention: options.intention)
        reviewSnapshot = original
        showCard("Analyse en cours…")
        review.setTitle("Retour au clavier", for: .normal)
        review.accessibilityLabel = "Retour au clavier"
        status.text = "Relecture sur cet iPhone…"
        analysisTask = Task { [weak self] in
            let local = await NuanceEngine.initialReview(draft, details: options)
            guard !Task.isCancelled, let self, self.generation == token, self.attached else { return }
            self.continueReview(local, original: original, options: options, summary: summary, turns: turns, token: token)
        }
    }
    private func continueReview(_ local: Advice, original: DraftSnapshot, options: ReviewContext,
                                summary: String, turns: [Turn], token: Int) {
        guard snapshot == original else { showKeys(); return }
        let draft = original.draft
        detail.text = local.rewrite.isEmpty ? local.counsel : local.rewrite
        status.text = "Règles locales · vérification en cours…"
        if draft.trimmingCharacters(in: .whitespacesAndNewlines).count == 1 {
            present(local.withReason("Texte trop court pour l’IA"), original: original, options: options, summary: summary, turns: turns)
            return
        }
        if NuanceEngine.readyLocally(local, details: options) {
            present(local, original: original, options: options, summary: summary, turns: turns)
            return
        }
        let availability = NuanceEngine.availability
        if availability != "Disponible" {
            present(local.withReason(availability), original: original, options: options, summary: summary, turns: turns)
            return
        }
        fallbackTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(Typing.reviewBudget)) } catch { return }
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
    // An explanation label is not a quotation. Show only a span the host supplied.
    static func passage(_ signal: String, in draft: String) -> String? {
        let candidate: String
        if let start = signal.firstIndex(of: "«"), let end = signal.lastIndex(of: "»"), start < end {
            candidate = String(signal[signal.index(after: start)..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
        } else { candidate = signal }
        guard (2...100).contains(candidate.count),
              let span = draft.range(of: candidate, options: [.caseInsensitive]),
              draft[span].count < draft.count else { return nil }
        return String(draft[span])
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
        if let passage = Self.passage(advice.signal, in: original.draft) {
            line("« " + passage + " »", .footnote, GlassKey.accentText)
        }
        let hasVariant = !advice.rewrite.isEmpty
        let tip = advice.counsel.replacingOccurrences(of: #"^(Conserver|Reformuler|Attendre) · "#,
                                                     with: "", options: .regularExpression)
        if !hasVariant || !["Une autre formulation", "Autre formulation"].contains(advice.signal) {
            line(tip, hasVariant ? .subheadline : .body, hasVariant ? .secondaryLabel : .label)
        }
        if !options.situation.isEmpty && advice.source.contains("sans IA") {
            line("Contexte libre non interprété.", .footnote, .secondaryLabel)
        }
        let available = original.canReplace(snapshot, with: advice.rewrite)
        status.text = advice.source
        if let start = reviewStart {
            let duration = ProcessInfo.processInfo.systemUptime - start
            let elapsed = duration < 1 ? "\(Int(duration * 1000)) ms" : String(format: "%.1f s", duration)
            status.accessibilityValue = elapsed
        }
        self.showingResult = true
        self.review.setTitle("Garder mes mots", for: .normal)
        self.review.accessibilityLabel = "Garder mes mots"
        self.review.accessibilityHint = "Revenir au clavier sans modifier le message"
        self.detail.attributedText = text
        self.detail.isHidden = text.length == 0
        defer {
            if UIAccessibility.isVoiceOverRunning {
                let target: UIView = hasVariant ? proposal : detail
                UIAccessibility.post(notification: .layoutChanged, argument: target)
            }
        }
        self.scroll.contentOffset = .zero
        guard !advice.rewrite.isEmpty else { return }
        rewrite = advice.rewrite
        phrase.text = rewrite
        proposal.accessibilityLabel = rewrite
        proposal.isHidden = false
        if available {
            selectedSnapshot = original
            enableProposal()
        } else {
            proposal.isEnabled = false
            proposal.accessibilityHint = nil
            phrase.textColor = .label
            insertIcon.isHidden = true
            selectionHint.isHidden = false
            selectionHint.text = original.hasSelection
                ? "Sélectionne un extrait plus court puis touche Nuance."
                : "Sélectionne le passage à remplacer."
            if hasFullAccess { showCopyButton() }
        }
    }
    private func enableProposal() {
        apply.isHidden = true
        selectionHint.isHidden = true
        phrase.textColor = GlassKey.accentText
        insertIcon.isHidden = false
        proposal.accessibilityHint = "Remplacer la sélection par cette phrase"
        proposal.isEnabled = true
    }
    private func showCopyButton() {
        apply.isHidden = false
        apply.isEnabled = true
    }
    private func copyProposal() {
        checkDocument()
        guard attached, showingResult, hasFullAccess, !rewrite.isEmpty, !apply.isHidden,
              let original = reviewSnapshot, original == snapshot else { return }
        UIPasteboard.general.setItems([["public.utf8-plain-text": rewrite]],
            options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(60)])
        status.text = "Copie locale · colle dans la sélection"
    }
    private func applyRewrite() {
        checkDocument()
        guard attached, showingResult, proposal.isEnabled, !proposal.isHidden,
              !rewrite.isEmpty, let original = reviewSnapshot else { return }
        let current = snapshot
        let value = rewrite
        guard original == selectedSnapshot, original.canReplace(current, with: value),
              original.canReplace(snapshot, with: value) else {
            showKeys(); status.text = "Sélection modifiée · relance Nuance"; return
        }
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
            self.insertionCheck = nil
            let now = self.snapshot
            if original.confirmsInsertion(now, of: value) {
                self.hideWords()
                self.status.text = "✓ Texte remplacé"
                UIAccessibility.post(notification: .announcement, argument: "Texte remplacé")
            } else if now == original {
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
    private var sessionExpiry: Task<Void, Never>?
    private var inserting = false
    private weak var contextButton: GlassKey?
    private weak var typingButton: GlassKey?
    private weak var settingsButton: GlassKey?
    private var hasContext: Bool { !details.isEmpty }
    private func returnToTyping() {
        if attached, hasContext,
           importing || (staged && sessionDraft?.sameComposition(as: snapshot) == true)
            || (reviewSnapshot == snapshot && details.hasPreferences) {
            armSession()
        } else { showKeys() }
    }
    private func armSession(restartTimer: Bool = true) {
        guard hasContext, attached, documentID == textDocumentProxy.documentIdentifier,
              !importing || panelDraft == snapshot else {
            showKeys()
            return
        }
        invalidate()
        previousChoices = nil
        staged = true
        sessionDraft = snapshot
        panelDraft = nil
        importing = false
        contextList.arrangedSubviews.forEach { $0.removeFromSuperview() }
        contextScroll.removeFromSuperview()
        scroll.isHidden = false
        reading.isHidden = true
        keys.isHidden = false
        if keys.arrangedSubviews.isEmpty { buildKeys() }
        automaticShift()
        review.setTitle("✦  Nuance", for: .normal)
        review.accessibilityLabel = "Nuance"
        detail.text = nil
        apply.isHidden = true
        contextButton?.setImage(UIImage(systemName: "ellipsis.bubble.fill"), for: .normal)
        contextButton?.accessibilityValue = details.label.isEmpty ? "Contexte actif" : details.label
        status.text = details.label.isEmpty ? "Contexte actif" : details.label
        status.textColor = GlassKey.accentText
        if restartTimer { startContextTimer() }
    }
    private func startContextTimer() {
        sessionExpiry?.cancel()
        sessionExpiry = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(120)) } catch { return }
            guard let self, self.staged || self.importing else { return }
            if self.editingContext {
                // Never route the rest of a private note into the host field.
                self.cancelPrivateEdit(reason: "La note a expiré. Touche le clavier pour reprendre.")
            } else { self.showKeys() }
            self.status.text = "Contexte expiré"
        }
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
        review.setTitle("Valider", for: .normal)
        review.accessibilityLabel = "Valider"
        typingButton?.setImage(UIImage(systemName: "xmark"), for: .normal)
        typingButton?.accessibilityLabel = "Annuler"
        contextButton?.isEnabled = false
        settingsButton?.isEnabled = false
        status.text = text.isEmpty ? "Note privée · valide avec ↵" : String(text.suffix(46))
        status.textColor = .label
    }
    private func finishContextEdit(save: Bool) {
        guard editingContext else { return }
        guard attached, panelDraft == snapshot else { cancelPrivateEdit(); return }
        if save { details.situation = editBuffer.trimmingCharacters(in: .whitespacesAndNewlines) }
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
    private let contextScroll = UIScrollView()
    private let contextList = UIStackView()
    private func clearContext() {
        if editingContext { repeatTask?.cancel(); resetGesture(); status.text = nil }
        resetContextEditor()
        panelDraft = nil
        previousChoices = nil
        staged = false
        sessionDraft = nil
        sessionExpiry?.cancel()
        sessionExpiry = nil
        contextButton?.setImage(UIImage(systemName: "ellipsis.bubble"), for: .normal)
        contextButton?.accessibilityValue = nil
        details = ReviewContext()
        importing = false
        contextList.arrangedSubviews.forEach { $0.removeFromSuperview() }
        contextScroll.removeFromSuperview()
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
        if attached { checkDocument() }
        if importing && attached && panelDraft != snapshot { showKeys(); return }
        if staged && sessionDraft?.sameComposition(as: snapshot) != true { clearContext() }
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

    private func pasteButton(image: Bool) -> UIView {
        let target = PasteTarget(image: image)
        target.receive = { [weak self, weak target] text in
            guard let self, let target, target.window != nil, self.attached,
                  self.importing, !self.editingContext, self.documentID == self.textDocumentProxy.documentIdentifier else { return }
            guard let text, !text.isEmpty else {
                self.status.text = image ? "Capture illisible · essaie dans Essai privé" : "Collage indisponible · touche Écrire"
                return
            }
            guard let combined = ReviewContext.appending(text, to: self.details.situation) else {
                self.status.text = "Contexte vide ou trop long · 2 000 caractères max."
                return
            }
            self.details.situation = combined
            self.updateContextLabel()
        }
        return target
    }
    private func updateContextLabel() {
        guard importing else { return }
        contextList.arrangedSubviews.forEach { $0.removeFromSuperview() }
        status.text = "Contexte facultatif · 2 min"
        func row(_ buttons: [UIView]) {
            let line = UIStackView(arrangedSubviews: buttons)
            line.spacing = 5
            line.distribution = .fillEqually
            line.heightAnchor.constraint(equalToConstant: 44).isActive = true
            contextList.addArrangedSubview(line)
        }
        func note(_ text: String) {
            let label = UILabel()
            label.font = .preferredFont(forTextStyle: .footnote)
            label.adjustsFontForContentSizeCategory = true
            label.textColor = .secondaryLabel
            label.numberOfLines = 0
            label.text = text
            contextList.addArrangedSubview(label)
        }
        let relation = button(details.relationship.rawValue + " ⌄") {}
        relation.accessibilityLabel = "Relation"
        relation.accessibilityValue = details.relationship == .unspecified ? "Sans précision" : details.relationship.rawValue
        relation.accessibilityIdentifier = "NuanceRelationship"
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
        goal.accessibilityLabel = "Intention"
        goal.accessibilityValue = details.intention == .unspecified ? "Sans précision" : details.intention.rawValue
        goal.accessibilityIdentifier = "NuanceIntention"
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
        let cancel = button("Annuler") { [weak self] in self?.cancelContextChanges() }
        if hasContext {
            row([cancel, button("Appliquer", .primary) { [weak self] in self?.armSession() }])
        } else { row([cancel]) }
        row([button(details.situation.isEmpty ? "Écrire" : "Modifier") { [weak self] in
                 guard let self else { return }
                 self.beginContextEdit(text: self.details.situation)
             }, pasteButton(image: false), pasteButton(image: true)])
        if details.situation.isEmpty {
            note("Pour une capture, copie l’image puis touche l’icône de collage.")
        } else {
            note(details.situation)
            note("Vérifie le texte. Seule l’IA locale interprète ce contexte libre.")
            row([button("Effacer le texte") { [weak self] in
                self?.details.situation = ""
                self?.updateContextLabel()
            }])
        }
        if hasContext {
            row([button("Effacer le contexte") { [weak self] in self?.showKeys() }])
        }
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
        if details.hasPreferences {
            row([button("Mémoriser relation et intention") { [weak self] in
                guard let self else { return }
                ContextPreferences.save(self.details)
                self.updateContextLabel()
            }])
        }
        note("Choix actifs 2 min pour ce message. La fermeture du clavier efface la session.")
    }

}

private final class StatusLabel: UILabel {
    override var text: String? {
        didSet {
            let empty = text?.isEmpty ?? true
            if isHidden != empty { isHidden = empty }
        }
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
        case .reserve, .shorten, .clarify: return UIColor { $0.userInterfaceStyle == .dark
            ? UIColor(red: 1, green: 0.75, blue: 0.48, alpha: 1)
            : UIColor(red: 0.53, green: 0.19, blue: 0, alpha: 1) }
        case .pause: return UIColor { $0.userInterfaceStyle == .dark
            ? UIColor(red: 1, green: 0.63, blue: 0.61, alpha: 1)
            : UIColor(red: 0.68, green: 0.04, blue: 0.08, alpha: 1) }
        }
    }
}

// Native paste requires a user gesture. This target never queries the general pasteboard.
private final class PasteTarget: UIView {
    var receive: ((String?) -> Void)?
    private let image: Bool
    init(image: Bool) {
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
