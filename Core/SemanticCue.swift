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
        if LocalReview.chosenConfidence(text) || ReviewGuard.requestsHelp(text) || ExplicitProtection.limit(text) != nil ||
            ExplicitProtection.ambiguousChoice(text) || ConversationalCue.unprotectedForm(text, forModel: true) == nil { return true }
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
        let comparison = #"^(?:je (?:compare|recoupe|calcule)|j[’ ]?ai (?:compare|recoupe|calcule|fait le calcul))\b"#
        let traces = #"\b(?:tes (?:heures|horaires) de (?:lecture|connexion)|tes connexions|ta derniere connexion|les coches bleues)\b"#
        let online = #"\b(?:tes (?:heures|horaires) de (?:lecture|connexion)|tes connexions|tes (?:parties|passages) en ligne|tes delais de reponse)\b"#
        let hold = #"^je (?:laisse|garde|mets) [^.!?;\r\n]{0,30}\b(?:en suspens|en pause|de cote)\b"#
        let sacrifice = #"\b(?:quitte a|meme si je dois|au risque de) (?:renoncer a(?:ux?)?|annuler|sacrifier|zapper|laisser tomber)\b"#
        let retaliation = #"^je (?:vais )?(?:balancer?|publier?|partager?|diffuser?) (?:tout|nos (?:messages|echanges)|tes (?:photos|messages))\b"#
        let consequence = #"\b(?:pour (?:me venger|te punir|te faire payer|te ridiculiser|t[’ ]?humilier)|(?:meme si|tant pis si) (?:demain )?je (?:le )?regrette)\b"#
        let humiliation = #"^je vais (?:te ridiculiser|t[’ ]?(?:humilier|afficher)) (?:en public|devant (?:tout le monde|tes amis|tes collegues))[.!]*$"#
        let assertion = #"^(?!.*\b(?:sans|eviter|empecher|refuse|jamais|pas|(?<!meme )(?<!tant pis )si je)\b)(?!.*\?)"#
        return [
            Rule(.escalation, assertion + retaliation + near + consequence),
            Rule(.escalation, humiliation),
            Rule(.monitoring, assertion + comparison + link + traces + near + online),
            Rule(.availability, assertion + hold + near + #"\b(?:pour toi|tu voudrais|tu voulais|tu veux)\b"# + near + sacrifice),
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
        if let thought = ThoughtDisclosure.match(text) { return (.thought, thought.excerpt) }
        if let attack = DirectAttack.match(text) { return (.directAttack, attack.excerpt) }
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

// D03. Both clauses must be accounted for before an optional detail can be
// removed. Match the complete input, never a bag of words or an arbitrary suffix.
struct ThoughtDisclosure {
    let excerpt: String
    let proposal: String?

    private static let patterns: [NSRegularExpression] = {
        let span = #"(?:toute|tte) la (?:journ[ée]e|nuit|matin[ée]e|soir[ée]e|semaine)"#
        let intensity = "(?:" + span + "|souvent|sans arr[êe]t|tout le temps|chaque jour|depuis des heures|pendant des heures)"
        let verb = #"(?:je pense|j[’ ]?ai pens[ée])"#
        let thought = "(?<thought>(?:" + verb + " (?:[aà] toi " + intensity + "|" + intensity + " [aà] toi)|tu occupes mes pens[ée]es " + intensity + "))"
        let leading = "(?<thought>" + span + ",? " + verb + " [aà] toi)"
        let wish = #"(?<wish>j[’ ]?ai envie? (?:de te |qu[’ ]?on se )|j[’ ]?aimerais (?:te |qu[’ ]?on se )|je voudrais (?:te |qu[’ ]?on se )|[çc]a me ferait plaisir de te )"#
        let meeting = wish + #"(?<meeting>(?:re)?voi[erst])(?<date> (?:demain|ce soir|ce week-end|lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche))?"#
        let join = #"(?:[.,;]\h*|\h+)(?:et\h+)?"#
        return [thought + "(?:" + join + meeting + ")?",
                leading + "(?:" + join + meeting + ")?",
                meeting + join + thought].compactMap { try? NSRegularExpression(pattern: "^" + $0 + #"\.?\z"#) }
    }()

    static func match(_ draft: String) -> ThoughtDisclosure? {
        guard (8 ... 600).contains(draft.count) else { return nil }
        guard draft.range(of: "pens", options: .caseInsensitive) != nil else { return nil }
        let text = LocalReview.normalized(draft).trimmingCharacters(in: .whitespaces).precomposedStringWithCanonicalMapping
        let range = NSRange(text.startIndex..., in: text)
        for pattern in patterns {
            guard let hit = pattern.firstMatch(in: text, range: range) else { continue }
            func part(_ name: String) -> String {
                guard let span = Range(hit.range(withName: name), in: text) else { return "" }
                return String(text[span])
            }
            let proposal = invitation(part("wish"), verb: part("meeting"), date: part("date"))
            return ThoughtDisclosure(excerpt: part("thought"), proposal: proposal)
        }
        return nil
    }

    private static func invitation(_ wish: String, verb: String, date: String) -> String? {
        guard !wish.isEmpty else { return nil }
        let start: String
        if wish.contains("envi") { start = "J’ai envie de te " }
        else if wish.contains("aimerais") { start = "J’aimerais te " }
        else if wish.contains("voudrais") { start = "Je voudrais te " }
        else { start = "Ça me ferait plaisir de te " }
        return start + (verb.hasPrefix("re") ? "revoir" : "voir") + date + "."
    }

    static func advice(_ draft: String, signal: String, context: [Turn]) -> Advice {
        let proposal = context.isEmpty ? match(draft)?.proposal : nil
        let tip = proposal == nil
            ? "Veux-tu dire à quel point cette personne occupe tes pensées ?"
            : "Reformuler · Tu peux garder pour toi le temps passé à y penser. Ton envie de voir cette personne est déjà claire."
        return Advice(exposure: "Indéterminée", signal: signal, counsel: tip,
                      rewrite: proposal ?? "", source: "Règles locales · sans IA")
    }
}

// D13. An attack is the reason to pause. Crying or naming a feeling alone
// is not. Do not assign a cause, add a request or delete a third clause.
struct DirectAttack {
    let excerpt: String
    let proposal: String?

    private static let patterns: [NSRegularExpression] = {
        let attack = #"(?<attack>je te (?:d[ée]teste|hais)|(?:tu es|t[’ ]?es) (?:ignoble|odieu(?:x|se)|insupportable))"#
        let tears = #"j[’ ]?ai (?:beaucoup )?pleur[ée]e?(?: (?:pendant des heures|(?:tte|toute) la (?:journ[ée]e|matin[ée]e|soir[ée]e|nuit)))?"#
        let pain = "(?<pain>" + tears + "|[çc]a m[’ ]?a fait mal|j[’ ]?ai eu de la peine|je suis triste|tu m[’ ]?as fait du mal)"
        let join = #"(?:[.,;!]\h*|\h+)(?:et\h+)?"#
        return [attack + "(?:" + join + pain + ")?", pain + join + attack].compactMap {
            try? NSRegularExpression(pattern: "^" + $0 + #"(?:\h*!+|\.)?\z"#)
        }
    }()

    static func match(_ draft: String) -> DirectAttack? {
        guard (8 ... 600).contains(draft.count) else { return nil }
        let text = LocalReview.normalized(draft).trimmingCharacters(in: .whitespaces).precomposedStringWithCanonicalMapping
        let range = NSRange(text.startIndex..., in: text)
        for pattern in patterns {
            guard let hit = pattern.firstMatch(in: text, range: range),
                  let target = Range(hit.range(withName: "attack"), in: text) else { continue }
            let proposal = Range(hit.range(withName: "pain"), in: text).map { span in
                feeling(String(text[span]))
            }
            return DirectAttack(excerpt: String(text[target]), proposal: proposal)
        }
        return nil
    }

    private static func feeling(_ words: String) -> String {
        if words.contains("pleur") { return words.contains("beaucoup") ? "J’ai beaucoup pleuré." : "J’ai pleuré." }
        if words.hasPrefix("tu ") { return "Tu m’as fait du mal." }
        if words.contains("mal") { return "Ça m’a fait mal." }
        if words.contains("peine") { return "J’ai eu de la peine." }
        return "Je suis triste."
    }

    static func advice(_ draft: String, signal: String, context: [Turn]) -> Advice {
        let pain = match(draft)?.proposal
        let tip = pain == nil
            ? "Attendre · Veux-tu dire ce qui te met en colère avant de juger la personne ?"
            : "Attendre · L’attaque risque de masquer ta peine. Tu peux dire ce que tu ressens sans viser la personne."
        return Advice(exposure: "Indéterminée", signal: signal, counsel: tip,
                      rewrite: context.isEmpty ? pain ?? "" : "", source: "Règles locales · sans IA")
    }
}

extension LocalReview.Kind {
    var hint: String? { Self.hints[self] }

    private static let hints: [LocalReview.Kind: String] = [
        .uncertainty: "Tu peux dire ce que tu ressens sans tout expliquer.",
        .unfinished: "Envie de préciser ta pensée maintenant ?",
        .hesitation: "Envie de confier tout ça maintenant ?",
        .checking: "Une seule question suffirait-elle ?",
        .thought: "Dire aussi à quel point tu y penses ?",
        .waiting: "Envie de raconter aussi l’attente ?",
        .privacy: "Veux-tu partager ce détail par écrit ?",
        .escalation: "Une pause avant de répondre ?",
        .directAttack: "Dire ce que tu ressens sans attaquer ?",
        .approval: "Quelle réponse aimerais-tu obtenir ?",
        .reciprocity: "Veux-tu savoir si c’est partagé ?",
        .explanation: "Quelle précision est vraiment utile ?",
        .repeated: "Tu as déjà écrit cette phrase.",
        .availability: "Envie de changer tes plans ?",
        .monitoring: "Envie de préciser combien de fois ?",
    ]

    var detailTip: String {
        switch self {
        case .reciprocity: return "Tu peux demander ce que l’autre ressent sans suggérer la réponse."
        case .waiting: return "Ta première phrase dit déjà ce que tu ressens. À toi de choisir si tu veux aussi raconter l’attente."
        default: return "Ta limite est claire. Tu peux t’arrêter là si tu n’as pas besoin d’être rassurée."
        }
    }
}
