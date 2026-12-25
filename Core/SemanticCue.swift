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
        if LocalReview.chosenConfidence(text) || ReviewGuard.requestsHelp(text) || ConversationalCue.unprotectedForm(text, forModel: true) == nil { return true }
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

// Only short, unquoted drafts that the existing rules left undecided.
// Match in a folded copy, then recover a continuous span of the source. Separators
// are optional only where conversational French commonly omits an apostrophe.
enum ConversationalCue {
    private struct Rule {
        let kind: LocalReview.Kind
        let pattern: NSRegularExpression?
        init(_ kind: LocalReview.Kind, _ pattern: String) {
            self.kind = kind
            self.pattern = try? NSRegularExpression(pattern: pattern)
        }
    }

    private static let protected = try? NSRegularExpression(pattern:
        #"\b(?:urgent(?:e|s)?|urgence|secours|danger|aidez?[- ]moi|j[’ ]?ai besoin (?:d[’ ]?aide|de (?:toi|ton aide|ton soutien|te parler)|que (?:tu|vous))|"# +
            #"(?:viens|venez|venir) me (?:chercher|rejoindre|sauver|recuperer)|appelle[z]?[- ]moi|au plus vite|tout de suite s[’ ]?il te plait|"# +
            #"menac(?:e|es|ee|ees|ent)|harcel(?:e|ee|ent)|j[’ ]?ai dit non|laisse[- ]moi|n[’ ]?insiste pas|arrete de|ne me contacte plus|"# +
            #"je (?:ne )?(?:veux|souhaite|peux) (?:pas|plus)|je refuse|je prefere ne pas|"# +
            #"je (?:choisis|decide) de|j[’ ]?ai (?:choisi|decide) de|j[’ ]?ai envie de te (?:confier|parler|raconter)|je veux me confier|"# +
            #"je (?:ne )?(?:dis|pense|crois) (?:pas|plus) que|"# +
            #"(?:il|elle|tu) (?:m[’ ]?|me )?(?:a |as )?(?:dit|ecrit|repond|raconte|pense|croit|explique|pretend|demande si)|comme convenu)\b"#)

    // A nearby negation makes a pattern unreliable. It need not prevent the
    // semantic model from considering a different clause in the same draft.
    private static let uncertain = try? NSRegularExpression(pattern:
        #"\b(?:pas(?! (?:si je (?:dois|devrais) te|dormi|que tu (?:croies|penses)|je te bloque)|, je te bloque)|jamais|non|plus (?:de|si|en)|"# +
            #"si je (?:peux|pourrais)|je (?:doute|me demande)|peut[- ]etre|promis,? je)\b"#)

    // Local rules handle the isolated command. A longer message can be
    // asking for help, even if the model quotes just the imperative.
    private static let imperative = try? NSRegularExpression(pattern: #"\breponds?[- ]moi\h*!"#)

    private static let rules: [Rule] = {
        let worry = #"\b(?:tu m[’ ]?en veux|tu m[’ ]?aimes (?:encore|toujours)|tu tiens (?:encore )?a moi|tu me fais la tete|je te derange|tout va bien entre nous)\b"#
        let insist = #"\b(?:promis|t[’ ]?es sur[e]?|tu es sure?|redis[- ](?:le[- ])?moi|dis[- ]moi (?:franchement|que)|rassure[- ]moi|confirmer une fois de plus)\b"#
        let checking = #"\b(?:je (?:verifie|regarde|surveille|consulte|checke?)|j[’ ]?ai (?:verifie|regarde|surveille|consulte|relu|rouvert|actualise|checke))\b"#
        let object = #"\b(?:si (?:tu (?:as|avais|es|etais)|t[’ ]?(?:as|es)) (?:lu|vu|repondu|en ligne|connecte[e]?)|ta derniere connexion|ton profil|nos messages|notre conversation|ta reponse)\b"#
        let frequency = #"\b(?:(?:[2-9]|[1-9][0-9]+|trois|quatre|cinq|dix|quinze|vingt|plein de|plusieurs) fois|en boucle|sans arret|toutes les (?:[0-9]+ |deux |cinq )?min(?:utes?)?|toute la nuit)\b"#
        let hesitation = #"\b(?:j[’ ]?hesite a (?:te |le )?(?:dire|raconter|confier)|je (?:ne )?sais pas si je (?:dois|devrais) te (?:dire|raconter|confier)|j[’ ]?ai peur d[’ ]?en dire trop)\b"#
        let disclosure = #"\b(?:j[’ ]?ai (?:pleure|pas dormi)|je (?:suis|me sens) (?:seule?|triste|perdue?)|en larmes|du rire aux larmes|toute la nuit)\b"#
        let near = #"[^.!;\r\n]{0,52}"#
        let link = #"[^.!?;\r\n]{0,16}"#
        return [
            Rule(.escalation, #"^(?:s[’ ]?il te plait[, ]+)?(reponds?[- ]moi\h*![!?]*)$"#),
            Rule(.escalation, #"^si tu (?:ne )?me reponds pas[, ]+je te bloque[.!]*$"#),
            Rule(.escalation, #"(?:^|[,;.!?]\s*)(?:je vais (?:publier|partager|diffuser|balancer)|je balance) (?:tout|(?:nos|tes|ces|cette) (?:messages|echanges|photos?|captures?)) (?:maintenant )?pour me venger\b"#),
            Rule(.checking, worry + near + insist + "|" + insist + near + worry),
            Rule(.approval, #"\b(?:j[’ ]?ai (?:trop )?peur|je redoute) que tu me (?:juges|trouves (?:ridicule|lourd[e]?|moche|affreu(?:x|se)|insupportable))\b"#),
            Rule(.monitoring, checking + link + "(?:" + frequency + link + object + "|" + object + link + frequency + ")"),
            Rule(.hesitation, hesitation + near + disclosure + "|" + disclosure + near + hesitation),
            Rule(.explanation, #"\b(?:je voulais juste t[’ ]?expliquer|desolee? d[’ ]?insister|je me justifie encore|je (?:ne )?voulais pas que tu (?:croies|penses))\b"#),
            Rule(.availability, #"\bje (?:peux|pourrais) (?:annuler|decaler|reporter) (?:mon|ma) (?:diner|soiree|cours|seance|entrainement|rendez[- ]vous) (?:si tu (?:veux|preferes)|pour toi)\b"# + near + #"\b(?:quelle heure|quel (?:jour|horaire)|quand|tu preferes|ca t[’ ]?arrange)\b"#),
        ]
    }()

    static func unprotectedForm(_ text: String, forModel: Bool = false) -> String? {
        let folded = text.folding(options: .diacriticInsensitive, locale: Locale(identifier: "fr_FR"))
        let range = NSRange(folded.startIndex..., in: folded)
        guard let protected, let uncertain, protected.firstMatch(in: folded, range: range) == nil else { return nil }
        if forModel, imperative?.firstMatch(in: folded, range: range) != nil { return nil }
        if !forModel, uncertain.firstMatch(in: folded, range: range) != nil { return nil }
        return folded
    }

    static func match(_ text: String) -> (LocalReview.Kind, String)? {
        guard (8 ... 600).contains(text.count), !LocalReview.chosenConfidence(text), let folded = unprotectedForm(text) else { return nil }
        let range = NSRange(folded.startIndex..., in: folded)
        for rule in rules {
            guard let match = rule.pattern?.firstMatch(in: folded, range: range),
                  let span = Range(match.range(at: match.numberOfRanges > 1 ? 1 : 0), in: folded),
                  let original = text.range(of: String(folded[span]), options: .diacriticInsensitive) else { continue }
            let excerpt = text[original].drop(while: { $0.isWhitespace || ",;.!?".contains($0) })
            return (rule.kind, String(excerpt))
        }
        return nil
    }
}

extension LocalReview.Kind {
    var detailTip: String {
        switch self {
        case .reciprocity: return "Tu peux demander ce que l’autre ressent sans suggérer la réponse."
        case .waiting: return "Ta première phrase dit déjà ce que tu ressens. À toi de choisir si tu veux aussi raconter l’attente."
        default: return "Ta limite est claire. Tu peux t’arrêter là si tu n’as pas besoin d’être rassurée."
        }
    }
}
