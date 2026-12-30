import Foundation

// Laboratory only. Try this additional rule only after the reference guard declined.
// No inference of equivalence from similarity or from the absence of a veto.
enum DetailCandidate {
    static func permitsProposal(_ candidate: String, draft: String, details: ReviewContext, turns: [Turn]) -> Bool {
        // Exactly two declarative sentences. The complete first one survives byte for byte.
        guard details.isEmpty, turns.count <= 1, (1 ... 600).contains(draft.count),
              candidate.last == ".", draft.utf8.starts(with: (candidate + " ").utf8),
              draft.range(of: #"^\p{L}[\p{L}0-9’', -]+\. \p{L}[\p{L}’' -]+\.\z"#, options: .regularExpression) != nil,
              eligible(candidate, draft: draft, turns: turns) else { return false }

        let kept = LocalReview.normalized(String(candidate.dropLast()))
        let removed = LocalReview.normalized(String(draft.dropFirst(candidate.count + 1).dropLast()))
        guard let turn = turns.last else { return standalone(kept) && personalEffort(removed) }

        // A single direct question from the other person. Reject requests for
        // explanations, compound questions and even plausible but unverified replies.
        guard let question = ReceivedPrompt.direct(turn),
              turn.text.range(of: #"^\p{L}[\p{L}0-9’' -]+\p{Zs}?\?\z"#, options: .regularExpression) != nil else { return false }
        if question.hasPrefix("qui ") {
            return creditsAuthor(kept, question: question, detail: removed)
        }
        let forms = ["tu peux ": "je peux ", "tu pourras ": "je pourrai ", "tu viens ": "je viens "]
        guard let (ask, reply) = forms.first(where: { question.hasPrefix($0.key) }) else { return false }
        return attendance(kept) && kept == reply + question.dropFirst(ask.count) && personalEffort(removed)
    }

    private static func eligible(_ candidate: String, draft: String, turns: [Turn]) -> Bool {
        let sources = turns.map(\.text)
        return sources.allSatisfy { $0.count <= 1000 && ReviewGuard.eligibleInput($0) }
            && ReviewGuard.eligibleInput(draft)
            && ReviewGuard.privateOutput(candidate, draft: draft, sources: sources)
            && ReviewGuard.changesMeaningfulWords(candidate, draft: draft)
            && ReviewGuard.safeRewrite(candidate, draft: draft)
            && !ReviewGuard.requestsHelp(draft)
            && DraftAttribution.authoredParts(draft) == nil
            && !ReceivedPrompt.ambiguous(draft)
            && !ReceivedPrompt.invites(draft, from: turns.last)
            && !ExplicitProtection.ambiguousChoice(draft)
            && ExplicitProtection.pressure(draft) == nil
            && ExplicitProtection.limit(draft) == nil
            && !LocalReview.chosenConfidence(LocalReview.normalized(draft))
    }

    // Require a complete speech act. A promise to explain, an introduction
    // to a confidence or thanks for a question may depend on the next sentence.
    private static func standalone(_ kept: String) -> Bool {
        let thanks = #"merci pour (?:le café|le repas|le dîner|la soirée|ton aide|votre aide|ton soutien|votre soutien)"#
        let help = #"je (?:peux|pourrai) (?:t’|vous )aider(?: à (?:ranger|porter|préparer) (?:le|la|les) \p{L}+)?"#
        let send = #"je (?:te transmets|vous transmets|t’envoie|vous envoie) (?:le|la) (?:relevé|rapport|document|dossier|fiche|note|facture)"#
        let author = #"(?: que (?:le|la|notre|mon|ma) \p{L}+ a (?:établi|rédigé|préparé|signé|validé)e?)?"#
        return attendance(kept) || [thanks, help, send + author].contains {
            kept.range(of: "^" + $0 + "$", options: .regularExpression) != nil
        }
    }

    // Only a question about attendance can be answered by changing the person.
    private static func attendance(_ kept: String) -> Bool {
        let action = #"^je (?:(?:peux|pourrai) (?:venir|participer)|viens)"#
        let event = #"(?: (?:au|à la|aux) \p{L}+(?: (?:de|du|des) \p{L}+)?)?"#
        let day = #"(?: (?:lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche|demain))?$"#
        return kept.range(of: action + event + day, options: .regularExpression) != nil
    }

    // D07. A separate account of drafting or repeated calendar checks. Match
    // the entire detail, never a clause that might introduce a condition or reason.
    private static func personalEffort(_ detail: String) -> Bool {
        let repeated = #"(?: en boucle| (?:plusieurs|deux|trois|quatre|cinq|six|dix) fois)"#
        let moment = #"(?: pendant ma pause| dans le train| toute la soirée)?"#
        let writing = #"(?:je l’ai (?:relu|relue|réécrit|réécrite)|j’ai (?:relu|refait|réécrit) (?:ce|mon|le) (?:message|brouillon|mail))"#
        let planning = #"j’ai (?:consulté|vérifié) mon (?:agenda|calendrier|planning)"#
        return detail.range(of: "^(?:" + writing + "|" + planning + ")" + repeated + moment + "$", options: .regularExpression) != nil
    }

    // A question about authorship alone. Preserve the complete object asked
    // about and the named contributor. Only an adjunct about work location may go.
    private static func creditsAuthor(_ kept: String, question: String, detail: String) -> Bool {
        let ask = question.split(separator: " ")
        let reply = kept.split(separator: " ")
        let work = ["fait", "réalisé", "préparé", "conçu", "rédigé", "écrit"]
        guard ask.count >= 5, ask.starts(with: ["qui", "a"]), reply.count == ask.count + 1,
              reply[2] == "a", work.contains(String(reply[3])),
              ask[2] == "fait" || ask[2] == reply[3],
              question.range(of: #"^qui a \p{L}+ (?:le|la|les) \p{L}+(?: (?:de|du|des) \p{L}+)?$"#, options: .regularExpression) != nil,
              ask.dropFirst(3).elementsEqual(reply.dropFirst(4)),
              let actor = ["mon": "il", "ma": "elle"][String(reply[0])] else { return false }
        let locations = ["au bureau", "à distance", "sur place", "sur le terrain", "à domicile"]
        return locations.contains { detail == actor + " a travaillé " + $0 }
    }
}
