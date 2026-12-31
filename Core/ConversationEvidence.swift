import Foundation

// Only confirmed turns participate. Evidence lives for one manual review.
// Tips are fixed and any rewrite comes exclusively from the current draft.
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
    case changed = "Changement d’avis"
    case requested = "Précision demandée"
    case repeatRequest = "Répétition demandée"

    static func handles(_ advice: Advice) -> Bool {
        advice.topic == .conversation || advice.topic == .clarification
    }

    // A generated tip alone could lobby for one answer, even with no rewrite.
    static func hasExplicitChoice(_ draft: String) -> Bool {
        guard draft.lowercased().contains("oui") else { return false }
        let words = " " + LocalReview.words(draft).joined(separator: " ") + " "
        return [" oui ou non ", " non ou oui ", " oui non ", " non oui "].contains(where: words.contains)
    }

    private func result(_ base: Advice, _ tip: String, action: Advice.Action = .review) -> Advice {
        let clarify = [.choice, .pace, .discretion, .personal].contains(self)
        return Advice(exposure: base.exposure, signal: rawValue, explanation: tip, rewrite: "", action: action,
                      topic: clarify ? .clarification : .conversation, origin: base.origin)
    }

    static func review(_ base: Advice, draft: String, turns: [Turn], intention: Intention) -> Advice? {
        guard (1 ... 6).contains(turns.count), draft.count <= 2000,
              turns.allSatisfy({ (1 ... 1000).contains($0.text.count) && ReviewGuard.eligibleInput($0.text) }),
              ReviewGuard.eligibleInput(draft), DraftAttribution.authoredParts(draft) == nil,
              !ReceivedPrompt.ambiguous(draft) else { return nil }
        let text = LocalReview.words(draft).joined(separator: " ")
        let exchange = relevantTurns(turns)
        let question = ReceivedPrompt.isQuestion(draft)
        if refusalIsExplicit(text), !question {
            if base.action == .keep, base.topic != .noSignal { return base }
            return refusal.result(base, "Tu peux maintenir ton refus sans te justifier.", action: .keep)
        }
        if let declaration = Turn(speaker: .me, text: draft).statement(by: .me),
           let decision = consent(base, text: declaration, turns: turns) { return decision }
        guard !LocalReview.chosenConfidence(LocalReview.normalized(draft)),
              !ReceivedPrompt.invites(draft, from: turns.last) else { return nil }
        if exchange.count < turns.count, ReceivedPrompt.invites(draft, from: exchange.last) {
            if base.action == .pause && base.topic != .repeatedTurn { return base }
            return requested.result(base, "On t’invite à en parler. Garde les détails que tu souhaites partager.", action: .keep)
        }
        if let request = response(base, draft: draft, turns: exchange, intention: intention) { return request }
        if let decision = followUp(base, question: question, text: text, turns: turns, exchange: exchange) { return decision }
        guard !question, intention != .feeling, intention != .boundary else { return nil }
        return disclosure(base, text: text, turns: turns)
    }

    // A separate thank-you need not erase a request. Never skip a new
    // topic, a question, a correction or a line from the writer.
    private static func relevantTurns(_ turns: [Turn]) -> ArraySlice<Turn> {
        var remaining = turns[...]
        while let last = remaining.last?.statement(by: .other), ["merci", "merci beaucoup"].contains(last) {
            remaining = remaining.dropLast()
        }
        return remaining
    }

    static func protectsResponse(_ draft: String, from candidate: String, turns: [Turn]) -> Bool {
        guard !turns.isEmpty else { return false }
        let exchange = relevantTurns(turns)
        if ReceivedPrompt.invites(draft, from: exchange.last) { return true }
        let request = repeatRequest(draft, in: exchange)
        if request == .shorten {
            return !isShorter(candidate, than: draft)
        }
        return request == .repeatText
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
        guard let index = turns.lastIndex(where: { $0.speaker == .me }),
              let prior = turns[index].statement(by: .me), refusalIsExplicit(prior) else { return nil }
        let replies = turns.suffix(from: index + 1)
        let unspecified = ["non", "non merci", "stop", "je refuse", "je ne veux pas", "je veux pas",
                           "je ne consens pas", "je ne suis pas d accord"]
        let couldBeMeeting = prior.contains(" venir") || unspecified.contains(prior)
        // A different topic, another refusal or an uncertain line breaks the chain.
        guard repliesArePressure(replies, meeting: couldBeMeeting) else { return nil }
        if revisedChoice(text, after: prior) {
            return changed.result(base, "Tu exprimes ton choix actuel. Tu peux le dire avec tes mots.", action: .keep)
        }
        let concessions = ["bon d accord", "bon ok", "d accord si tu veux", "si tu veux", "bon si tu veux",
                           "d accord si tu insistes", "bon comme tu veux", "ok si tu insistes", "bon je viens"]
        guard concessions.contains(text), !replies.isEmpty, couldBeMeeting || text != "bon je viens" else { return nil }
        return choice.result(base, "Souhaites-tu maintenir ta limite ou as-tu changé d’avis ?")
    }

    private static func revisedChoice(_ text: String, after prior: String) -> Bool {
        // Inability to do something does not tell us whether it was wanted.
        guard !prior.contains(" peux pas ") else { return false }
        let meeting = ["j ai change d avis je veux venir", "finalement je veux venir", "je veux venir finalement"]
        let talk = ["j ai change d avis je souhaite en parler", "j ai change d avis je veux en parler"]
        return (meeting.contains(text) && prior.hasSuffix(" venir")) || (talk.contains(text) && prior.hasSuffix(" en parler"))
    }

    private static func repliesArePressure(_ replies: ArraySlice<Turn>, meeting: Bool) -> Bool {
        let meetingPressure = ["allez viens", "tu dois venir"]
        let pressure = ["j insiste", "allez", "allez fais un effort", "fais un effort",
                        "tu n as pas le choix", "tu vas bien faire ca pour moi"]
        return replies.allSatisfy { turn in
            guard let reply = turn.statement(by: .other) else { return false }
            if reply == "viens" { return meeting && replies.count > 1 }
            return pressure.contains(reply) || (meeting && meetingPressure.contains(reply))
        }
    }

    private static func followUp(_ base: Advice, question: Bool, text: String, turns: [Turn], exchange: ArraySlice<Turn>) -> Advice? {
        if base.topic == .repeatedTurn, hasDeadline(text) {
            return deadline.result(base, "Tu peux rappeler l’échéance si elle compte toujours.", action: .keep)
        }
        guard question, !text.isEmpty else { return nil }
        if let reply = exchange.last?.statement(by: .other) {
            let answer = ["je te le promets", "je te le confirme"].contains(reply)
                ? exchange.dropLast().last?.statement(by: .other) : reply
            if let answer, answered(text, by: answer) {
                return assurance.result(base, "Tu as déjà reçu une réponse à cette question. Qu’est-ce qui reste à éclaircir ?", action: .pause)
            }
            if let decision = pending(base, text: text, reply: reply, turns: exchange) { return decision }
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

    private static func pending(_ base: Advice, text: String, reply: String, turns: ArraySlice<Turn>) -> Advice? {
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

extension ConversationEvidence {
    private enum Request { case repeatText, reword, shorten }

    private static func repeatRequest(_ draft: String, in turns: ArraySlice<Turn>) -> Request? {
        guard let last = turns.last, ReceivedPrompt.isQuestion(last.text), let question = last.words(by: .other),
              let prior = turns.dropLast().last, prior.speaker == .me,
              LocalReview.normalized(prior.text) == LocalReview.normalized(draft) else { return nil }
        let openers = ["tu peux ", "peux tu ", "tu pourrais ", "pourrais tu ", "vous pouvez ", "pouvez vous ",
                       "vous pourriez ", "pourriez vous ", "est ce que tu peux ", "est ce que vous pouvez "]
        guard let lead = openers.first(where: question.hasPrefix) else { return nil }
        let task = String(question.dropFirst(lead.count))
        let courtesy = [" s il te plait", " s il vous plait", " stp", " svp"].first(where: task.hasSuffix) ?? ""
        return command(String(task.dropLast(courtesy.count)), draft: draft)
    }

    private static func command(_ task: String, draft: String) -> Request? {
        if ["me renvoyer ton message", "me renvoyer votre message"].contains(task) { return .repeatText }
        let verbs = ["repeter", "redire", "reformuler", "le dire autrement", "faire plus court"]
        guard let verb = verbs.first(where: { task == $0 || task.hasPrefix($0 + " ") }) else { return nil }
        let repeatText = ["repeter", "redire"].contains(verb)
        var object = String(task.dropFirst(verb.count)).trimmingCharacters(in: .whitespaces)
        if repeatText {
            if object.hasPrefix("mot pour mot ") { object.removeFirst("mot pour mot ".count) }
            else if object == "mot pour mot" { object = "" }
            else if object.hasSuffix(" mot pour mot") { object.removeLast(" mot pour mot".count) }
        }
        guard matches(object: object, draft: draft) else { return nil }
        if repeatText { return .repeatText }
        return verb == "faire plus court" ? .shorten : .reword
    }

    private static func matches(object: String, draft: String) -> Bool {
        let general = ["", "ta phrase", "votre phrase", "ton message", "votre message", "ca",
                       "ce que tu viens de dire", "ce que vous venez de dire"]
        if general.contains(object) { return true }
        let prompts = ["ta question", "la question", "votre question", "ce que tu viens de me demander",
                       "ce que vous venez de me demander"]
        if prompts.contains(object) { return ReceivedPrompt.isQuestion(draft) }
        guard !ReceivedPrompt.isQuestion(draft) else { return false }
        let subjects = ["ta proposition", "votre proposition", "la proposition"]
        if subjects.contains(object) { return true }
        // A topic complement must name an object actually present in this message.
        let heads = subjects.flatMap { subject in [" le ", " la ", " les "].map { subject + " pour" + $0 } }
        guard let head = heads.first(where: object.hasPrefix) else { return false }
        let noun = String(object.dropFirst(head.count))
        guard noun.count >= 3, noun.allSatisfy(\.isLetter), deliveryFirst(draft) != nil,
              let clause = draft.split(separator: ",").last else { return false }
        let words = LocalReview.words(String(clause))
        return words.count == 5 && object.hasSuffix(" pour " + words[2] + " " + words[3])
    }

    static func requestedForm(_ draft: String, turns: [Turn]) -> String? {
        guard !turns.isEmpty, let request = repeatRequest(draft, in: relevantTurns(turns)),
              request != .repeatText else { return nil }
        return directForm(draft, shorter: request == .shorten)
    }

    // Keep the complete proposition. Change only the interrogative marker,
    // or move one initial condition behind an intact delivery commitment.
    private static func directForm(_ draft: String, shorter: Bool) -> String? {
        guard !LocalReview.chosenConfidence(LocalReview.normalized(draft)), !ReceivedPrompt.ambiguous(draft),
              draft.count <= 420 else { return nil }
        let value = directQuestion(draft) ?? (shorter ? nil : deliveryFirst(draft))
        guard let value, ReviewGuard.safeRewrite(value, draft: draft) else { return nil }
        return value
    }

    private static func directQuestion(_ draft: String) -> String? {
        guard draft.last == "?", ReceivedPrompt.direct(Turn(speaker: .me, text: draft), by: .me) != nil,
              !ReceivedPrompt.isQuestion(String(draft.dropLast())) else { return nil }
        let text = LocalReview.normalized(draft)
        let markers = ["est-ce que ", "est-ce qu’"]
        guard let marker = markers.first(where: text.hasPrefix) else { return nil }
        let clause = String(draft.dropFirst(marker.count))
        let words = LocalReview.words(clause)
        guard words.count >= 3, let actor = words.first, ["je", "tu", "nous", "vous", "on", "il", "elle", "ils", "elles"].contains(actor),
              let start = clause.first, start.isLetter, !clause.contains("!") else { return nil }
        return start.uppercased() + clause.dropFirst()
    }

    // Moving a third-person pronoun may attach it to the object of the main clause.
    static func movableCondition(_ condition: String) -> Bool {
        let words = LocalReview.words(condition)
        guard let first = words.first, !["il", "elle", "ils", "elles", "on", "ce", "ca"].contains(first) else { return false }
        let actor = #"^(?:tu|vous|(?:le|la|les) \p{L}+|\p{Lu}\p{L}+) "#
        let approval = #"(?:confirm|valid|approuv|accept|autoris|sign)(?:e|es|ent|ez)"#
        let object = #"(?: (?:le|la|les|un|une|des) (?:\d+ )?\p{L}+)?$"#
        return condition.range(of: actor + approval + object, options: .regularExpression) != nil
    }

    private static func deliveryFirst(_ draft: String) -> String? {
        guard draft.hasPrefix("Si "), draft.hasSuffix("."),
              draft.allSatisfy({ $0.isLetter || $0.isNumber || " ,.’'-".contains($0) }) else { return nil }
        let parts = String(draft.dropFirst(3).dropLast()).components(separatedBy: ", ")
        guard parts.count == 2, !parts.contains(where: { $0.contains(",") || $0.contains(".") }),
              movableCondition(parts[0]) else { return nil }
        let lead = #"^je (?:livre|livrerai|transmets|transmettrai|rends|rendrai|presente|presenterai|depose|deposerai) "#
        let object = #"(?:(?:le|la|les|un|une|des) \p{L}+ )?"#
        let day = #"(?:lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche|demain)$"#
        guard LocalReview.words(parts[1]).joined(separator: " ").range(of: lead + object + day, options: .regularExpression) != nil,
              parts[1].hasPrefix("je ") else { return nil }
        return "J" + parts[1].dropFirst() + " si " + parts[0] + "."
    }

    private static func response(_ base: Advice, draft: String, turns: ArraySlice<Turn>, intention: Intention) -> Advice? {
        guard base.topic == .repeatedTurn, let request = repeatRequest(draft, in: turns) else { return nil }
        if request == .repeatText {
            return repeatRequest.result(base, "On te demande de répéter. Tu peux reprendre tes mots.", action: .keep)
        }
        let shorten = request == .shorten
        if ![.boundary, .feeling].contains(intention),
           let proposal = reword(draft, shorter: shorten) ?? directForm(draft, shorter: shorten) {
            return Advice(exposure: base.exposure, signal: "Reformulation demandée",
                          explanation: "Tu peux aller directement à l’essentiel en gardant tes précisions.",
                          rewrite: proposal, action: .rephrase, topic: .conversation, origin: base.origin)
        }
        return requested.result(base, "Quel point souhaites-tu préciser avec d’autres mots ?")
    }

    private static func reword(_ draft: String, shorter: Bool) -> String? {
        if let concise = LocalReview.concise(draft), RewriteRule.verifies(concise, draft: draft) { return concise }
        let form = RewriteRule.questionForms(draft)?.inverted ?? RewriteRule.conditionLast(draft)
        guard let form, RewriteRule.verifies(form, draft: draft), !shorter || isShorter(form, than: draft) else { return nil }
        return form
    }

    private static func isShorter(_ candidate: String, than draft: String) -> Bool {
        LocalReview.words(candidate).count < LocalReview.words(draft).count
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
