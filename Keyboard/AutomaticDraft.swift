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

    // A process-local, ephemeral duplicate check. Never used for authorization.
    var stamp: Int {
        var hasher = Hasher()
        hasher.combine(original.document)
        hasher.combine(grant)
        hasher.combine(input.draft.trimmingCharacters(in: .whitespacesAndNewlines))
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
    func review(_ draft: AutomaticDraft, current: @escaping Check) async throws -> RemoteDecision? {
        guard !Task.isCancelled, current(), active == nil, draft.stamp != lastSubmission,
              AutomaticPrivacy.allows(draft.input) else { return nil }
        let turn = version
        let valid: Check = { [weak self] in
            guard let self, self.version == turn, self.active == draft, !Task.isCancelled else { return false }
            return current()
        }
        active = draft
        lastSubmission = draft.stamp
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
