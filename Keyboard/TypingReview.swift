import UIKit

/// Owns the single debounce for both engines. Appearance can load the grant,
/// but only an edit from this keyboard can arm the remote path.
@MainActor
final class TypingReview {
    private weak var host: KeyboardViewController?
    private weak var strip: KeyboardStrip?
    private var grant: UUID?
    private var loading: Task<Void, Never>?
    private var work: Task<Void, Never>?
    private var deadline: Task<Void, Never>?
    private var expiry: Task<Void, Never>?
    private let analysis = AutomaticAnalysis()
    private var version = 0
    private var pending: AutomaticDraft?
    private var localWork: Task<Void, Never>?
    private var localCue = ReadingCue.neutral
    private var lastImpact: TimeInterval = -10

    func bind(_ host: KeyboardViewController, strip: KeyboardStrip) {
        self.host = host
        self.strip = strip
        strip.autoPause.addAction(UIAction { [weak self] _ in self?.pause() }, for: .touchUpInside)
        strip.autoProposal.onTap = { [weak self] in self?.useResult() }
    }

    func begin() {
        end()
        guard PersonalKey.enabled, host?.hasFullAccess == true else { return }
        loading = Task { [weak self] in
            let saved = await Task.detached { PersonalKey.automaticRevision }.value
            guard !Task.isCancelled, let self, self.host?.attached == true, self.host?.hasFullAccess == true else { return }
            self.grant = saved
            self.strip?.autoEnabled = saved != nil
        }
    }

    func end() {
        loading?.cancel()
        loading = nil
        grant = nil
        cancel(session: true)
        strip?.autoEnabled = false
    }

    func cancel(session: Bool = false) {
        version &+= 1
        pending = nil
        localCue = .neutral
        cancelLocal()
        work?.cancel()
        work = nil
        deadline?.cancel()
        deadline = nil
        expiry?.cancel()
        expiry = nil
        analysis.reset(session: session)
        strip?.showAuto(nil)
    }

    private func pause() {
        guard grant != nil else { return }
        end()
        let stopped = PersonalKey.setAutomatic(false)
        host?.pausedOpenAI(stopped)
    }

    func schedule(typed: Bool) {
        let token = version
        let start = ContinuousClock.now
        // Capture only after an actual edit. A delayed echo may preserve this
        // exact snapshot but must never authorize a different host value.
        let draft = typed ? grant.flatMap { host?.automaticDraft(grant: $0) } : nil
        pending = draft
        work = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(Typing.localPause))
                guard !Task.isCancelled, self?.version == token else { return }
                self?.host?.refreshCue()
                if let draft, self?.host?.automaticDraft(grant: draft.grant) != draft {
                    self?.pending = nil
                    return
                }
                let pause = draft == nil ? Typing.modelPause : AutomaticAnalysis.delay
                try await Task.sleep(until: start.advanced(by: .milliseconds(pause)), clock: .continuous)
                guard !Task.isCancelled, let self, self.version == token else { return }
                if let draft {
                    let delay = AutomaticAnalysis.pause(for: draft, cue: self.localCue)
                    if delay > AutomaticAnalysis.delay {
                        try await Task.sleep(until: start.advanced(by: .milliseconds(delay)), clock: .continuous)
                        guard !Task.isCancelled, self.version == token else { return }
                    }
                    self.pending = nil
                    try await self.request(draft, token: token)
                } else if self.grant == nil {
                    await self.apple(token: token)
                }
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled, let self, self.version == token else { return }
                self.fallback(error as? OpenAIError)
                await self.apple(token: token)
            }
        }
    }

    private func request(_ draft: AutomaticDraft, token: Int) async throws {
        let valid: AutomaticAnalysis.Check = { [weak self] in
            guard let self, self.version == token, self.grant == draft.grant else { return false }
            return self.host?.automaticDraft(grant: draft.grant) == draft
        }
        limit(2500, token: token, remote: true)
        defer { if version == token { deadline?.cancel() } }
        guard let result = try await analysis.review(draft, cue: localCue, current: valid),
              valid(), PersonalKey.automaticRevision == draft.grant else { return }
        show(result, draft: draft)
        expiry = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(120)) } catch { return }
            guard self?.version == token else { return }
            self?.cancel(session: true)
            self?.host?.refreshCue()
        }
    }

    private func show(_ result: RemoteDecision, draft: AutomaticDraft) {
        switch result {
        case let .suggestion(text):
            signal(nil, .shorten, draft)
            strip?.showAuto(text)
        case let .question(question): signal(question, .clarify, draft)
        case .pause: signal("Prendre un moment avant de répondre ?", .pause, draft)
        case .keep, .withheld: break
        }
    }

    private func signal(_ label: String?, _ indicator: ReadingCue, _ draft: AutomaticDraft) {
        cancelLocal()
        strip?.clearWords()
        let local = strip?.review.signal
        let stronger = local == .pause || (indicator == .shorten && local == .reserve)
        host?.displayCue(label, indicator: stronger ? (local ?? indicator) : indicator,
                         source: "OpenAI", sample: draft.input.draft)
    }

    private func fallback(_ error: OpenAIError?) {
        guard let strip else { return }
        strip.clearWords()
        switch error {
        case .limit, .localLimit: strip.status.text = "Limite atteinte · analyse locale"
        case .permission, .invalidKey: strip.status.text = "Vérifie ta clé dans Nuance"
        default: strip.status.text = "OpenAI indisponible · analyse locale"
        }
    }

    private func limit(_ milliseconds: Int, token: Int, remote: Bool) {
        deadline?.cancel()
        deadline = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(milliseconds)) } catch { return }
            guard !Task.isCancelled, let self, self.version == token else { return }
            self.work?.cancel()
            if remote {
                self.analysis.reset()
                self.fallback(nil)
            }
        }
    }

    private func apple(token: Int) async {
        guard let original = host?.automaticSnapshot(), await SemanticCue.consultAfterPause(original.draft),
              !Task.isCancelled, version == token else { return }
        let start = ContinuousClock.now
        limit(Typing.automaticBudget, token: token, remote: false)
        defer { if version == token { deadline?.cancel() } }
        guard let cue = await NuanceEngine.semanticCue(original.draft), cue != .quiet,
              start.duration(to: .now) < .milliseconds(Typing.automaticBudget),
              !Task.isCancelled, version == token, host?.automaticSnapshot() == original else { return }
        host?.displayCue(cue.question, indicator: cue.indicator, source: "IA Apple", sample: original.draft)
    }

    // Host selection gestures can change the split without changing a single byte.
    // They never authorize a new request. A change while waiting cancels it.
    func preserves(_ snapshot: @autoclosure () -> DraftSnapshot) -> Bool {
        if let pending { return pending.original == snapshot() }
        guard let draft = analysis.active else { return false }
        let current = snapshot()
        if draft.original == current {
            if let result = analysis.result { strip?.showAuto(result.text) }
            return true
        }
        guard let result = analysis.result, !result.text.isEmpty,
              draft.original.sameVisibleDraft(as: current) else { return false }
        strip?.showAuto(result.text, ready: draft.original.acceptsSelection(current, replacement: result.text))
        return true
    }

    private func useResult() {
        guard let draft = analysis.active, let result = analysis.result, !result.text.isEmpty, let strip else { return }
        guard let host, host.hasFullAccess, PersonalKey.automaticRevision == draft.grant else {
            end()
            return
        }
        host.useAutomatic(draft, result: result, replace: strip.autoCanReplace)
    }
}

extension TypingReview {
    func cancelLocal() {
        localWork?.cancel()
        localWork = nil
    }

    func local(_ current: DraftSnapshot) {
        cancelLocal()
        let token = version
        localWork = Task { [weak self] in
            let result = await ReadingCue.compute(current.draft)
            guard !Task.isCancelled, self?.version == token, self?.host?.liveMatches(current) == true else { return }
            self?.localCue = result.0
            self?.host?.showCue(result, current: current)
            guard (1 ... 2000).contains(current.draft.count), let choice = self?.host?.languageChoice else { return }
            do { try await Task.sleep(for: .milliseconds(185)) } catch { return }
            let language = await Typing.detectLanguage(current.draft, preference: choice)
            guard !Task.isCancelled, self?.version == token else { return }
            self?.host?.completeWords(current, language: language)
        }
    }

    func display(_ hint: String?, indicator: ReadingCue, source: String, sample: String, previous: ReadingCue) {
        guard let strip else { return }
        let now = ProcessInfo.processInfo.systemUptime
        if host?.vibrations == true && indicator == .pause && previous != .pause && now - lastImpact >= 8 && strip.window != nil {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.45)
            lastImpact = now
        }
        strip.showSignal(indicator)
        strip.review.accessibilityLabel = "Nuance"
        strip.review.accessibilityValue = hint.map { indicator.bannerTitle + ". " + $0 + " " + source }
        strip.status.textColor = indicator.ink.resolvedColor(with: strip.traitCollection)
        strip.status.text = hint ?? (sample.count > 2000 ? "Sélectionne un extrait plus court" : nil)
    }
}
