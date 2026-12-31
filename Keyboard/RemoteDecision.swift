import Foundation

// A question is never a candidate message. A veto is not a positive verdict.
enum RemoteDecision: Equatable {
    case suggestion(String), question(String), pause, keep, withheld

    var text: String {
        if case let .suggestion(value) = self { return value }
        return ""
    }

    private static func protect(_ input: MacInput) -> Bool {
        let text = LocalReview.normalized(input.draft)
        let words = LocalReview.words(text).joined(separator: " ")
        let support = #"\b(?:reste|restez|rester|viens|venir) (?:encore |un peu |maintenant )?(?:avec moi|pres de moi|a mes cotes)\b"#
        return input.intention == Intention.feeling.rawValue || LocalReview.chosenConfidence(text) ||
            ReviewGuard.requestsHelp(input.draft) || words.range(of: support, options: .regularExpression) != nil
    }

    static func allows(_ text: String, for input: MacInput) -> Bool {
        guard input.allowed, text.utf8.count <= 680, RemotePrivacy.allows(text),
              !protect(input) else { return false }
        return RemoteFidelity.accepts(draft: input.draft, received: input.received, rewrite: text)
    }

    static func checked(_ answer: MacReply, input: MacInput) -> Self {
        guard answer.error == nil, input.allowed,
              let candidate = answer.rewrite, let question = answer.question else { return .withheld }
        if protect(input) { return .keep }
        switch answer.action {
        case "rewrite" where question.isEmpty && allows(candidate, for: input):
            return .suggestion(candidate)
        case "keep" where candidate.isEmpty && question.isEmpty: return .keep
        case "pause" where candidate.isEmpty && question.isEmpty:
            return .pause
        case "clarify" where candidate.isEmpty:
            guard question.last == "?", question.count <= 160, !question.contains(where: \.isNewline),
                  RemotePrivacy.allows(question), ReviewGuard.eligibleInput(question) else { return .withheld }
            return .question(question)
        default: return .withheld
        }
    }
}
