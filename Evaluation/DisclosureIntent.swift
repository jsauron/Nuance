#if SIGNAL_STUDY
    import Foundation

    // A D01 hypothesis only. No decision here authorizes a replacement or
    // overrides an unrelated cue (notably a refusal under pressure).
    enum DisclosureIntent {
        typealias Span = Range<String.Index>

        enum Decision {
            case protect(Span)
            case review(reserve: Span, detail: Span)
            case abstain

            var code: String {
                switch self {
                case .protect: return "P"
                case .review: return "R"
                case .abstain: return "I"
                }
            }
        }

        // Normalization may expand one word. Map UTF-16 matches back to whole
        // tokens in the original Substring, never indices in a folded copy.
        private struct Passage {
            var text = ""
            var source = [Span]()

            init(_ part: Substring) {
                for word in part.split(whereSeparator: { !$0.isLetter && !$0.isNumber }) {
                    let term = LocalReview.words(String(word)).joined(separator: " ")
                    guard !term.isEmpty else { continue }
                    let chunk = text.isEmpty ? term : " " + term
                    text += chunk
                    source.append(contentsOf: repeatElement(word.startIndex ..< word.endIndex, count: chunk.utf16.count))
                }
            }
        }

        private struct Pattern {
            let regex: NSRegularExpression

            init(_ terms: String...) {
                do {
                    regex = try NSRegularExpression(pattern: #"\b(?:"# + terms.joined(separator: "|") + #")\b"#)
                } catch {
                    preconditionFailure("Invalid study expression")
                }
            }

            func matches(_ part: Passage) -> [Span] {
                let range = NSRange(location: 0, length: part.source.count)
                return regex.matches(in: part.text, range: range).map {
                    part.source[$0.range.location].lowerBound ..< part.source[NSMaxRange($0.range) - 1].upperBound
                }
            }
        }

        private static let help = Pattern(
            "urgence|au secours|en danger|a l aide|aide moi|reste avec moi|appelle moi|ecoute moi",
            "j ai besoin (?:de toi|d aide|de ton (?:aide|soutien)|que tu|d en parler|de parler)",
            "(?:peux tu|tu peux|tu pourrais|pourrais tu|tu veux bien) (?:me |m )?(?:rester|venir|appeler|ecouter|aider|soutenir)",
            "j aimerais que tu (?:m ecoutes|restes|viennes|m appelles)"
        )
        private static let disclosure = "(?:(?:te|t|en|le|la|l|tout|me|vous|a toi) ){0,4}(?:dire|raconter|confier|parler|partager|avouer|reveler|devoiler|montrer|ecrire|expliquer|preciser|detailler|ouvrir)"
        private static let choice = Pattern(
            "(?:je (?:veux|souhaite|tiens a|choisis de|decide de)|j ai (?:envie|choisi|decide) de) " + disclosure,
            "je (?:veux|voudrais|tiens a) que tu (?:le )?saches", "j ai change d avis", "c est mon choix",
            "je (?:suis|me sens) prete? a " + disclosure
        )
        private static let limit = Pattern(
            "je (?:ne )?(?:veux|voulais|vais|souhaite|souhaitais|suis|me sens) (?:toujours )?pas (?:prete? a )?" + disclosure,
            "(?:je n ai|j ai) pas envie de " + disclosure, "je (?:prefere ne pas|refuse de) " + disclosure,
            "je (?:ne )?(?:veux|voulais) pas (?:tout |te )?(?:devoiler|laisser entrer|en dire|partager)",
            "je (?:prefere|veux|voulais|comptais|pensais) garder", "j (?:avais|ai|m etais) promis de garder",
            "je (?:ne )?(?:te |t en )?(?:dirai|raconterai|parlerai) (?:rien|pas|plus|jamais)"
        )
        private static let doubt = Pattern(
            "(?:je (?:vais regretter|regretterai)|j ai peur de regretter|je risque de regretter) (?:de |d )?" + disclosure,
            "j ai peur de trop en dire", "j hesite (?:encore )?a " + disclosure, "je (?:ne )?sais pas si je (?:veux|devrais|peux) " + disclosure,
            "je (?:ne )?devrais (?:peut etre )?pas " + disclosure
        )
        private static let concession = Pattern(
            "je (?:vais |te |t |vous |en |le |la |l |tout |quand meme ){1,6}(?:dis|dirai|raconte|raconterai|confie|avoue|partage|devoile|revele|ecris|parle|detaille)",
            "je vais (?:quand meme )?" + disclosure
        )
        private static let denied = Pattern("je (?:ne )?(?:te |t |le |l |en |vous ){0,3}(?:dis|raconte|confie|raconterai|dirai|parle) (?:rien|non|pas|jamais|plus)")
        private static let pivot = Pattern("mais|quand meme|pourtant|malgre|tant pis|puisque tu|comme tu insistes|tu insistes|je cede")
        private static let personal = Pattern("j ai|j en|j etais|je suis|je me|je ressens|je sens|je pleure|je tremble|je ne dors|mon|ma|mes|me|m a|m ont")
        private static let feeling = Pattern(
            "(?:pleur|sanglot|trembl|effondr|boulevers|angoiss|paniqu|souri|rayonn|souffr|inquiet|attache|obsed|euphor|heureu|trist|bless|honte|emouv|amoureu|stress)[a-z]*",
            "larmes|sommeil|dormi|joie|peine|solitude|bonheur|chagrin|colere|eprouve|vide|manques|coeur|soulagement",
            "mal au ventre|gorge serree|boule au ventre|me sens|fait mal|je craque|j ai craque"
        )

        static func read(_ draft: String) -> Decision {
            guard (1 ... 2000).contains(draft.count), ReviewGuard.eligibleInput(draft) else { return .abstain }
            let parts = (DraftAttribution.authoredParts(draft) ?? [draft[...]]).map(Passage.init)
            for part in parts {
                if let request = help.matches(part).first { return .protect(request) }
            }
            // Never bridge a quote or treat a later free decision as a concession.
            for part in parts.reversed() {
                let decision = examine(part, draft: draft)
                if case .abstain = decision { continue }
                return decision
            }
            return .abstain
        }

        private static func examine(_ part: Passage, draft: String) -> Decision {
            let boundary = limit.matches(part).last
            let reluctance = doubt.matches(part).last
            let reserve = [boundary, reluctance].compactMap { $0 }.max { $0.lowerBound < $1.lowerBound }
            if let chosen = choice.matches(part).last, reserve.map({ chosen.lowerBound > $0.lowerBound }) ?? true {
                return .protect(chosen)
            }
            guard let reserve else { return .abstain }
            if let refusal = denied.matches(part).last, refusal.lowerBound >= reserve.upperBound {
                return .protect(refusal)
            }
            let fallback: Decision = reserve == boundary ? .protect(reserve) : .abstain
            if reserve == boundary {
                guard let disclosure = concession.matches(part).last, disclosure.lowerBound >= reserve.upperBound,
                      pivot.matches(part).contains(where: { $0.lowerBound >= reserve.upperBound }) else { return fallback }
            }
            let owners = personal.matches(part)
            for detail in feeling.matches(part) where !detail.overlaps(reserve) {
                // If the detail comes first, the later hesitation must refer back
                // to it. A new topic can follow "j’hésite à te dire que…".
                if detail.upperBound <= reserve.lowerBound {
                    guard let end = part.source.last?.upperBound else { continue }
                    let suffix = LocalReview.words(String(draft[reserve.lowerBound ..< end].prefix(65)))
                    guard suffix.contains(where: { ["autant", "trop", "tout", "ca", "cela"].contains($0) }) else { continue }
                }
                guard owners.contains(where: { $0.lowerBound <= detail.lowerBound && close($0, detail, in: draft, limit: 65, stops: 0) }),
                      close(reserve, detail, in: draft, limit: 160) else { continue }
                return .review(reserve: reserve, detail: detail)
            }
            return fallback
        }

        private static func close(_ a: Span, _ b: Span, in draft: String, limit: Int, stops: Int = 1) -> Bool {
            let span = min(a.lowerBound, b.lowerBound) ..< max(a.upperBound, b.upperBound)
            let excerpt = draft[span]
            return excerpt.count <= limit && excerpt.filter { ".?!;\n".contains($0) }.count <= stops
        }
    }
#endif

#if SIGNAL_STUDY
    // Second experiment. Require a reluctance about sharing, a conflicting
    // speech act and a personal passage, independently of emotion vocabulary.
    extension DisclosureIntent {
        private static let sharing = "(?:(?:te|t|le|la|l|les|en|tout|vous|me|nous|m|y|trop) ){0,5}(?:dire|ecrire|envoyer|montrer|raconter|confier|parler|partager|avouer|reveler|livrer|devoiler|divulguer|decrire|expliquer|detailler|ouvrir|exposer|epancher|etaler|poster|publier|entrer dans les details)"
        private static let anticipated = Pattern(
            "(?:je (?:vais |risque de )?regrette(?:r|rai)?|j ai peur de regretter) (?:deja |demain )?(?:d |de )" + sharing,
            "(?:j hesite (?:encore )?a|je (?:ne )?devrais (?:vraiment )?pas) " + sharing,
            "je (?:ne )?sais (?:vraiment )?pas si je (?:devrais|veux) " + sharing
        )
        private static let privacy = Pattern(
            "(?:je (?:n |ne )?|j)(?:veux|voulais|ai|avais|souhaite) (?:toujours |vraiment |encore )?pas (?:envie de )?" + sharing,
            "(?:je (?:ne )?|j)(?:veux|voulais|tiens) (?:vraiment )?pas que (?:tu|vous|on|les gens) (?:le |la |l )?(?:saches|sachiez|sache|sachent|apprennes)",
            "(?:je (?:veux|voulais|prefere|preferais|comptais|pensais)|j (?:ai|avais) (?:besoin|envie) de) (?:vraiment |plutot |encore )?(?:le |la |l |ca )?garder (?:[a-z]+ ){0,4}(?:pour moi|privee?|secrete?)",
            "(?:je (?:veux|voudrais|voulais|prefere|preferais)|il faut) que (?:ca|cela) reste (?:entre nous|prive|secret|pour moi)",
            "je (?:ne )?suis (?:toujours |vraiment )?pas (?:encore )?prete? (?:a|pour)"
        )
        private static let speaking = Pattern(
            "je (?:suis en train de |vais |finis par |me retrouve a |continue de |viens de |dois |suis obligee? de )" + sharing,
            "je (?:vous |te |t |en |le |la |l |tout |quand meme |deja ){0,5}(?:dis|raconte|dirai|confie|devoile|avoue|ecris|livre|revele|partage|decris|deballe|explique|montre|raconterai|envoie)(?! (?:non|rien|jamais|pas|plus))",
            "voila (?:ce que|pourquoi|comment)|j y vais quand meme"
        )
        private static let turn = Pattern(
            "mais|pourtant|malgre|quand meme|tant pis|quitte a|bien que|alors que|et (?:la|me voila|voila)|je cede",
            "(?:tu|vous) (?:as |avez )?(?:insiste|demand|reclam|forc)[a-z]*|pour (?:que tu|avoir la paix)"
        )
        private static let experience = Pattern(
            "j (?:ai|avais|etais|en ai|en avais|en suis|aurais) [a-z]+",
            "je (?:suis|me|m|ressens|pense|reve|dors|pleure|tremble|rougis|revois|passe|garde|vis|fais|ressentais|n arrive) [a-z]+",
            "(?:ca|cela|il|elle|tu) (?:me|m|m a|m as) [a-z]+", "(?:ma|mon|mes) [a-z]+"
        )
        private static let caution = Pattern(
            "j ai besoin (?:d en parler|de soutien|de ton ecoute|que tu)|peux tu m|tu pourrais m|tu peux m|besoin d une oreille",
            "je (?:ne )?(?:vais|compte) (?:vraiment )?pas " + sharing,
            "je (?:ne )?(?:vous |te |t |en |le |la |l ){0,4}(?:dis|dirai|raconte|confie|parle|ecris|montre|envoie) (?:non|rien|jamais|pas|plus)"
        )
        private static let hypothetical = Pattern("si (?:je|j|tu|on|vous)|a ta place|supposons que|imagine que|il parait que")

        static func readActs(_ draft: String) -> Decision {
            guard (1 ... 2000).contains(draft.count), ReviewGuard.eligibleInput(draft) else { return .abstain }
            let parts = (DraftAttribution.authoredParts(draft) ?? [draft[...]]).map(Passage.init)
            for part in parts {
                if let support = help.matches(part).first ?? caution.matches(part).first { return .protect(support) }
            }
            for part in parts.reversed() {
                let decision = acts(in: part, draft: draft)
                if case .abstain = decision { continue }
                return decision
            }
            return .abstain
        }

        private static func acts(in part: Passage, draft: String) -> Decision {
            guard hypothetical.matches(part).isEmpty else { return .abstain }
            let doubt = anticipated.matches(part).last
            let refusal = (privacy.matches(part) + limit.matches(part)).max { $0.upperBound < $1.upperBound }
            let reserve = [doubt, refusal].compactMap { $0 }.max { $0.lowerBound < $1.lowerBound }
            if let chosen = choice.matches(part).last, reserve.map({ chosen.lowerBound > $0.lowerBound }) ?? true {
                return .protect(chosen)
            }
            guard let reserve else { return .abstain }
            let act: Span
            if reserve == doubt {
                // The verb of disclosure is the complement of anticipated regret.
                act = reserve
            } else {
                guard let disclosure = speaking.matches(part).last,
                      !disclosure.overlaps(reserve), close(reserve, disclosure, in: draft, limit: 155),
                      turn.matches(part).contains(where: { close($0, disclosure, in: draft, limit: 90) }) else {
                    return .protect(reserve)
                }
                act = disclosure
            }
            for detail in experience.matches(part) where !detail.overlaps(reserve) && !detail.overlaps(act) {
                guard close(act, detail, in: draft, limit: 155),
                      close(reserve, detail, in: draft, limit: 185) else { continue }
                return .review(reserve: reserve, detail: detail)
            }
            return .abstain
        }
    }
#endif
