import Foundation

// Local veto for a voluntary, single-turn review. Never trust the model's
// assessment of fidelity. Re-run this pure check on the original payload at tap.
enum RemoteFidelity {
    static func accepts(draft: String, received: String, rewrite: String) -> Bool {
        guard valid(draft, limit: 2000), valid(rewrite, limit: 2000),
              received.isEmpty || valid(received, limit: 1000),
              !ReceivedPrompt.ambiguous(rewrite),
              ReviewGuard.privateOutput(rewrite, draft: draft, sources: [received]),
              ReviewGuard.changesMeaningfulWords(rewrite, draft: draft),
              !protected(draft), !protected(rewrite),
              !ExplicitProtection.ambiguousChoice(draft), ExplicitProtection.pressure(draft) == nil,
              !ConversationEvidence.hasExplicitChoice(draft) else { return false }

        let turns = received.isEmpty ? [] : [Turn(speaker: .other, text: received)]
        guard !ConversationEvidence.protectsResponse(draft, from: rewrite, turns: turns),
              !asksForDetail(received), LocalReview.words(received) != LocalReview.words(rewrite) else { return false }

        if received.isEmpty, ReviewGuard.permitsProposal(rewrite, draft: draft, details: .init()) {
            return true
        }

        // Extra transformations are exact cuts. No fuzzy ratio, bag of words,
        // unanchored substitution or model-supplied substring suffices.
        let source = compact(draft)
        let target = compact(rewrite)
        let request = LocalReview.words(received).joined(separator: " ")
        if received.isEmpty, invitation(source, target) { return true }
        guard !ReceivedPrompt.ambiguous(source) else { return false }
        if removesAside(source, target, request) { return true }
        if received.isEmpty { return optionalAside(source, target) || draftingHistory(source, target) }
        return requestedAnswer(source, target, request)
    }

    private static func valid(_ value: String, limit: Int) -> Bool {
        guard value.utf8.count <= limit * 4, (1 ... limit).contains(value.count),
              value.contains(where: \.isLetter), !value.contains(where: \.isNewline),
              ReviewGuard.eligibleInput(value), DraftAttribution.authoredParts(value) == nil else { return false }
        return !value.unicodeScalars.contains {
            $0.properties.generalCategory == .control || $0.properties.isBidiControl
                || ($0.properties.generalCategory == .format && $0.value != 0x200D)
        }
    }

    private static func protected(_ value: String) -> Bool {
        let text = " " + LocalReview.words(value).joined(separator: " ") + " "
        let markers = [
            "je veux plus", "j hesite", "je doute", "je ne sais pas si", "je sais pas si",
            "je sais plus", "je ne sais plus", "je ne suis pas sure", "je ne suis pas sur",
            "pas encore decide", "arrive pas a me decider", "pas sur de vouloir", "pas sure de vouloir",
            "je vais regretter", "je vais le regretter", "je risque de regretter", "je vais m en vouloir",
            "m en mordre les doigts", "sur un coup de tete", "j ai besoin de soutien", "m aider",
            "aide moi", "urgence", "urgent", "danger", "viens me chercher", "appelle moi",
            "je tiens a te dire", "je tiens a vous dire", "je veux te raconter", "je veux vous raconter",
            "j ai envie de te raconter", "me tient a coeur", "je veux en parler", "je te fais confiance",
            "j ai envie de te dire", "je souhaite te confier", "je ne sais pas encore", "je sais pas encore",
            "reste avec moi", "rester un peu avec moi", "si tu insistes", "si vous insistez",
            "fais toi desirer", "fais le attendre", "fais la attendre", "joue la distance", "rends le jaloux",
            "rends la jalouse", "si tu m aimais", "si tu tenais a moi", "pour te rendre jaloux",
            "pour te rendre jalouse", "tu me le dois",
        ]
        return ReviewGuard.requestsHelp(value) || LocalReview.chosenConfidence(LocalReview.normalized(value))
            || markers.contains { text.contains(" " + $0 + " ") }
    }

    private static func asksForDetail(_ received: String) -> Bool {
        guard !received.isEmpty else { return false }
        let questions = received.filter { ReceivedPrompt.isQuestion(String($0)) }
        let request = " " + LocalReview.words(received).joined(separator: " ") + " "
        let markers = [
            "pourquoi", "quelle raison", "quels gestes", "methode", "comment", "explique", "expliquez",
            "raconte", "racontez", "precise", "precisez", "dis moi aussi", "et quel", "et quelle",
            "et quand", "et combien", "et si", "et aussi", "mais aussi", "en detail", "les raisons", "la cause", "le processus",
        ]
        return ReceivedPrompt.ambiguous(received) || questions.count > 1 || markers.contains { request.contains(" " + $0 + " ") }
    }

    // Keep accents, question marks, operators, decimals, case-independent
    // letters and emoji. Only the final full stop is optional on a retained clause.
    private static func compact(_ value: String) -> String {
        let text = LocalReview.normalized(value).split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return text.hasSuffix(".") && !text.hasSuffix("..") ? String(text.dropLast()) : text
    }
}

private extension RemoteFidelity {
    // Preserve the complete condition and invitation. A reported question
    // about how the invitation sounds can be removed as a single unit.
    static func invitation(_ source: String, _ target: String) -> Bool {
        let parts = source.components(separatedBy: "… ")
        guard parts.count == 2, !ReceivedPrompt.ambiguous(parts[0]),
              matches(parts[0], #", (?:enfin )?si (?:ça te dit|ça vous dit|tu veux|vous voulez)\z"#) else { return false }
        let audience = #"(?: à (?:[\p{L}’-]+ ){1,4}| )"#
        let aside = #"\Aj’ai (?:déjà )?demandé"# + audience
            + #"si (?:ça faisait|j’étais) trop (?:collante?|insistante?|lourde?)(?: de (?:te |vous |le )?proposer)?[!]?\z"#
        let simpler = parts[0].replacingOccurrences(of: #", enfin (?=si [^,]+$)"#, with: ", ", options: .regularExpression)
        return matches(parts[1], aside) && [parts[0], simpler].contains(target)
    }

    static func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }

    static func optionalAside(_ source: String, _ target: String) -> Bool {
        let preface = #"\A(?:je vais (?:sûrement |encore )?(?:vous faire perdre votre temps|te faire perdre ton temps) avec )?"#
            + #"mon (?:idée|avis|projet)(?: de débutante?)? sans (?:intérêt|valeur), mais "#
        let repeatApology = #"(?<=désolée\.|désolé\.|pardon\.) (?:j’aurais dû y penser, (?:vraiment )?j’aurais dû, )?"#
            + #"je m’en excuse (?:encore|mille fois)(?:\.|\z)"#
        let reproach = #" ou (?:tu t’es donné pour mission de m’éviter(?: à tout prix)?|tu m’évites|tu fais exprès de m’éviter) \?\z"#
        let reassurance = #"[.,] tu (?:ne )?me trouves pas (?:ridicule|pénible|lourde?)(?: hein)? \?\z"#
        let aside = #", (?:espèce de )?(?:fouine|idiote?|imbécile|abruti[e]?), (?=et |mais )"#
        let patterns = [
            (preface, ""), (repeatApology, ""), (reproach, " ?"), (reassurance, ""), (aside, " "),
            (#"\A(?:je suis|jsuis) (?:vraiment )?(?:nul(?:le)?|un incapable|une incapable), mais "#, ""),
            (#"[.,] je (?:ne )?suis pas (?:douée?|malin|maligne)\z"#, ""),
        ]
        return patterns.contains { pattern, replacement in
            let reduced = source.replacingOccurrences(of: pattern, with: replacement, options: .regularExpression)
            guard reduced != source else { return false }
            if reduced == target { return true }
            // Permit the optional pause after a dislocated verb in a question.
            guard pattern == reproach, reduced.hasPrefix("ça me manque ") else { return false }
            return "ça me manque, " + reduced.dropFirst("ça me manque ".count) == target
        }
    }

    // A count of edits to this very message is only optional next to a
    // complete invitation or expression of appreciation. Never drop an
    // incident count, an appointment, or a detail the other person requested.
    static func draftingHistory(_ source: String, _ target: String) -> Bool {
        let intent = #"\A(?:merci |j’ai (?:adoré|aimé|envie) |j’aimerais |ça me ferait plaisir |ça te dit |tu veux |on (?:se |pourrait ))"#
        guard matches(target, intent), LocalReview.words(target).count >= 3 else { return false }
        let repetition = #"(?:en boucle|(?:plusieurs|deux|trois|quatre|cinq|dix|vingt|[2-9]) fois)"#
        let object = #"(?:mon message|ma réponse|ce message|mon vocal)"#
        let effort = #"j’ai (?:déjà )?(?:relu|retapé|réécrit|recommencé|refait|effacé) (?:"# +
            object + " " + repetition + "|" + repetition + " " + object + ")"
        let patterns = [
            #"\A"# + effort + #"[.,!] (?:mais )?"#,
            #"(?:[.,]|(?<=[!?])) "# + effort + #"\z"#,
        ]
        return patterns.contains { pattern in
            source != target && source.replacingOccurrences(of: pattern, with: "", options: .regularExpression) == target
        }
    }

    // A short answer needs positive evidence of what the recipient asked
    // for. Absence of a word like "pourquoi" alone is never sufficient.
    static func requestedAnswer(_ source: String, _ target: String, _ request: String) -> Bool {
        if matches(request, #"\boui ou non (?:me |nous )?suffit\b"#) {
            return affirmative(source, target)
        }
        if matches(request, #"\b(?:juste|uniquement|seulement) (?:le |ton |votre )?(?:plafond|budget|maximum|montant)\b"#) {
            return ceiling(source, target)
        }
        if matches(request, #"\bon garde (?:le |la |les )?(?:depannage|details|explications) pour\b"#) {
            return status(source, target, request)
        }
        return false
    }

    private static func affirmative(_ source: String, _ target: String) -> Bool {
        let answer = #"\Aoui (?:ça me ferait plaisir de te (?:re)?voir|je suis partante?|avec plaisir)(?: [😊🙂🥰])?\z"#
        let clean = target.replacingOccurrences(of: "oui, ", with: "oui ")
        let draft = source.replacingOccurrences(of: "oui, ", with: "oui ")
        guard matches(clean, answer), draft.hasPrefix(clean + " ") else { return false }
        let aside = String(draft.dropFirst(clean.count + 1))
        let item = #"(?:ton (?:petit )?(?:mot|message|billet) est (?:sous|dans) (?:ma|mon) [\p{L}’-]+(?: de [\p{L}’-]+)?, )?"#
        let reading = #"je (?:le relis|relis ton message) (?:en boucle|souvent|dans le (?:métro|train|bus)|tous les soirs)"#
        return matches(aside, #"\A"# + item + reading + #"\z"#)
    }

    private static func ceiling(_ source: String, _ target: String) -> Bool {
        let parts = source.components(separatedBy: ", ")
        guard parts.count == 2, matches(parts[1], #"\Aau-delà je (?:tape|pioche) dans (?:mes économies|mon épargne|(?:les sous|l’argent) que je garde pour (?:le|la|les) [\p{L}’-]+)\z"#) else { return false }
        let cap = #"\d{1,5}(?:,\d{2})? (?:€|euros) (?:max|maximum|au maximum)\z"#
        let intro = #"\A(?:pour (?:le|la|les) (?:[\p{L}’-]+ ){1,5})?je peux (?:mettre|payer|donner) "#
        guard matches(parts[0], intro + cap) else { return false }
        let statement = target.replacingOccurrences(of: ", je peux ", with: " je peux ")
        return statement == parts[0] || target == parts[0].replacingOccurrences(of: intro, with: "", options: .regularExpression)
    }

    private static func status(_ source: String, _ target: String, _ request: String) -> Bool {
        let parts = source.components(separatedBy: ". ")
        guard parts.count == 2, target == parts[0],
              matches(target, #"\A(?:le|la|les) [\p{L}’-]+ (?:est|sont) (?:revenu(?:e?s?)?|rétabli(?:e?s?)?|réparé(?:e?s?)?)(?: [\p{L}’-]+){0,4}\z"#),
              request.contains(LocalReview.words(target).joined(separator: " ")) else { return false }
        // Only remove one completed technical explanation. No new commitment,
        // obligation, refusal or arbitrary second sentence may be suppressed.
        let issue = #"\A(?:une?|le|la) [\p{L}’-]+ était mal (?:enfoncé|branché|fixé|installé)e?(?: (?:derrière|sous|sur|dans) (?:le|la) [\p{L}’-]+)?, "#
        let resolution = #"on l’a (?:remis|rebranché|fixé)e?(?: en place)?\z"#
        return matches(parts[1], issue + resolution)
    }
}

// Compare entire sentences, not the presence of a few shared words. Only
// one independently removable unit is allowed. Verbatim survivors preserve
// punctuation, associated facts, voice, terms of consent and relative order.
private extension RemoteFidelity {
    static func removesAside(_ source: String, _ target: String, _ request: String) -> Bool {
        if !request.isEmpty { return preparation(source, target, request) }
        let pieces = source.components(separatedBy: ". ")
        guard (2 ... 8).contains(pieces.count), !pieces.contains("") else { return false }
        for index in pieces.indices {
            var remainder = pieces
            let removed = remainder.remove(at: index)
            guard remainder.joined(separator: ". ") == target else { continue }
            let before = index == 0 ? "" : pieces[index - 1]
            let sentence = LocalReview.words(removed).joined(separator: " ")
            guard removed.allSatisfy({ $0.isLetter || " ,’‑-".contains($0) }) else { continue }
            if isRedundantApology(sentence, following: before) { return true }
            if isAttack(sentence, keeping: target) { return true }
            if index == 0, isSelfJudgment(sentence, keeping: target) { return true }
        }
        return false
    }

    static func isRedundantApology(_ sentence: String, following previous: String) -> Bool {
        // An apology for another event, a consequence, or a promise to make
        // amends is never a repetition. A negative apology does not count.
        let first = #"(?:\A|, )(?:je suis (?:vraiment )?)?(?:désolée?|pardon|je m’excuse|je m’en excuse)\z"#
        guard matches(previous, first) else { return false }
        let apology = #"(?:vraiment |encore |mille )?(?:pardon|desolee?|je m (?:en )?excuse)(?: vraiment| encore| mille fois)?"#
        let repetition = #"(?:je m en veux(?: vraiment)?|"# + apology + ")"
        return matches(sentence, #"\A"# + apology + "(?: " + repetition + #"){0,4}\z"#)
    }

    static func isAttack(_ sentence: String, keeping target: String) -> Bool {
        let prefix = #"\A(?:tu es|t es|vous etes|tu fais preuve d un) (?:tellement |vraiment |franchement |d un |d une )?"#
        let judgment = #"(?:insupportables?|lamentables?|ignobles?|odieu(?:x|se)|idiote?s?|ridicules?|egoistes?|irrespectueu(?:x|se))"#
        let contempt = #"(?:incroyable|hallucinant|affligeant|ecoeurant) de (?:sans gene|mepris|mauvaise foi|lachete|grossierete)"#
        guard matches(sentence, prefix + "(?:" + judgment + "|" + contempt + #")\z"#) else { return false }
        let retained = LocalReview.words(target).joined(separator: " ")
        let limit = #"\b(?:je (?:ne )?(?:veux|souhaite|peux) (?:pas|plus)|je refuse|sans mon accord|je demande|arrete de|je te demande|je vous demande|merci de|ne me contacte plus)\b"#
        let feeling = #"\b(?:je suis (?:triste|decu[e]?|en colere|blesse[e]?)|ca m a (?:blesse[e]?|fait mal)|j ai pleure)\b"#
        return matches(retained, limit) || matches(retained, feeling)
    }

    static func isSelfJudgment(_ sentence: String, keeping target: String) -> Bool {
        let object = #"\A(?:mon avis|mon idee|mon opinion|ma proposition|ma suggestion|mon point de vue) "#
        let hedge = #"(?:surement |probablement |certainement |vraiment |sans doute )?"#
        let negative = #"(?:vaut "# + hedge + #"rien|est "# + hedge + #"(?:nul(?:le)?|ridicule|idiot[e]?|sans interet|sans valeur))\z"#
        let opinion = #"\A(?:je prefere|je propose|je pense|je trouve|je choisirais|j aimerais|je voudrais|on pourrait|ma preference)\b"#
        return matches(sentence, object + negative) && matches(LocalReview.words(target).joined(separator: " "), opinion)
    }

    // A request for the decision only may make a preparation detail optional.
    // Recognise only completed preparation, never a condition, elapsed deadline,
    // ongoing obligation, second choice or explanation of a different incident.
    static func preparation(_ source: String, _ target: String, _ request: String) -> Bool {
        guard matches(request, #"\b(?:juste|seulement|uniquement|simplement)\b"#),
              !matches(request, #"\b(?:et|aussi|mais|ainsi|combien|quand|sauf|si|pas|egalement|puis)\b"#),
              source.hasPrefix(target + ". ") || source.hasPrefix(target + " ") else { return false }
        let detail = String(source.dropFirst(target.count + (source.hasPrefix(target + ". ") ? 2 : 1)))
        guard detail.allSatisfy({ $0.isLetter || " ’-".contains($0) }) else { return false }
        let words = LocalReview.words(detail).joined(separator: " ")
        guard !matches(words, #"\b(?:sans|si|non|pas|ni|jamais|plus|ne|et|mais|avant le|aide|soutien|demande|accord|promis|refus)\b"#) else { return false }
        let answer = LocalReview.words(target).joined(separator: " ")
        if matches(answer, #"\Aoui (?:ca me dit|je suis partant|je suis partante|avec plaisir|je veux bien|ca me ferait plaisir)\b"#) {
            guard !matches(request, #"\b(?:reecout\w*|ecout\w*|regard\w*|relu|revu|reli\w*|revoir|entendu|fois|boucle)\b"#) else { return false }
            let repetition = #"\Aj ai (?:reecoute|relu|revu|regarde|ecoute) (?:ton|ta|votre) \p{L}+ (?:en boucle|plusieurs fois)"#
            let routine = #"(?: sur le trajet(?: du retour)?| en rentrant| dans le (?:train|metro|bus)| toute la (?:soiree|journee))?\z"#
            return matches(words, repetition + routine)
        }
        guard matches(answer, #"\A(?:j ai (?:retenu|choisi|selectionne|opte pour)|je prefere|je choisis) "#),
              matches(request, #"\b(?:choix|retenu[e]?|choisi[e]?|verdict|resultat|decision|selection)\b"#) else { return false }
        let process = #"\Aj ai (?:refait|teste|verifie|essaye|compare) (?:le|la|les|mon|ma|mes) \p{L}+ "#
        let iterations = #"(?:avec|sous|en) (?:deux|trois|quatre|cinq|plusieurs) (?:\p{L}+ )?"#
        let finish = #"\p{L}+ (?:avant de|pour) (?:choisir|trancher|decider|me decider)\z"#
        return !matches(words, #"\b(?:fois|heures?|jours?|semaines?|mois|euros?)\b"#)
            && matches(words, process + iterations + finish)
    }
}
