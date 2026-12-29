import Foundation

// Manual review only. Match the entire free note as one writing goal and the
// entire draft as a compatible statement. Neither becomes a turn or a proposal.
enum SituationFocus: String {
    case schedule = "Organisation à préciser"
    case waiting = "Attente à préciser"
    case explanation = "Explication choisie"
    case support = "Soutien souhaité"

    static func handles(_ advice: Advice) -> Bool {
        advice.rewrite.isEmpty && advice.source.hasPrefix("Règles locales") && Self(rawValue: advice.signal) != nil
    }

    static func review(_ base: Advice, draft: String, details: ReviewContext) -> Advice? {
        guard details.intention == .unspecified, !details.situation.isEmpty,
              base.signal == "Aucun indice évident", base.rewrite.isEmpty,
              base.counsel.hasPrefix("Conserver · "), base.source.hasPrefix("Règles locales"),
              let goal = goal(in: details.situation), let text = statement(draft),
              !ReviewGuard.requestsHelp(draft), !LocalReview.chosenConfidence(text),
              let focus = decision(goal, text: text) else { return nil }
        return Advice(exposure: base.exposure, signal: focus.rawValue, counsel: focus.tip,
                      rewrite: "", source: base.source)
    }

    private var tip: String {
        switch self {
        case .schedule: return "En plus de confirmer, veux-tu raconter ce que tu as changé dans ton emploi du temps ?"
        case .waiting: return "En plus de confirmer, veux-tu dire combien de temps tu as attendu ?"
        case .explanation: return "Conserver · Garde cette précision si elle aide à faire comprendre ce que tu as fait."
        case .support: return "Qu’est-ce qui t’aiderait en ce moment ? Tu peux le demander en gardant tes mots."
        }
    }

    // Preserve sentence boundaries and question marks. Never join separated
    // words across labels, quotes, punctuation or an unassigned second line.
    private static func statement(_ input: String) -> String? {
        guard input.utf8.count <= 512, !input.contains(where: \.isNewline),
              ReviewGuard.eligibleInput(input), DraftAttribution.authoredParts(input) == nil else { return nil }
        let folded = LocalReview.normalized(input).folding(options: .diacriticInsensitive, locale: Locale(identifier: "fr_FR"))
        var text = folded.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        if text.last == "." { text.removeLast() }
        return text
    }

    private enum Goal { case confirmOnly, explainSchedule, explainWait, askForSupport }

    private static func goal(in note: String) -> Goal? {
        guard var body = statement(note) else { return nil }
        let openings = ["je veux ", "je voudrais ", "je souhaite ", "je prefere ", "j’aimerais ",
                        "mon objectif est de ", "mon but est de "]
        if let opening = openings.first(where: body.hasPrefix) { body.removeFirst(opening.count) }
        let only = #"(?:juste|seulement|uniquement|simplement)"#
        let confirm = #"(?:lui |leur )?confirmer (?:le rendez[- ]vous|notre rendez[- ]vous|le rdv|ma presence|ma venue)"#
        if body.range(of: "^(?:" + only + " " + confirm + "|" + confirm + " " + only + ")$", options: .regularExpression) != nil {
            return .confirmOnly
        }
        let explain = #"^(?:lui |leur )?(?:expliquer|raconter) "#
        let changes = #"(?:mon organisation|comment je me suis organisee?|ce que j’ai change)$"#
        if body.range(of: explain + changes, options: .regularExpression) != nil { return .explainSchedule }
        let wait = #"(?:mon attente|combien de temps j’ai attendu)$"#
        if body.range(of: explain + wait, options: .regularExpression) != nil { return .explainWait }
        let help = #"^(?:lui |leur )?demander (?:du soutien|de l’aide|son aide|son soutien|leur aide|leur soutien)$"#
        return body.range(of: help, options: .regularExpression) == nil ? nil : .askForSupport
    }

    private static func decision(_ goal: Goal, text: String) -> Self? {
        if goal == .askForSupport {
            let feeling = #"^je (?:suis|me sens) (?:tres |vraiment |un peu )?(?:seule?|triste|perdue?|epuisee?|angoissee?)"#
            let discomfort = #"^je (?:ne )?vais pas (?:tres )?bien"#
            let when = #"(?: en ce moment| aujourd’hui| ce soir)?$"#
            let pattern = "(?:" + feeling + "|" + discomfort + ")" + when
            return text.range(of: pattern, options: .regularExpression) == nil ? nil : .support
        }
        guard let detail = confirmationDetail(text) else { return nil }
        switch (goal, detail) {
        case (.confirmOnly, _): return detail
        case (.explainSchedule, .schedule), (.explainWait, .waiting): return .explanation
        default: return nil
        }
    }

    private static func confirmationDetail(_ text: String) -> Self? {
        let day = #"(?:demain|ce soir|lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche)"#
        let hour = #"(?:midi|(?:[01]?\d|2[0-3]) ?h(?: ?[0-5]\d)?)"#
        let time = #"(?: (?:pour )?"# + day + ")?(?: a " + hour + ")?"
        let confirm = #"je (?:te |vous )?confirme (?:ma presence|ma venue|(?:le|notre) (?:rendez[- ]vous|rdv))"#
        let meet = #"je (?:viens|viendrai|serai la)"#
        let first = "^(?:" + confirm + "|" + meet + ")" + time + #"(?:[.,] | et )j’ai "#
        guard let start = text.range(of: first, options: .regularExpression) else { return nil }
        let rest = String(text[start.upperBound...])
        let change = #"^(?:annule|decale|reporte|deplace) (?:mon (?:cours|diner)|ma (?:reunion|seance)|(?:toutes )?mes reunions)"#
        let reason = #"(?: pour (?:toi|vous|venir|etre la|te voir|vous voir))?$"#
        if rest.range(of: change + reason, options: .regularExpression) != nil { return .schedule }
        let wait = #"^attendu (?:ta|votre) (?:reponse|confirmation) (?:toute la (?:journee|soiree|nuit)|pendant des heures)$"#
        return rest.range(of: wait, options: .regularExpression) == nil ? nil : .waiting
    }
}
