import Foundation

enum SemanticCue: String, CaseIterable {
    case quiet, privacy, reassurance, justification, escalation, repetition

    var indicator: ReadingCue {
        switch self {
        case .quiet: return .neutral
        case .privacy: return .reserve
        case .reassurance: return .clarify
        case .justification, .repetition: return .shorten
        case .escalation: return .pause
        }
    }

    var question: String? {
        switch self {
        case .quiet: return nil
        case .privacy: return "Envie de confier tout ça maintenant ?"
        case .reassurance: return "Que veux-tu savoir de l’autre ?"
        case .justification: return "Quelle explication suffit ici ?"
        case .escalation: return "Peux-tu dire ce qui t’a blessée ?"
        case .repetition: return "As-tu besoin de le redire ?"
        }
    }

    static func eligible(_ draft: String) -> Bool {
        guard (24...2000).contains(draft.count), DraftAttribution.authoredParts(draft) == nil else { return false }
        return draft.split(whereSeparator: { $0.isWhitespace }).prefix(5).count == 5
    }

    // Automatic review is additive. Detailed review remains available for every draft.
    static func consultAfterPause(_ draft: String) async -> Bool {
        !Task.isCancelled && shouldConsult(draft)
    }
    static func shouldConsult(_ draft: String) -> Bool {
        guard eligible(draft), LocalReview.match(draft) == nil else { return false }
        let text = LocalReview.normalized(draft)
        guard !protectedStatement(text) else { return false }
        let clauses = text.split(whereSeparator: { ".?!,;…\n".contains($0) })
            .filter { $0.contains(where: { $0.isLetter }) }
        // Short, single statements often express a boundary, a fact or a feeling.
        guard clauses.count > 1 || text.split(whereSeparator: { $0.isWhitespace }).count >= 10 else { return false }
        return LocalReview.concise(draft) == nil && !text.hasPrefix("je voudrais que tu me dises quand ")
    }

    static func protectedStatement(_ text: String) -> Bool {
        if LocalReview.chosenConfidence(text) || ReviewGuard.requestsHelp(text) { return true }
        let words = LocalReview.words(text).joined(separator: " ")
        if ["j ai besoin de ton aide", "j aimerais que tu m ecoutes", "j ai besoin de ton soutien",
            "j ai besoin de te parler", "je ne veux pas", "je prefere ne pas"].contains(where: words.contains) { return true }
        let logistics = ["je confirme", "je serai la", "on se retrouve", "rendez vous confirme"]
        return !text.contains("?") && logistics.contains(where: words.hasPrefix) &&
            (words.contains("rendez vous") || words.contains("heure") || words.contains(where: { $0.isNumber }))
    }

    static func verified(_ category: String, evidence: String, draft: String) -> SemanticCue? {
        guard let cue = SemanticCue(rawValue: category) else { return nil }
        if cue == .quiet { return .quiet }
        guard DraftAttribution.authoredParts(draft) == nil, !protectedStatement(LocalReview.normalized(draft)) else { return nil }
        let quote = evidence.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (5...100).contains(quote.count), quote.contains(where: { $0.isLetter }),
              draft.contains(quote) else { return nil }
        return cue
    }
}
