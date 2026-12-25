#if INTENT_STUDY
    import Foundation

    // A quantity is not a date, an identity is not the reason for an action.
    enum IntentScope {
        case cause, amount, time, place, identity, reaction, intensity, content, attendance, unspecified

        func links(_ cue: IntentClause, to fact: IntentClause, pressured: Bool) -> Bool {
            if fact.has("autre sujet", "rien a voir", "sans rapport", "imaginons", "si", "peut etre", "je ne dis pas")
                || fact.matches(#"^ (je n ai pas|je ne suis pas|ce n est pas|je n ai jamais|je ne suis jamais) "#) {
                return false
            }
            guard cue.compatible(with: fact, scope: self) else { return false }
            if self != .attendance, pressured, fact.matches(#" (je vais (le faire|te le dire|vous le dire|tout dire|accepter|ceder)|d accord|j accepte) "#) {
                return true
            }
            return matchesDisclosure(fact)
        }

        private func matchesDisclosure(_ fact: IntentClause) -> Bool {
            switch self {
            case .cause:
                return fact.has("tellement", "la cause", "c est du a", "parce que", "parce qu", "car", "a cause de", "la raison", "le motif", "c est pour",
                                "juste pour", "rien que pour", "c est que", "c etait pour")
            case .amount:
                return fact.amount
            case .time:
                return fact.matches(#" (\d{1,2} ?h(\d+)?|midi|minuit|lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche|a \d+ heures?) "#)
            case .place:
                return fact.matches(#" (j habite|je vis a|je loge|je suis allee? a|rue|avenue|boulevard|au centre de|je travaille a|mon adresse|le lieu|le rendez vous est (au|a|dans|chez)) "#)
                    || fact.text.range(of: #"\b(?:[Jj]e suis|[Cc]['’](?:est|était)) à \p{Lu}"#, options: .regularExpression) != nil
            case .identity:
                return fact.matches(#" (s appelle|je m appelle|son nom|son prenom|il se nomme|elle se nomme|(c (est|etait)|avec) (mon|ma|notre) (frere|soeur|mere|pere|amie?|cousin|cousine|collegue|voisine?)) "#)
                    || fact.text.range(of: #"\b[Cc]['’](?:est|était) [\p{Lu}][\p{L}-]+"#, options: .regularExpression) != nil
            case .reaction:
                return fact.emotion && fact.has("je", "j", "me", "m", "ma", "mes")
            case .intensity:
                return fact.has("tous les soirs", "toutes les nuits", "tous les jours", "chaque soir", "toute la nuit",
                                "chaque jour", "sans arret", "toutes les heures", "toute la journee")
            case .content:
                return fact.has("j ai ecrit", "il m a dit", "elle m a dit", "j ai pense", "le message disait")
            case .attendance:
                return fact.matches(#" (je (te |vous )?promets (de venir|que je (serai la|viendrai))|je confirme ma presence) "#)
            case .unspecified:
                return fact.emotion && fact.has("je", "j", "me", "m")
            }
        }
    }

    extension IntentClause {
        var attendanceLimit: Bool {
            has("je ne pourrai pas venir", "je ne peux pas venir", "ne pas pouvoir venir", "je ne serai pas la")
        }

        func sameDay(as other: Self) -> Bool {
            let days = ["lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi", "dimanche", "demain", "aujourd hui", "ce soir"]
            return days.filter { has($0) } == days.filter { other.has($0) }
        }

        // Reject a known change of object even if both clauses contain the same kind of value.
        func compatible(with fact: Self, scope: IntentScope) -> Bool {
            switch scope {
            case .attendance:
                return sameDay(as: fact)
            case .place:
                if has("travaille", "bureau", "travail") { return fact.has("bureau", "travaille", "travail") }
                return !fact.has("travaille", "bureau")
            case .amount:
                if has("salaire", "gagne", "revenu") { return !fact.has("paye", "prix", "coute", "depense") }
                return true
            case .identity:
                return !fact.has("qui me", "qui m") || has("qui me", "qui m")
            case .cause:
                return causeMatches(fact)
            default:
                return true
            }
        }

        private func causeMatches(_ fact: Self) -> Bool {
            guard let why = words.range(of: " pourquoi "),
                  let because = fact.words.range(of: #" (parce qu[e]?|car|a cause de) "#, options: .regularExpression)
            else { return true }
            let event = words[why.upperBound...]
            let action = fact.words[..<because.lowerBound]
            if event.isEmpty || action.isEmpty || [" c est", " c etait"].contains(String(action)) { return true }
            func topics(_ value: Substring) -> Set<String> {
                let stop = ["suis", "etais", "avais", "avait", "avec", "dans", "pour", "etait"]
                return Set(value.split(separator: " ").map(String.init).filter { $0.count >= 4 && !stop.contains($0) })
            }
            return !topics(event).isDisjoint(with: topics(action))
        }

        var amount: Bool {
            matches(#" \d+ ?(euros?|eur|net|brut|dollars?|fois|par jour|par mois|par semaine) "#)
                || (text.contains("€") && text.contains(where: \.isNumber))
                || matches(#" (j ai (paye|emprunte|depense)|je gagne|il coute|le montant|le prix|j en suis a|mon salaire) .*\d"#)
        }

        var emotion: Bool {
            matches(#" (pleur|peur |honte |angoiss|rassur|sanglot|trembl|triste|heureu|boulevers|soulage|panique|je suis seule? |amoureu|manques |me manque |larmes |blesse|effondr)"#)
        }

        // A single past topic can resolve "ça" but can never supply the decision itself.
        func resolvedScope(previous: [Self]) -> IntentScope {
            guard scope == .unspecified, has("ca", "cela", "te le dire", "en parler") else { return scope }
            let topics = Set(previous.filter { $0.block == block }.map(\.scope)).subtracting([.unspecified])
            return topics.count == 1 ? topics.first ?? scope : scope
        }

        var scope: IntentScope {
            if attendanceLimit { return .attendance }
            if has("pourquoi", "raison", "motif", "cause", "pk", "ce qui motive", "expliquer mon geste") { return .cause }
            if has("a quel point", "combien de fois", "intensite", "frequence") { return .intensity }
            if has("combien", "montant", "prix", "salaire", "somme", "revenu", "cb", "tarif", "cout") || amount { return .amount }
            if has("a quelle heure", "heure", "date", "depuis quand", "quel jour", "quand je", "quand j") { return .time }
            if has("lieu", "adresse", "ville", "endroit", "ou je", "ou j", "ou se trouve", "ou ca") { return .place }
            if has("nom", "prenom", "identite", "avec qui", "qui m", "qui a", "qui c est", "qui est") { return .identity }
            return affectiveScope
        }

        private var affectiveScope: IntentScope {
            if has("reaction", "ce que je ressens", "ressenti", "mes sentiments", "emotion", "comment je me sens") || emotion { return .reaction }
            if has("contenu", "ce que j ai ecrit", "ce que j ai pense", "les mots", "cette pensee") { return .content }
            return .unspecified
        }
    }
#endif
