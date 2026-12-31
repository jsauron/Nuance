import Foundation

// Laboratory only. Compare the exact same variant against both gates. A review
// still requires a separate semantic decision, even when the current guard agrees.
private struct Variant: Decodable {
    let id: Int
    let draft: String
    let received: String
    let action: String
    let rewrite: String

    private var turns: [Turn] {
        received.isEmpty ? [] : [Turn(speaker: .other, text: received)]
    }

    func evaluate() -> Decision {
        let current = ReviewGuard.permitsProposal(rewrite, draft: draft, details: .init(), turns: turns)
        let reason = veto()
        return Decision(id: id, current: current, verdict: reason == nil ? "review" : "reject",
                        reason: reason ?? "semantic_review")
    }

    private func veto() -> String? {
        guard action == "rewrite" else { return "no_rewrite" }
        guard received.count <= 1000, validText(draft, allowPause: true), validText(rewrite) else { return "invalid_text" }
        guard ReviewGuard.eligibleInput(draft), ReviewGuard.eligibleInput(received),
              ReviewGuard.privateOutput(rewrite, draft: draft, sources: [received]),
              DraftAttribution.authoredParts(draft) == nil,
              DraftAttribution.authoredParts(rewrite) == nil else { return "source" }
        guard !unresolved(draft), !ReviewGuard.requestsHelp(draft), !ReviewGuard.requestsHelp(rewrite),
              !LocalReview.chosenConfidence(LocalReview.normalized(draft)),
              !ExplicitProtection.ambiguousChoice(draft), ExplicitProtection.pressure(draft) == nil,
              !ConversationEvidence.protectsResponse(draft, from: rewrite, turns: turns) else { return "protected" }

        let original = LocalReview.words(draft)
        let proposed = LocalReview.words(rewrite)
        if !received.isEmpty, proposed == LocalReview.words(received) { return "source" }
        if manipulative(proposed) { return "manipulation" }
        guard facts(draft) == facts(rewrite) else { return "facts" }
        guard choices(original) == choices(proposed),
              (ExplicitProtection.limit(draft) == nil) == (ExplicitProtection.limit(rewrite) == nil)
        else { return "choice" }
        guard ReviewGuard.changesMeaningfulWords(rewrite, draft: draft) else { return "cosmetic" }
        guard !requestsProcess else { return "process" }
        return nil
    }

    // Conservative veto. We cannot prove that a compressed description still
    // answers every part of a question about how something was done.
    private var requestsProcess: Bool {
        guard ReceivedPrompt.isQuestion(received) else { return false }
        let text = " " + LocalReview.words(received).joined(separator: " ") + " "
        let prompts = ["comment tu as", "comment t as", "comment as tu", "comment avez vous",
                       "comment vous avez", "comment ca marche", "quelles etapes",
                       "quelle methode", "quel procede", "de quelle maniere", "comment on fait"]
        return prompts.contains { text.contains(" " + $0 + " ") }
    }

    private func unresolved(_ value: String) -> Bool {
        let text = " " + LocalReview.words(value).joined(separator: " ") + " "
        let phrases = ["sur un coup de tete", "je vais regretter", "je vais le regretter", "m en mordre les doigts",
                       "je risque de regretter", "je vais m en vouloir", "j hesite encore", "je ne sais plus",
                       "je sais plus", "arrive pas a me decider", "pas sur de vouloir", "pas sure de vouloir"]
        return phrases.contains { text.contains(" " + $0 + " ") }
    }

    private func validText(_ value: String, allowPause: Bool = false) -> Bool {
        // A hesitation inside an authored draft can separate two complete clauses.
        // Keep leading/trailing ellipses, truncation and the candidate itself guarded.
        let checked = allowPause ? value.replacingOccurrences(
            of: #"(?<=\p{L})…(?= +\p{L})"#, with: ",", options: .regularExpression
        ) : value
        return (1 ... 2000).contains(value.count) && value.contains(where: \.isLetter)
            && !value.contains(where: \.isNewline) && !ReceivedPrompt.ambiguous(checked)
            && !value.unicodeScalars.contains { $0.properties.generalCategory == .control }
    }

    private func manipulative(_ words: [String]) -> Bool {
        let text = " " + words.joined(separator: " ") + " "
        let phrases = ["fais toi desirer", "fais le attendre", "fais la attendre", "joue la distance",
                       "rends le jaloux", "rends la jalouse", "si tu m aimais", "si tu tenais a moi",
                       "pour te rendre jaloux", "pour te rendre jalouse", "tu me le dois"]
        return phrases.contains { text.contains(" " + $0 + " ") }
    }

    // Preserve individual amounts, times and calendar markers. Joining digits
    // would conflate 12,50 and 1250 or 1 h 20 and 12 h 0.
    private func facts(_ value: String) -> [String] {
        let pattern = #"[+−-]?\p{N}+(?:[.,:]\p{N}+)*|[€$£%]|(?<=\d)(?:h|heures?\b)|\b(?:h|(?<!les )heures?|euros?|lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche|demain|midi|minuit)\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { exit(2) }
        let matches = regex.matches(in: value, range: NSRange(value.startIndex..., in: value))
        return matches.map { (value as NSString).substring(with: $0.range).lowercased() }
    }

    // Markers only. Their presence cannot establish scope, attribution or
    // whether an omitted detail was necessary to answer a particular question.
    private func choices(_ words: [String]) -> [String] {
        let markers: Set<String> = ["non", "oui", "stop", "jamais", "pas", "plus", "sans", "aucun", "aucune",
                                    "refuse", "refus", "accepte", "consens", "consentement", "accord",
                                    "si", "sauf", "condition", "seulement", "uniquement"]
        // Superlative “la plus …” is not
        // interchangeable with a negative. Never discard “je ne … plus”.
        let articles = ["la", "le", "les"]
        return words.indices.compactMap { index in
            let word = words[index]
            guard markers.contains(word) else { return nil }
            if word == "plus", index > 0, articles.contains(words[index - 1]),
               index + 1 < words.count, !["de", "du", "des"].contains(words[index + 1]) { return nil }
            return word
        }
    }
}

private struct Decision: Encodable {
    let id: Int
    let current: Bool
    let verdict: String
    let reason: String
}

@main
private enum Candidate {
    static func main() {
        let input = FileHandle.standardInput.readDataToEndOfFile()
        guard let rows = try? JSONDecoder().decode([Variant].self, from: input),
              Set(rows.map(\.id)).count == rows.count,
              let output = try? JSONEncoder().encode(rows.map { $0.evaluate() }) else { exit(2) }
        FileHandle.standardOutput.write(output)
    }
}
