import Foundation

/// One visible composition, scoped to the originating field and current consent.
/// Never retain the imported note or any turns, even for a subsequent check.
struct AutomaticDraft: Equatable {
    let original: DraftSnapshot
    let input: MacInput
    let grant: UUID

    init?(_ original: DraftSnapshot, options: ReviewContext, grant: UUID?) {
        guard let grant, !original.hasSelection, let text = original.before, !text.isEmpty,
              original.after?.isEmpty != false, text.utf8.count <= 2048 else { return nil }
        self.original = original
        input = MacInput(text, received: "", options: options)
        self.grant = grant
    }

    // Only typography is folded for duplicate detection. Preserve line breaks,
    // accents, case, punctuation and every word. Never authorize an edit with it.
    private var typography: String {
        input.draft.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "’", with: "'")
            .split(whereSeparator: { $0.isWhitespace && !$0.isNewline })
            .joined(separator: " ")
    }

    // Fold a few unambiguous spelling repairs only for the duplicate check.
    // Fuzzy matching could merge negations, numbers, names or different moods.
    private var comparison: String {
        let corrections = ["beacoup": "beaucoup", "beuacoup": "beaucoup", "vraimnet": "vraiment",
                           "parfios": "parfois", "aujoud'hui": "aujourd'hui", "tomorow": "tomorrow",
                           "realy": "really", "definately": "definitely"]
        return typography.split(separator: " ").map { part -> String in
            let word = part.prefix { $0.isLetter || $0 == "'" }
            let suffix = part.dropFirst(word.count)
            guard let spelling = corrections[String(word)], suffix.allSatisfy({ $0.isPunctuation }) else {
                return String(part)
            }
            return spelling + suffix
        }.joined(separator: " ")
    }

    // Match complete acknowledgements only. Questions, emphasis, additional
    // words and emoji can change the meaning and must stay eligible.
    var isAcknowledgement: Bool {
        var text = typography
        if text.last == "." || text.last == "!" { text.removeLast() }
        guard text != text.uppercased() else { return false }
        switch text.trimmingCharacters(in: .whitespaces).lowercased() {
        case "ok merci", "ok, merci", "merci beaucoup", "bien reçu", "bien noté",
             "thank you", "ok thanks", "ok, thanks", "got it thanks": return true
        default: return false
        }
    }

    // A process-local, ephemeral duplicate check. Never used for authorization.
    var stamp: Int {
        var hasher = Hasher()
        hasher.combine(original.document)
        hasher.combine(grant)
        hasher.combine(comparison)
        hasher.combine(input.relation)
        hasher.combine(input.intention)
        return hasher.finalize()
    }

    func canApply(_ text: String, to current: DraftSnapshot, authorization: UUID?) -> Bool {
        grant == authorization && original.acceptsSelection(current, replacement: text)
            && RemoteDecision.allows(text, for: input)
    }
}

@MainActor
final class AutomaticAnalysis {
    typealias Check = @MainActor () -> Bool
    typealias Send = @MainActor (MacInput, UUID, @escaping Check) async throws -> MacReply
    nonisolated static let delay = 500
    nonisolated static func pause(for draft: AutomaticDraft, cue: ReadingCue) -> Int {
        guard cue == .neutral else { return delay }
        let end = draft.input.draft.last { !$0.isWhitespace }
        return end.map { ".!?…".contains($0) } == true ? delay : 850
    }

    private let send: Send
    private var lastSubmission: Int?
    private var version = 0
    private(set) var active: AutomaticDraft?
    private(set) var result: RemoteDecision?

    init(send: @escaping Send = { try await PersonalKey.automaticRequest($0, revision: $1, current: $2) }) {
        self.send = send
    }

    func reset(session: Bool = false) {
        version &+= 1
        active = nil
        result = nil
        if session { lastSubmission = nil }
    }

    // Called only by the stopped-typing path. No dispatch from appearance,
    // pasted context, system selection notifications, or a timer alone.
    func review(_ draft: AutomaticDraft, cue: ReadingCue = .neutral,
                current: @escaping Check) async throws -> RemoteDecision? {
        guard !Task.isCancelled, current(), active == nil,
              cue != .neutral || !draft.isAcknowledgement else { return nil }
        let stamp = draft.stamp
        guard stamp != lastSubmission, AutomaticPrivacy.allows(draft.input) else { return nil }
        let turn = version
        let valid: Check = { [weak self] in
            guard let self, self.version == turn, self.active == draft, !Task.isCancelled else { return false }
            return current()
        }
        active = draft
        lastSubmission = stamp
        do {
            let answer = try await send(draft.input, draft.grant, valid)
            guard valid() else { throw CancellationError() }
            let choice = await Self.checked(answer, draft.input)
            guard valid() else { throw CancellationError() }
            result = choice
            return choice
        } catch {
            if version == turn { active = nil }
            throw error
        }
    }

    nonisolated private static func checked(_ answer: MacReply, _ input: MacInput) async -> RemoteDecision {
        RemoteDecision.checked(answer, input: input)
    }
}
