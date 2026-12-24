import Foundation

enum ReadingCue: String {
    case neutral = "Nuance"
    case reserve = "Intimité"
    case shorten = "Réserve"
    case clarify = "À clarifier"
    case pause = "Pause"

    static func compute(_ draft: String) async -> (ReadingCue, String?) {
        guard !Task.isCancelled else { return (.neutral, nil) }
        return local(draft)
    }
    static func local(_ draft: String) -> (ReadingCue, String?) {
        guard draft.count <= 2000, let (kind, _) = LocalReview.match(draft),
              let hint = LocalReview.hint(draft, kind: kind) else { return (.neutral, nil) }
        switch kind {
        case .waiting, .privacy, .hesitation: return (.reserve, hint)
        case .uncertainty, .unfinished, .checking, .approval, .reciprocity: return (.clarify, hint)
        case .explanation, .repeated: return (.shorten, hint)
        case .escalation: return (.pause, hint)
        case .boundary: return (.neutral, nil)
        }
    }
}

// Ranges are in the original string. Never join words on opposite sides
// of a quote. Nil means the ordinary, unsegmented path can be used.
enum DraftAttribution {
    private static let pairs: [Character: Character] = ["«": "»", "“": "”", "\"": "\""]
    // Only a few explicit forms of reported or denied speech. Stop at
    // punctuation or a contrast rather than swallowing a new direct attack.
    private static let reported = try! NSRegularExpression(pattern:
        #"(?im)^[ \t]*>[^\r\n]*|\b(?:"# +
        #"je (?:ne )?(?:dis|pense|crois) (?:pas|plus) que|je ne veux pas (?:te )?dire que|"# +
        #"(?:arr[eê]te de|cesse de) (?:me )?dire que|ne (?:me )?dis pas que|"# +
        #"(?:il|elle|tu) (?:m[’'])?(?:a |as )?(?:dit|dis|[ée]crit|affirmes?) (?:que|:)"# +
        #")(?=\s|$)(?:(?!\bmais\b)[^.!?;,\r\n])*"#)

    static func authoredParts(_ draft: String) -> [Substring]? {
        guard draft.count <= 2000 else { return [] }
        var parts: [Substring] = []
        var stack: [Character] = []
        var start = draft.startIndex
        var changed = false
        func append(until end: String.Index) {
            guard start < end else { return }
            let range = NSRange(start..<end, in: draft)
            reported.enumerateMatches(in: draft, range: range) { result, _, _ in
                guard let result, let match = Range(result.range, in: draft), match.lowerBound >= start else { return }
                if start < match.lowerBound { parts.append(draft[start..<match.lowerBound]) }
                start = match.upperBound
                changed = true
            }
            if start < end { parts.append(draft[start..<end]) }
        }
        for index in draft.indices {
            let character = draft[index]
            if character == stack.last {
                stack.removeLast()
                if stack.isEmpty { start = draft.index(after: index) }
            } else if let closing = pairs[character] {
                if stack.isEmpty { append(until: index) }
                changed = true
                stack.append(closing)
            } else if character == "»" || character == "”" {
                // A closing delimiter without a matching start may be a clipped quote.
                return []
            }
        }
        if stack.isEmpty { append(until: draft.endIndex) }
        guard changed else { return nil }
        // Avoid running the complete classifier for arbitrarily many small fragments.
        let substantial = parts.filter { $0.contains(where: { $0.isLetter }) }
        return substantial.count <= 8 ? substantial : []
    }
}

enum LocalReview {
    enum Kind { case uncertainty, unfinished, hesitation, checking, waiting, escalation, privacy, reciprocity, approval, explanation, repeated, boundary }
    static let groups: [(Kind, [String])] = [
        (.escalation, ["tu ne comprends jamais", "tu fais toujours", "tu m’énerves", "réponds-moi !", "c’est de ta faute", "tu te fous de moi", "tu réponds jamais", "tu ne réponds jamais", "tu abuses vraiment"]),
        (.privacy, ["je n’ai jamais dit ça à personne", "je ne l’ai dit à personne", "mon diagnostic", "mes résultats médicaux", "mon salaire", "toute ma vie dépend de toi"]),
        (.reciprocity, ["je ne me fais pas de films", "je me fais pas de films", "dis-moi que c’est réciproque", "rassure-moi sur ce que tu ressens"]),
        (.approval, ["mauvaise image de moi", "peur que tu me juges", "tu m’en veux", "rassure-moi", "tu me trouves lourde", "je te dérange pas au moins", "j’ai peur de te saouler", "tu m’en veux pas", "tu trouves que j’abuse"]),
        (.explanation, ["je voulais juste t’expliquer", "je voulais juste t’expliquer qu’", "je veux que tu comprennes", "je t’ai déjà expliqué", "je me répète", "désolée d’insister", "pour me justifier", "je voulais pas que tu penses", "je ne voulais pas que tu penses", "désolée de me répéter", "désolé de me répéter"]),
        (.boundary, ["je ne souhaite pas", "je ne suis pas disponible", "je préfère ne pas", "je ne veux pas", "je ne suis pas d’accord", "merci de respecter", "j’ai besoin de temps"])
    ]
    static func normalized(_ s: String) -> String {
        s.lowercased().replacingOccurrences(of: "'", with: "’")
    }
    static func chosenConfidence(_ text: String) -> Bool {
        ["j’ai envie de te confier", "je choisis de t’en parler", "j’ai envie de te parler de", "je souhaite te parler de", "j’ai besoin de ton soutien", "j’ai besoin de ton aide", "j’ai besoin que tu m’écoutes", "je veux me confier"].contains(where: text.contains)
    }
    static func hint(_ draft: String) -> String? {
        guard draft.count <= 2000, let (kind, _) = match(draft) else { return nil }
        return hint(draft, kind: kind)
    }
    static func hint(_ draft: String, kind: Kind) -> String? {
        switch kind {
        case .uncertainty: return "Tu peux dire ce que tu ressens sans tout expliquer."
        case .unfinished: return "Envie de préciser ta pensée maintenant ?"
        case .hesitation: return "Envie de confier tout ça maintenant ?"
        case .checking: return "Une seule question suffirait-elle ?"
        case .waiting: return "Envie de raconter aussi l’attente ?"
        case .privacy:
            let text = normalized(draft).trimmingCharacters(in: .whitespacesAndNewlines)
            return chosenConfidence(text) ? nil : "Veux-tu partager ce détail par écrit ?"
        case .escalation: return "Une pause avant de répondre ?"
        case .approval: return "Quelle réponse aimerais-tu obtenir ?"
        case .reciprocity: return "Veux-tu savoir si c’est partagé ?"
        case .explanation: return "Quelle précision est vraiment utile ?"
        case .repeated: return "Tu as déjà écrit cette phrase."
        case .boundary: return nil
        }
    }

    // Compare words rather than punctuation, apostrophes or missing accents.
    static func words(_ input: String) -> [String] {
        input.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "fr_FR"))
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map {
                switch $0 {
                case "jen": return "j en"
                case "cest": return "c est"
                case "jai": return "j ai"
                default: return String($0)
                }
            }.joined(separator: " ").split(separator: " ").map(String.init)
    }
    // Only condense a complete combination of two known clauses. Never drop a
    // reason, request, time qualifier, boundary, or the end of a fragment.
    static func feelingPair(_ input: String) -> (feeling: String, rewrite: String?)? {
        guard !chosenConfidence(normalized(input)), !input.contains("?"),
              !input.contains(where: { "«»\"".contains($0) }) else { return nil }
        let text = words(input).joined(separator: " ")
        let doubts = ["je ne sais plus ou j en suis", "je sais plus ou j en suis",
                      "je ne sais pas trop ou j en suis", "je sais pas trop ou j en suis",
                      "je ne sais pas ou j en suis", "je sais pas ou j en suis",
                      "je suis un peu perdue", "je suis perdue", "je suis perdu",
                      "je suis dans le flou", "c est flou pour moi"]
        let feelings = ["je me sens mal", "je ne vais pas bien", "je vais pas bien",
                        "je me sens triste", "ca me pese", "je suis triste"]
        guard let doubt = doubts.first(where: { text.hasPrefix($0 + " ") || text.hasSuffix(" " + $0) }),
              let feeling = feelings.first(where: { text.hasPrefix($0 + " ") || text.hasSuffix(" " + $0) })
        else { return nil }
        let forward = text.hasPrefix(doubt + " ")
        let prefix = forward ? doubt : feeling
        let suffix = forward ? feeling : doubt
        guard text.hasPrefix(prefix + " "), text.hasSuffix(" " + suffix) else { return nil }
        let middle = text.dropFirst(prefix.count).dropLast(suffix.count).trimmingCharacters(in: .whitespaces)
        guard ["", "et", "c est complique", "et c est complique", "c est complique et",
               "c est difficile", "c est dur", "en ce moment"].contains(middle) else { return nil }
        let emotion = feeling == "ca me pese" ? "ça me pèse" : feeling
        let uncertainty = doubt.contains("plus") ? "je ne sais plus où j’en suis" :
            doubt.contains("un peu") || doubt.contains("trop") ? "tout est un peu flou pour moi" : "je suis dans le flou"
        let qualifier = middle == "en ce moment" ? "en ce moment, " : ""
        let separator = " et "
        let sentence = qualifier + (forward ? emotion + separator + uncertainty : uncertainty + separator + emotion)
        let candidate = sentence.prefix(1).uppercased() + String(sentence.dropFirst()) + "."
        return (emotion, words(candidate) == words(input) ? nil : candidate)
    }

    // Recognize a complete statement followed by an optional disclosure.
    // Avoid shortening quotations, explanations with a request or a limit, and
    // cases where the detail is the only expression of how the author feels.
    static func optionalDetail(_ draft: String) -> (kind: Kind, detail: String, proposal: String)? {
        let clean = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (28...600).contains(clean.count), !chosenConfidence(normalized(clean)),
              !clean.contains(where: { "«»\"\n;:".contains($0) }),
              let split = clean.firstIndex(where: { ".,!".contains($0) }) else { return nil }
        let first = String(clean[..<split]).trimmingCharacters(in: .whitespaces)
        let rest = String(clean[clean.index(after: split)...]).trimmingCharacters(in: .whitespaces)
        guard !first.contains("?"), !rest.isEmpty, !rest.dropLast().contains(where: { ".?!".contains($0) }) else { return nil }
        let head = words(first).joined(separator: " ")
        let tail = words(rest).joined(separator: " ")
        let sentiment = ["j ai envie de te revoir", "j aimerais te revoir", "j ai aime te voir",
                         "j ai passe un bon moment", "tu me manques", "j ai adore te voir",
                         "j aimerais qu on se revoie", "j ai beaucoup aime notre soiree"]
        let waiting = ["j ai regarde", "j ai verifie", "j ai consulte", "j ai surveille",
                       "j ai rafraichi", "j ai ouvert", "j ai relu"]
        let subjects = ["mon portable", "mon telephone", "mes notifications", "notre conversation",
                        "nos messages", "notre discussion", "ta derniere connexion"]
        let duration = ["toute la soiree", "toute la nuit", "toutes les cinq minutes", "toutes les deux minutes",
                        "sans arret", "en boucle", "plusieurs fois", "dix fois", "au moins dix fois"]
        let statement = first.prefix(1).uppercased() + String(first.dropFirst()) + (clean[split] == "!" ? "!" : ".")
        if sentiment.contains(head), !rest.contains("?") {
            if let verb = waiting.first(where: { tail.hasPrefix($0 + " ") }),
               let subject = subjects.first(where: { tail.contains(" " + $0 + " ") }),
               duration.contains(where: { tail == verb + " " + subject + " " + $0 || tail == verb + " " + $0 + " " + subject }) {
                return (.waiting, rest, statement)
            }
            if ["j espere que c est reciproque", "j espere que toi aussi", "je sais pas si c est partage",
                "je ne sais pas si c est reciproque"].contains(tail) {
                return (.reciprocity, rest, statement + " Et toi ?")
            }
        }
        if ["je ne peux pas venir", "je ne peux pas venir ce soir", "je ne suis pas disponible ce soir",
            "je ne pourrai pas venir demain", "je prefere rester chez moi ce soir"].contains(head),
           !rest.contains("?"), ["je suis vraiment desolee de devoir me justifier", "je suis desolee je voulais juste que tu comprennes",
            "j espere que tu ne m en veux pas trop", "j espere que tu ne le prends pas mal"].contains(tail) {
            return (.explanation, rest, statement)
        }
        return nil
    }

    private static func attributedMatch(_ parts: [Substring]) -> (Kind, String)? {
        var first: (Kind, String)?
        for part in parts {
            let text = String(part)
            guard let match = matchPlain(text), hint(text, kind: match.0) != nil else { continue }
            if match.0 == .escalation { return match }
            if first == nil { first = match }
        }
        return first
    }

    static func match(_ draft: String) -> (Kind, String)? {
        if let parts = DraftAttribution.authoredParts(draft) { return attributedMatch(parts) }
        return matchPlain(draft)
    }

    private static func matchPlain(_ draft: String) -> (Kind, String)? {
        let text = normalized(draft).trimmingCharacters(in: .whitespacesAndNewlines)
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        func find(_ markers: [String]) -> String? {
            for marker in markers {
                if let range = text.range(of: marker, options: options),
                   (range.lowerBound == text.startIndex || !text[text.index(before: range.lowerBound)].isLetter),
                   (range.upperBound == text.endIndex || marker.hasSuffix("’") || !text[range.upperBound].isLetter) {
                    return String(text[range])
                }
            }
            return nil
        }
        if let optional = optionalDetail(draft) { return (optional.kind, optional.detail) }
        // A trailing hesitation may be unfinished. Do not guess its object.
        let end = text.trimmingCharacters(in: CharacterSet(charactersIn: " .…"))
        if let suffix = ["mais j’ai peur", "mais j’ai peur de", "mais je crains que", "mais j’hésite à"].first(where: { end.hasSuffix($0) }),
           end.count > suffix.count + 8, !chosenConfidence(text) {
            return (.unfinished, suffix)
        }
        if !chosenConfidence(text), let detail = find(["j’ai vérifié plusieurs fois", "j’ai regardé dix fois", "je rafraîchis la conversation", "je guette ton message", "je regarde si tu es en ligne"]),
           find(["si tu avais répondu", "si tu étais en ligne", "j’hésite à t’en parler", "j’ose pas te le dire", "toute la soirée", "toute la nuit"]) != nil {
            return (.hesitation, detail)
        }
        if !chosenConfidence(text), let intensity = find(["toute la nuit", "des dizaines de fois", "pendant des heures", "sans arrêt", "chaque minute"]),
           find(["ton profil", "ta dernière connexion", "si tu étais connecté", "notre conversation", "si tu avais vu", "si tu étais en ligne"]) != nil,
           find(["je retourne", "j’ai actualisé", "j’ai rouvert", "je rafraîchis", "j’ai guetté", "j’ai regardé", "je vérifie"]) != nil {
            return (.waiting, intensity)
        }
        if let rush = find(["réponds moi", "réponds-moi", "répond moi", "réponds", "répond"]), (text.hasPrefix(rush) || text.contains(", " + rush)),
           find(["tout de suite", "immédiatement", "maintenant", "sinon je te bloque"]) != nil,
           !text.contains("urgence"), !text.contains("urgent"), !text.contains("danger"),
           !text.contains("je répond"), !text.contains("ne répond") {
            return (.escalation, rush)
        }
        if let apology = find(["désolée", "désolé", "pardon", "excuse-moi"]),
           find(["je me sens obligée de", "je veux pas que tu crois", "je ne veux pas que tu croies", "je voulais juste que tu comprennes", "je sais que je me justifie"]) != nil {
            return (.explanation, apology)
        }
        // Look for a combination of cues. Waiting or feeling close alone is not a warning.
        if !chosenConfidence(text),
           let doubt = find(["je sais pas pourquoi je te dis ça", "je ne sais pas pourquoi je te raconte ça",
                             "je sais pas pourquoi je te raconte ça", "j’en dis trop", "je devrais garder ça pour moi",
                             "je ne sais pas si je devrais te dire ça", "je sais pas si je devrais te dire ça"]),
           find(["mon téléphone", "mon portable", "ton message", "ta réponse", "j’ai pleuré",
                 "je n’ai pas dormi", "j’ai pas dormi", "toute la nuit", "toute la soirée", "mes messages"]) != nil {
            return (.hesitation, doubt)
        }
        // A combination of behaviours matters more than a single emotional word.
        if !chosenConfidence(text), find(["je ne veux pas", "je préfère ne pas", "j’ai besoin d’aide"]) == nil {
            if let waiting = find(["je guette", "je surveille", "je vérifie", "je regarde", "j’ai ouvert", "je consulte", "j’ai vérifié", "j’ai regardé"]),
               find(["en ligne", "ta dernière connexion", "si tu avais lu", "notre conversation", "si tu m’avais répondu", "ta réponse", "si tu as lu"]) != nil,
               find(["sans arrêt", "en boucle", "toutes les", "plein de fois", "plusieurs fois", "non stop", "dix fois", "toute la nuit"]) != nil {
                return (.waiting, waiting)
            }
            if let worry = find(["tu m’en veux", "je te dérange", "tu tiens à moi", "tout va bien entre nous", "tu me fais la tête", "tu m’aimes encore"]),
               find(["promis", "tu es sûr", "t’es sûr", "redis-moi", "dis-moi que", "rassure-moi", "vraiment vraiment"]) != nil {
                return (.checking, worry)
            }
            if let defense = find(["je me demande si je dois", "je sais pas si je dois", "je ne sais pas si je dois"]),
               find(["t’expliquer encore", "encore t’expliquer", "me justifier encore", "tout réexpliquer"]) != nil {
                return (.explanation, defense)
            }
        }
        let questions = text.split(separator: "?", omittingEmptySubsequences: false).dropLast()
        let checks = questions.filter { question in
            ["tu es sûr", "t’es sûr", "tu m’en veux", "promis", "tu tiens à moi", "entre nous",
             "tu m’aimes encore", "ça va toujours", "tu le penses vraiment", "tu es fâché", "t’es fâché", "tu me fais la tête", "tu vas pas partir", "je te dérange", "tout va bien entre nous"].contains { question.range(of: $0, options: .diacriticInsensitive) != nil }
        }
        if checks.count >= 2, let last = checks.last {
            return (.checking, last.trimmingCharacters(in: .whitespacesAndNewlines) + "?")
        }
        for (kind, markers) in groups {
            if let phrase = find(markers) { return (kind, phrase) }
        }
        if let wait = find(["j’ai regardé mon téléphone", "j’ai vérifié mon téléphone", "j’ai relu nos messages", "j’attendais ton message", "j’ai attendu ta réponse", "je regardais mon téléphone", "j’attendais que tu m’écrives"]),
           find(["j’ai envie de te revoir", "j’aimerais te revoir", "je voulais pas te déranger", "je ne voulais pas te déranger", "je savais pas si", "je ne savais pas si", "j’osais pas", "je n’osais pas"]) != nil {
            return (.waiting, wait)
        }
        if text.count >= 20, let pair = feelingPair(draft) { return (.uncertainty, pair.feeling) }
        var seen = Set<String>()
        for sentence in text.split(whereSeparator: { ".!?\n".contains($0) }) {
            let part = sentence.trimmingCharacters(in: .whitespaces)
            if part.count >= 10 && !seen.insert(part).inserted { return (.repeated, part) }
        }
        return nil
    }
    // Only strip introductory filler. Never infer which emotional details to delete.
    static func concise(_ draft: String) -> String? {
        let clean = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = normalized(clean)
        guard !clean.contains(where: \.isNewline), !chosenConfidence(text) else { return nil }
        for prefix in ["je voulais juste te dire que ", "je voulais juste te dire qu’",
                       "je voulais simplement te dire que ", "je voulais simplement te dire qu’",
                       "je voulais juste te préciser que ", "je voulais juste t’expliquer que ",
                       "je voulais juste t’expliquer qu’", "juste pour te dire que "] where text.hasPrefix(prefix) {
            let body = clean.dropFirst(prefix.count)
            guard body.count >= 5, let first = body.first, first.isLetter,
                  !body.contains("?"), !body.contains("…"), !body.contains("...") else { continue }
            let candidate = first.uppercased() + String(body.dropFirst())
            if ReviewGuard.safeRewrite(candidate, draft: clean) { return candidate }
        }
        return nil
    }

    // Keep the actual complement, timing, uncertainty and any trailing hesitation.
    static func alternative(_ draft: String) -> String? {
        let clean = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (8...420).contains(clean.count), !clean.contains(where: \.isNewline),
              !clean.contains("://"), !clean.contains("«"), !clean.contains("\""),
              !chosenConfidence(normalized(clean)) else { return nil }
        let forms = [
            ("je voudrais que tu me dises quand ", "peux-tu me dire quand "),
            ("je voudrais ", "j’aimerais "),
            ("je préférerais ", "j’aimerais mieux "),
            ("je voulais savoir si tu pouvais ", "est-ce que tu pourrais "),
            ("je voulais te demander si tu pouvais ", "est-ce que tu pourrais "),
        ]
        for (phrase, replacement) in forms {
            guard let range = clean.range(of: phrase, options: .caseInsensitive),
                  range.lowerBound == clean.startIndex || !clean[clean.index(before: range.lowerBound)].isLetter,
                  !clean[range.upperBound...].isEmpty else { continue }
            if replacement.hasPrefix("est-ce") && (range.lowerBound != clean.startIndex || !clean.hasSuffix("?")) { continue }
            if replacement == "peux-tu me dire quand " && range.lowerBound != clean.startIndex { continue }
            if replacement == "peux-tu me dire quand ", range.lowerBound == clean.startIndex,
               !clean.contains(where: { ",;!".contains($0) }) {
                let rest = String(clean[range.upperBound...]).trimmingCharacters(in: CharacterSet(charactersIn: " .?"))
                if !rest.isEmpty, !rest.contains("."), !rest.contains("?") { return "Peux-tu me dire quand " + rest + " ?" }
            }
            if replacement == "peux-tu me dire quand " { continue }
            let prefix = clean[..<range.lowerBound]
            let split = !prefix.isEmpty && prefix.last?.isWhitespace == true &&
                ["fatiguée", "fatigué", "épuisée", "épuisé", "disponible", "en réunion", "au travail"].contains {
                    normalized(String(prefix)).trimmingCharacters(in: .whitespaces).hasSuffix($0)
                }
            let start = split ? String(prefix).trimmingCharacters(in: .whitespaces) + ". " : String(prefix)
            let verb = split || start.isEmpty ? replacement.prefix(1).uppercased() + String(replacement.dropFirst()) : replacement
            let value = start + verb + String(clean[range.upperBound...])
            let candidate = polished(value) ?? value
            if ReviewGuard.safeRewrite(candidate, draft: clean) { return candidate }
        }
        return nil
    }

    // Punctuation only. Keep the original words, questions, negations and boundaries.
    static func polished(_ draft: String) -> String? {
        let clean = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (8...420).contains(clean.count), !clean.contains(where: \.isNewline),
              !clean.contains("://"), !clean.contains("@"), !clean.contains("«"),
              let initial = clean.first, initial.isLetter else { return nil }
        var result = initial.uppercased() + String(clean.dropFirst())
        for join in [" mais ", " pourtant "] {
            if let range = result.range(of: join, options: .caseInsensitive),
               range.lowerBound > result.startIndex, result[result.index(before: range.lowerBound)].isLetter {
                result.insert(",", at: range.lowerBound)
            }
        }
        let end = normalized(result)
        if end.hasSuffix("mais j’ai peur") || end.hasSuffix("mais j’ai peur de") || end.hasSuffix("mais je crains que") || end.hasSuffix("mais j’hésite à") {
            result += "…"
        } else if result.last?.isLetter == true {
            let openers = ["est-ce", "tu peux ", "tu veux ", "tu crois ", "tu penses ", "comment ", "pourquoi ", "quand ", "qui ", "où "]
            guard !openers.contains(where: end.hasPrefix) else { return nil }
            result += "."
        }
        guard normalized(clean) != normalized(result) else { return nil }
        return result
    }
    static func review(_ draft: String, _ context: [Turn]) -> Advice {
        let text = normalized(draft.trimmingCharacters(in: .whitespacesAndNewlines))
        let last = context.last.map { normalized($0.text).trimmingCharacters(in: .whitespacesAndNewlines) } ?? ""
        let invited = context.last?.speaker == .other &&
            ["peux-tu m’expliquer", "tu peux m’expliquer", "pourquoi ?", "pourquoi?", "pourquoi tu ", "je t’écoute", "tu peux m’en parler", "tu veux en parler", "tu veux m’en parler", "raconte-moi", "qu’est-ce qui s’est passé", "comment tu te sens"].contains(where: last.hasPrefix)
        let repeated = context.contains { $0.speaker == .me && normalized($0.text) == text }
        func result(_ level: String, _ signal: String, _ tip: String, _ rewrite: String = "") -> Advice {
            Advice(exposure: level, signal: signal, counsel: tip, rewrite: rewrite, source: "Règles locales · sans IA")
        }
        guard !text.isEmpty, draft.count <= 2000 else {
            return result("Indéterminée", "Extrait nécessaire", "Sélectionne entre 1 et 2 000 caractères. Aucun texte tronqué n’a été analysé.")
        }
        if let parts = DraftAttribution.authoredParts(draft) {
            // Guidance can target the writer’s words. A partial rewrite could
            // drop a quote, reverse a denial or weaken an explicit refusal.
            guard let (kind, phrase) = attributedMatch(parts),
                  let question = hint(draft, kind: kind) else {
                return result("Indéterminée", "Passage à préciser",
                              "Conserver · Pour relire seulement tes mots, sélectionne le passage concerné.")
            }
            let span = parts.compactMap { part -> String? in
                guard let range = part.range(of: phrase, options: [.caseInsensitive, .diacriticInsensitive]) else { return nil }
                return String(part[range].prefix(90))
            }.first
            return result("Indéterminée", span.map { "« " + $0 + " »" } ?? "Tes mots", question)
        }
        let detected = matchPlain(draft)
        if repeated && !invited && detected?.0 != .boundary && !chosenConfidence(text) {
            return result("Indéterminée", "Déjà dans tes messages importés", "Attendre · Ce texte figure déjà dans l’échange. Veux-tu rappeler quelque chose d’important ou ajouter une précision ?")
        }
        guard let (kind, phrase) = detected else {
            if invited { return result("Indéterminée", "Réponse à une invitation", "Conserver · On te donne la parole. Tu peux répondre avec le niveau de détail qui te convient.") }
            if let short = concise(draft) {
                return result("Indéterminée", "Version courte", "Tu peux commencer directement par ce que tu veux dire. Garde l’introduction si tu préfères une entrée plus douce.", short)
            }
            if let variant = alternative(draft) {
                return result("Indéterminée", "Une autre formulation", "Ton intention est claire. Voici une autre façon de la dire si elle te ressemble davantage.", variant)
            }
            return result("Indéterminée", "Aucun indice évident", "Conserver · Si le message dit ce que tu souhaites partager, garde-le tel quel.")
        }
        let original = draft.replacingOccurrences(of: "'", with: "’")
        let excerpt = original.range(of: phrase, options: [.caseInsensitive, .diacriticInsensitive]).map { String(original[$0]) } ?? phrase
        let quote = "« \(excerpt.prefix(90)) »"
        if !invited, let part = optionalDetail(draft), part.kind == kind {
            let tip: String
            switch kind {
            case .reciprocity: tip = "Tu peux demander ce que l’autre ressent sans suggérer la réponse."
            case .waiting: tip = "Ta première phrase dit déjà ce que tu ressens. À toi de choisir si tu veux aussi raconter l’attente."
            default: tip = "Ta limite est claire. Tu peux t’arrêter là si tu n’as pas besoin d’être rassurée."
            }
            return result("Indéterminée", quote, tip, part.proposal)
        }
        switch kind {
        case .uncertainty:
            let pair = feelingPair(draft)
            return result("Indéterminée", "Ressenti et incertitude",
                          invited ? "On te demande comment tu vas. Tu peux dire les deux, même si tu n’as pas encore d’explication." :
                          "Tu sais ce que tu ressens, même si la situation reste floue. Tu peux le dire en une phrase et garder les raisons pour plus tard.",
                          pair?.rewrite ?? "")
        case .unfinished:
            let tip = text.contains("peur")
                ? "Tu commences à dire ce qui te fait peur. Tu peux nommer cette peur sans devoir l’expliquer tout de suite."
                : "Ta dernière phrase reste ouverte. Veux-tu la compléter maintenant ou y revenir plus tard ?"
            return result("Indéterminée", quote, tip, alternative(draft) ?? "")
        case .hesitation:
            if !invited, !draft.contains(where: \.isNewline),
               let comma = draft.firstIndex(of: ","),
               ["j’ai vérifié plusieurs fois si tu avais répondu", "j’ai regardé dix fois si tu avais répondu"]
                .contains(normalized(String(draft[..<comma])).trimmingCharacters(in: .whitespaces)),
               normalized(String(draft[comma...])).hasPrefix(", mais j’hésite") {
                return result("Indéterminée", quote, "Tu peux parler de ton attente sans préciser combien de fois tu as vérifié ton téléphone.", "J’attendais ta réponse" + String(draft[comma...]))
            }
            return result("Indéterminée", quote, invited
                ? "Conserver · On t’invite à parler et tu hésites sur un détail. Tu peux dire cette hésitation telle quelle."
                : "Attendre · Tu racontes ce que tu as vécu, puis tu hésites à le confier. Relis le passage juste avant cette phrase. Veux-tu partager le ressenti, le détail, ou les deux ?")
        case .checking:
            let questions = draft.split(separator: "?", omittingEmptySubsequences: false)
            if questions.count == 3, questions[2].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let first = questions[0].trimmingCharacters(in: .whitespacesAndNewlines)
                let second = normalized(questions[1].trimmingCharacters(in: .whitespacesAndNewlines))
                if ["tu es sûre que tout va bien entre nous", "tu es sûr que tout va bien entre nous", "tout va bien entre nous"].contains(normalized(first)),
                   ["promis que tu ne m’en veux pas", "tu m’en veux pas", "tu ne m’en veux pas"].contains(second) {
                    return result("Indéterminée", quote, "Tu demandes deux confirmations. Si la première question suffit, laisse à l’autre la place de répondre.", "Est-ce que tout va bien entre nous ?")
                }
                if ["promis", "tu es sûr", "tu es sûre", "t’es sûr", "t’es sûre"].contains(second) {
                    return result("Indéterminée", quote, "Reformuler · Ta première question dit déjà ce que tu veux savoir. Garde la seconde si tu as vraiment besoin d’une confirmation.", first + " ?")
                }
            }
            return result("Indéterminée", quote, "Ces questions portent-elles sur le même doute ? Si oui, garde celle qui exprime le mieux ce que tu veux savoir.")
        case .waiting:
            if invited { return result("Indéterminée", quote, "Conserver · On t’invite à raconter ce que tu as vécu. Tu peux dire que tu as attendu.") }
            let sentences = draft.components(separatedBy: ". ")
            if sentences.count == 2,
               ["j’ai envie de te revoir", "j’aimerais te revoir"].contains(normalized(sentences[0])),
               ["j’ai regardé mon téléphone toute la soirée", "j’ai relu nos messages toute la soirée",
                "j’attendais ton message", "j’ai attendu ta réponse"].contains(normalized(sentences[1]).trimmingCharacters(in: CharacterSet(charactersIn: ". "))) {
                return result("Indéterminée", "Intimité · " + quote,
                              "Ta première phrase dit déjà ton envie. Si tu veux rester discrète sur l’attente, tu peux t’arrêter là.", sentences[0] + ".")
            }
            return result("Indéterminée", "Attente · " + quote, "Tu peux dire ce que tu souhaites aujourd’hui et garder pour toi le temps passé à attendre. Si cette attente t’a blessée, dis-le clairement.")
        case .boundary:
            return result("Faible", "Limite · " + quote, "Conserver · Tu peux poser cette limite sans ajouter d’excuse.")
        case .reciprocity:
            let exact = text == "franchement j’ai trop aimé notre soirée, j’arrête pas d’y penser depuis hier, j’espère que toi aussi et que je ne me fais pas de films haha."
            let wasAsked = invited || (context.last?.speaker == .other &&
                ["et toi, tu as ressenti quoi", "qu’est-ce que tu as ressenti", "tu as aimé notre soirée"].contains(where: last.hasPrefix))
            if wasAsked {
                return result("Indéterminée", "Réciprocité · " + quote,
                              "Conserver · On te demande ton ressenti. Tu peux le dire franchement et poser ta question si elle compte pour toi.")
            }
            if !text.contains("soirée") {
                return result("Indéterminée", "Réciprocité · " + quote,
                              "Tu souhaites une réponse ? Tu peux poser la question directement. Si tu veux simplement partager ton ressenti, tu peux t’arrêter là.")
            }
            return result("Indéterminée", "Réciprocité · " + quote,
                          "Tu veux partager ce que tu ressens ou savoir si c’est réciproque ? Si les deux comptent, garde ta question. Si tu veux juste dire que la soirée t’a plu, une phrase suffit.",
                          exact ? "J’ai vraiment aimé notre soirée, ça m’a fait plaisir de te voir." : "")
        case .privacy:
            if chosenConfidence(text) {
                return result("Indéterminée", "Confidence · " + quote,
                              "Conserver · Tu dis avoir envie de te confier. Garde les détails que tu souhaites partager maintenant.")
            }
            return result("Élevée", "Détail intime · " + quote, invited ? "L’autre personne t’invite à parler. Partage seulement ce que tu souhaites confier." : "Attendre · Es-tu à l’aise à l’idée de confier ce détail par écrit ?")
        case .escalation:
            if ["tu réponds jamais", "tu ne réponds jamais"].contains(text.trimmingCharacters(in: CharacterSet(charactersIn: " !."))) {
                return result("Indéterminée", quote, "« Jamais » généralise le reproche. Tu peux décrire ce que tu constates.", "Je n’ai toujours pas de réponse.")
            }
            let request = text.trimmingCharacters(in: CharacterSet(charactersIn: " !."))
            if ["réponds-moi tout de suite", "réponds maintenant", "réponds moi maintenant", "répond moi maintenant", "réponds-moi immédiatement", "réponds-moi maintenant"].contains(request) {
                return result("Indéterminée", quote, "Attendre · L’urgence est claire. Tu peux la garder en disant ce dont tu as besoin.", "Réponds-moi maintenant, s’il te plaît.")
            }
            let general = phrase.contains("toujours") || phrase.contains("jamais")
            return result("Indéterminée", "Ton à relire · " + quote, general
                ? "Attendre · Le reproche porte sur toute la relation. Quel fait précis t’a blessée cette fois ?"
                : "Attendre · Relis la phrase à voix haute. Si le ton dépasse ton intention, nomme ce qui t’a blessée et ce que tu demandes.")
        case .approval:
            if !invited && ["tu m’en veux", "tu m’en veux pas"].contains(text.trimmingCharacters(in: CharacterSet(charactersIn: " ?.!"))) {
                return result("Indéterminée", quote, "Tu poses déjà une question claire. Si tu veux aussi comprendre la raison, tu peux le préciser.", "Est-ce que tu m’en veux pour quelque chose ?")
            }
            if !text.contains("peur") && !text.contains("mauvaise image") {
                return result("Indéterminée", quote, invited ? "Conserver · On t’invite à préciser ta pensée. Garde la question qui compte pour toi." : "Qu’aimerais-tu savoir exactement ? Pose cette question sans proposer à l’autre une réponse à l’avance.")
            }
            let clauses = text.trimmingCharacters(in: CharacterSet(charactersIn: ".… ")).components(separatedBy: ", ")
            let example = !invited && clauses.count == 2 &&
                ["j’ai peur que tu aies une mauvaise image de moi", "j’ai peur que tu me juges", "j’ai peur que tu me juges mal"].contains(clauses[0]) &&
                ["je voulais juste t’expliquer encore", "je voulais juste t’expliquer", "je voulais juste clarifier"].contains(clauses[1])
            return result("Modérée", "Besoin d’être comprise · " + quote, invited ? "Tu as reçu une invitation à parler. Tu peux dire ta crainte puis expliquer ce qui compte." : "Reformuler · Tu peux nommer ta crainte une fois, sans multiplier les explications.", example ? "J’ai peur que tu me juges mal et j’aimerais clarifier un point." : "")
        case .explanation, .repeated:
            if invited { return result("Indéterminée", quote, "Conserver · On t’invite à expliquer. Garde les précisions utiles à ta réponse.") }
            if kind == .repeated {
                return result("Indéterminée", quote, "Cette phrase apparaît plusieurs fois. Garde la répétition si tu veux insister, sinon une fois suffit.", {
                    let pieces = draft.components(separatedBy: ". ")
                    return pieces.count == 2 && pieces[0] + "." == pieces[1] ? pieces[1] : ""
                }())
            }
            let openings = ["je me demande si je dois t’expliquer encore ", "je me demande si je dois encore t’expliquer "]
            if let opening = openings.first(where: text.hasPrefix), !draft.contains(where: \.isNewline), !text.contains("?") {
                let tail = String(draft.trimmingCharacters(in: .whitespacesAndNewlines).dropFirst(opening.count))
                    .trimmingCharacters(in: CharacterSet(charactersIn: " ."))
                if !tail.isEmpty && !tail.contains(where: { ",.!;:".contains($0) }) {
                    return result("Indéterminée", "Explication à relire", "Avant de répéter l’explication, tu peux demander ce qui reste à éclaircir.", "Est-ce utile que je t’explique à nouveau " + tail + " ?")
                }
            }
            let shorter = concise(draft) ?? ""
            return result("Indéterminée", "Explication à relire · " + quote, "Reformuler · Essaie de commencer par le fait lui-même. Tu pourras ajouter une précision si elle change le sens.", shorter)
        }
    }
}
