import Foundation

// Independent lab candidate. Derive a proposal from the draft, never from
// the reference proposed by an annotator. No message or span in the result.
struct Purpose {
    enum Link: String { case protected, insufficient, independent, answered, requested, unresolved }
    let kept: String
    let removed: String
    let link: Link
    let local: Bool

    init?(draft: String, received: String) {
        guard (1 ... 1000).contains(draft.count), received.count <= 1000,
              !draft.contains(where: \.isNewline), !received.contains(where: \.isNewline),
              draft.last == ".", let boundary = draft.range(of: ". "),
              draft.filter({ $0 == "." }).count == 2 else { return nil }
        let a = String(draft[...boundary.lowerBound])
        let b = String(draft[boundary.upperBound...])
        guard a.count > 3, b.count > 3, a.first?.isUppercase == true, b.first?.isUppercase == true else { return nil }
        let removeFirst = Self.background(a) && !Self.background(b)
        kept = removeFirst ? b : a
        removed = removeFirst ? a : b
        let answer = LocalReview.words(kept)
        let detail = LocalReview.words(removed)
        guard Self.safe(draft, kept, removed, received) else {
            link = .protected
            local = false
            return
        }
        link = Self.relevance(answer: answer, detail: detail, received: received)
        let selfContained = answer.count >= 3 && !Self.preamble(answer) && !Self.background(kept)
        let effort = Self.background(removed)
        // A past location is secondary to a direct question of authorship,
        // never to a request about where or how the work was performed.
        let attribution = LocalReview.words(received).first == "qui" &&
            detail.joined(separator: " ").range(of: #"^(?:il|elle) a travaille (?:au bureau|a distance|sur place|sur le terrain|a domicile)$"#,
                                                options: .regularExpression) != nil
        local = selfContained && ((link == .independent && effort) || (link == .answered && (effort || attribution)))
    }

    var eligibleForJudge: Bool {
        (link == .independent || link == .answered || link == .unresolved) && !Self.preamble(LocalReview.words(kept))
    }

    private static func safe(_ draft: String, _ kept: String, _ removed: String, _ received: String) -> Bool {
        guard [draft, received].allSatisfy(ReviewGuard.eligibleInput),
              !ReviewGuard.requestsHelp(draft), !LocalReview.chosenConfidence(LocalReview.normalized(draft)),
              DraftAttribution.authoredParts(draft) == nil, !ExplicitProtection.ambiguousChoice(draft),
              ExplicitProtection.limit(removed) == nil, !preamble(LocalReview.words(kept)),
              ExplicitProtection.pressure(draft) == nil, !draft.contains(where: { "?!«»\"…;:".contains($0) }),
              ReviewGuard.safeRewrite(kept, draft: draft),
              ReviewGuard.privateOutput(kept, draft: draft, sources: [received]),
              ReviewGuard.changesMeaningfulWords(kept, draft: draft) else { return false }
        let content = " " + LocalReview.words(removed).joined(separator: " ") + " "
        let protected = [
            "mais", "sauf", "si", "malgre", "quand", "condition", "uniquement", "seulement", "jusqu", "avant",
            "apres", "sinon", "tant que", "a moins", "pourvu", "sous reserve", "ne", "n", "aucun", "plus", "rien",
            "refuse", "accord", "accepte", "consens", "limite", "arrete", "besoin", "aide", "soutien", "urgence",
            "pardon", "excuse", "responsable", "faute", "desole", "desolee", "risque", "danger", "dois", "faut",
            "peut etre", "en fait", "finalement", "plutot", "change d avis", "je veux", "je souhaite", "je prefere",
            "je tiens", "promets", "demain", "ce soir", "aujourd hui", "lundi", "mardi", "mercredi", "jeudi",
            "vendredi", "samedi", "dimanche", "rendez vous", "a partir", "au plus tard", "avec moi", "j aimerais",
        ]
        return !protected.contains { content.contains(" " + $0 + " ") } && !removed.contains(where: \.isNumber)
    }

    private static func preamble(_ words: [String]) -> Bool {
        let s = " " + words.joined(separator: " ") + " "
        let cues = ["te dire", "vous dire", "confier", "avouer", "c est ce", "combien", "revele", "voici", "expliquer",
                    "ca m a", "cela", "ceci", "ca me", "c etait", "je pense que", "ta question", "votre question", "une confidence", "une raison", "la raison"]
        return cues.contains { s.contains(" " + $0 + " ") }
    }

    // A closed role for drafting or checking effort. Unknown predicates never
    // grant permission to cut a clause, even if a content word matches.
    private static func background(_ text: String) -> Bool {
        let s = LocalReview.words(text).joined(separator: " ")
        let subject = #"^j(?:e l ai| ai) "#
        let effort = #"(?:relu|relue|refait|reecrit|reecrite|recommence|retape|corrige|reformule|verifie|consulte|regarde)"#
        let object = #"(?: (?:ce|mon|ton|le|la|ma|mes|les) (?:message|texte|brouillon|reponse|mail|agenda|planning|calendrier|horaires|disponibilites))?"#
        let repeatCount = #" (?:en boucle|a plusieurs reprises|(?:plusieurs|deux|trois|quatre|cinq|six|dix) fois)"#
        let aside = #"(?: pendant ma pause| dans le train| toute la soiree| de suite| de suite dans le train)?$"#
        return s.range(of: subject + effort + object + repeatCount + aside, options: .regularExpression) != nil
    }

    private static func terms(_ tokens: [String]) -> Set<String> {
        let grammar: Set<String> = [
            "est", "ce", "que", "les", "des", "une", "qui", "vous", "ton", "mon", "votre", "notre",
            "bien", "peux", "pourrais", "pourras", "elle", "ils", "fait", "cette", "pour", "dans", "sur", "avec",
        ]
        return Set(tokens.filter { $0.count >= 3 && !grammar.contains($0) }.map { String($0.prefix(5)) })
    }

    private static func attribution(_ request: [String], _ answer: [String]) -> Link {
        guard answer.count > 4, answer[2] == "a", request.count > 3, request[1] == "a",
              ["ma", "mon", "notre"].contains(answer[0]),
              request.dropFirst(3).elementsEqual(answer.dropFirst(4)) else { return .unresolved }
        let creation = ["prepare", "realise", "fait", "redige", "concu"]
        return request[2] == answer[3] || (request[2] == "fait" && creation.contains(answer[3])) ? .answered : .unresolved
    }

    private static func relevance(answer: [String], detail: [String], received: String) -> Link {
        if received.isEmpty { return .independent }
        let last = Turn(speaker: .other, text: received)
        guard ReceivedPrompt.direct(last) != nil,
              received.filter({ $0 == "?" }).count == 1 else { return .insufficient }
        let request = LocalReview.words(received)
        let extra = terms(detail)
        let query = terms(request)
        let multi: Set<String> = ["et", "ou", "ni", "aussi", "egalement", "pourquoi", "comment", "combien", "details"]
        if !multi.isDisjoint(with: request) || !extra.isDisjoint(with: query) { return .requested }
        if query.isEmpty || !query.isSubset(of: terms(answer)) { return .unresolved }
        let relative = ["mon", "ma", "mes", "ton", "ta", "tes", "moi", "toi", "me", "te", "nous", "vous", "notre", "votre"]
        if !Set(relative).isDisjoint(with: request) { return .unresolved }
        if request.first == "qui" { return attribution(request, answer) }
        // For a yes/no question, verify speaker and tense rather than a bag of stems.
        let forms = [("tu as ", "j ai "), ("tu peux ", "je peux "), ("tu viens ", "je viens "),
                     ("tu pourras ", "je pourrai "), ("tu seras ", "je serai "), ("tu es ", "je suis ")]
        let asked = request.joined(separator: " ")
        guard let (prompt, response) = forms.first(where: { asked.hasPrefix($0.0) }) else { return .unresolved }
        return answer.joined(separator: " ") == response + asked.dropFirst(prompt.count) ? .answered : .unresolved
    }
}
