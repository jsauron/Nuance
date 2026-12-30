import Foundation

// Only confirmed turns participate. Evidence lives for one manual review.
// The output is a fixed observation or question, never text from a turn.
enum ConversationEvidence: String {
    case refusal = "Refus explicite"
    case choice = "Accord à clarifier"
    case pace = "Rythme à préciser"
    case personal = "Détails personnels cumulés"
    case discretion = "Réserve exprimée"
    case assurance = "Réponse déjà donnée"
    case promised = "Retour annoncé"
    case reminder = "Question déjà posée"
    case deadline = "Échéance à préserver"

    static func handles(_ advice: Advice) -> Bool {
        advice.rewrite.isEmpty && (advice.topic == .conversation || advice.topic == .clarification)
    }

    private func result(_ base: Advice, _ tip: String, action: Advice.Action = .review) -> Advice {
        let clarify = [.choice, .pace, .discretion, .personal].contains(self)
        return Advice(exposure: base.exposure, signal: rawValue, explanation: tip, rewrite: "", action: action,
                      topic: clarify ? .clarification : .conversation, origin: base.origin)
    }

    static func review(_ base: Advice, draft: String, turns: [Turn], intention: Intention) -> Advice? {
        guard (1 ... 6).contains(turns.count), draft.count <= 2000,
              ReviewGuard.eligibleInput(draft), DraftAttribution.authoredParts(draft) == nil,
              !ReceivedPrompt.ambiguous(draft) else { return nil }
        let text = LocalReview.words(draft).joined(separator: " ")
        let last = turns.last
        let question = ReceivedPrompt.isQuestion(draft)
        if refusalIsExplicit(text), !question {
            if base.action == .keep, base.topic != .noSignal { return base }
            return refusal.result(base, "Tu peux maintenir ton refus sans te justifier.", action: .keep)
        }
        if !question, let decision = consent(base, text: text, turns: turns) { return decision }
        guard !LocalReview.chosenConfidence(LocalReview.normalized(draft)),
              !ReceivedPrompt.invites(draft, from: last) else { return nil }
        if let decision = followUp(base, question: question, text: text, turns: turns) { return decision }
        guard !question, intention != .feeling, intention != .boundary else { return nil }
        return disclosure(base, text: text, turns: turns)
    }

    private static func refusalIsExplicit(_ text: String) -> Bool {
        let short = ["non", "non merci", "stop", "je refuse", "je ne consens pas", "je ne suis pas d accord",
                     "je ne veux pas", "je veux pas", "ne me contacte plus", "laisse moi tranquille"]
        if short.contains(text) { return true }
        let clause = text.hasPrefix("non ") ? String(text.dropFirst(4)) : text
        let opening = #"^(?:je refuse de|je (?:ne )?(?:veux|peux|souhaite) pas|je prefere ne pas) "#
        let action = #"(?:venir|sortir|rester|accepter|continuer|en parler|te (?:voir|revoir)|faire ca)(?: ce soir| demain)?$"#
        return short.contains(clause) || clause.range(of: opening + action, options: .regularExpression) != nil
    }

    private static func consent(_ base: Advice, text: String, turns: [Turn]) -> Advice? {
        let concessions = ["bon d accord", "bon ok", "d accord si tu veux", "si tu veux", "bon si tu veux",
                           "d accord si tu insistes", "bon comme tu veux", "ok si tu insistes", "bon je viens"]
        guard concessions.contains(text),
              let prior = turns.dropLast().last?.statement(by: .me), refusalIsExplicit(prior),
              let reply = turns.last?.statement(by: .other) else { return nil }
        let pressure = ["j insiste", "allez", "allez fais un effort", "fais un effort", "allez viens",
                        "tu dois venir", "tu n as pas le choix", "tu vas bien faire ca pour moi"]
        guard pressure.contains(reply) else { return nil }
        return choice.result(base, "Souhaites-tu maintenir ta limite ou as-tu changé d’avis ?")
    }

    private static func followUp(_ base: Advice, question: Bool, text: String, turns: [Turn]) -> Advice? {
        if base.topic == .repeatedTurn, hasDeadline(text) {
            return deadline.result(base, "Tu peux rappeler l’échéance si elle compte toujours.", action: .keep)
        }
        guard question, !text.isEmpty else { return nil }
        if let reply = turns.last?.statement(by: .other) {
            if answered(text, by: reply) {
                return assurance.result(base, "Tu as déjà reçu une réponse à cette question. Qu’est-ce qui reste à éclaircir ?", action: .pause)
            }
            if let decision = pending(base, text: text, reply: reply, turns: turns) { return decision }
        }
        guard let last = turns.last, ReceivedPrompt.isQuestion(last.text),
              last.words(by: .me) == text, !hasDeadline(text),
              isReminder(text) else { return nil }
        return reminder.result(base, "Tu as déjà posé cette question dans l’extrait. Tu peux attendre si rien n’a changé.", action: .pause)
    }

    private static func answered(_ question: String, by reply: String) -> Bool {
        let concern = ["tu m en veux", "tu m en veux pas", "tu ne m en veux pas"]
        let confirmations = ["je ne t en veux pas", "non je ne t en veux pas", "je t en veux pas", "non je t en veux pas"]
        let stem = question.hasSuffix(" promis") ? String(question.dropLast(7)) : question
        if concern.contains(stem) { return confirmations.contains(reply) }
        guard ["tout va bien entre nous", "tu es sur que tout va bien entre nous",
               "tu es sure que tout va bien entre nous"].contains(stem) else { return false }
        return ["oui tout va bien entre nous", "tout va bien entre nous"].contains(reply)
    }

    private static func isReminder(_ text: String) -> Bool {
        ["tu me confirmes", "tu peux confirmer", "tu peux me confirmer", "tu me redis", "tu as des nouvelles",
         "tu as pu regarder", "tu viens", "tu viens ce soir", "tu m en veux", "tout va bien entre nous"].contains(text)
    }

    private static let deadlinePhrase = #"avant (?:demain|ce soir|midi|minuit|\d{1,2} ?h(?: ?\d{2})?)"#

    private static func hasDeadline(_ text: String) -> Bool {
        let explicit = #"\b(?:"# + deadlinePhrase + #"|au plus tard|date limite|echeance|delai expire)$"#
        return text.range(of: explicit, options: .regularExpression) != nil
    }

    private static func pending(_ base: Advice, text: String, reply: String, turns: [Turn]) -> Advice? {
        guard let prior = turns.dropLast().last, ReceivedPrompt.isQuestion(prior.text),
              let request = prior.words(by: .me), isReminder(request),
              text == request || text.hasPrefix(request + " avant ") else { return nil }
        let promise = #"^je (?:te (?:confirme|confirmerai|redis|reponds|repondrai)|reviens vers toi)"#
        let timing = #"(?: demain| ce soir| plus tard| dans la journee| a \d{1,2} ?h(?: ?\d{2})?)$"#
        guard reply.range(of: promise + timing, options: .regularExpression) != nil else { return nil }
        let suffix = String(text.dropFirst(request.count))
        if suffix.range(of: "^ " + deadlinePhrase + "$", options: .regularExpression) != nil {
            return deadline.result(base, "Garde l’échéance qui précise quand tu as besoin d’une réponse.", action: .keep)
        }
        guard text == request else { return nil }
        // The excerpt has no reliable timestamps. A promise alone cannot establish a delay.
        return promised.result(base, "Une réponse est annoncée. As-tu besoin de relancer maintenant ?")
    }

    private static func disclosure(_ base: Advice, text: String, turns: [Turn]) -> Advice? {
        let previous = turns.last { $0.speaker == .me }?.statement(by: .me)
        if let previous, projectsBeyondPace(text, previous) {
            return pace.result(base, "Ce projet à deux correspond-il au rythme que tu souhaites aujourd’hui ?")
        }
        if let previous, disclosesFinances(text, previous) {
            return discretion.result(base, "Souhaites-tu toujours garder ces détails financiers pour toi ?")
        }
        guard text.hasPrefix("voici "), let topic = privateTopic(text) else { return nil }
        let earlier = Set(turns.compactMap { $0.statement(by: .me) }.compactMap(privateTopic))
        guard earlier.count >= 2, !earlier.contains(topic) else { return nil }
        return personal.result(base, "Après ces confidences, souhaites-tu partager ce détail maintenant ?")
    }

    private static func projectsBeyondPace(_ text: String, _ prior: String) -> Bool {
        let pacing = ["je veux prendre mon temps", "je prefere prendre mon temps", "je veux y aller doucement", "je prefere y aller doucement",
                      "je prefere qu on prenne notre temps", "je ne veux pas aller trop vite"]
        guard pacing.contains(prior) else { return false }
        let proposal = #"^(?:j ai commence a (?:chercher|regarder)|(?:j ai|je) (?:cherche|regarde)) "#
        let plan = #"(?:un appartement|des appartements|une maison|des maisons|un logement) pour nous (?:deux|2)$"#
        return text.range(of: proposal + plan, options: .regularExpression) != nil
    }

    private static func disclosesFinances(_ text: String, _ prior: String) -> Bool {
        let reserve = #"^je (?:veux|souhaite|prefere) garder (?:mes finances|mes difficultes financieres) (?:privees|pour moi)$"#
        guard prior.range(of: reserve, options: .regularExpression) != nil else { return false }
        let amount = #"^(?:il me reste|mon salaire est de|je gagne|j ai) (?:exactement )?\d+"#
        let detail = #"(?: euros?|(?: euros?)? sur mon compte(?: et je suis a decouvert sur l autre)?)$"#
        return text.range(of: amount + detail, options: .regularExpression) != nil
    }

    private static func privateTopic(_ text: String) -> String? {
        let lead = ["voici ", "je t ai confie ", "je t ai parle de ", "je t ai raconte ", "je te confie ", "je te parle de "]
        guard let intro = lead.first(where: text.hasPrefix) else { return nil }
        let subject = String(text.dropFirst(intro.count))
        let topics = ["mon diagnostic", "mes resultats medicaux", "ma rupture", "mon salaire",
                      "mes dettes", "mon adresse", "ma situation financiere"]
        return topics.first { subject == $0 }
    }
}

private extension Turn {
    func words(by author: Speaker) -> String? {
        guard let line = ReceivedPrompt.direct(self, by: author) else { return nil }
        return LocalReview.words(line).joined(separator: " ")
    }

    func statement(by author: Speaker) -> String? {
        ReceivedPrompt.isQuestion(text) ? nil : words(by: author)
    }
}
