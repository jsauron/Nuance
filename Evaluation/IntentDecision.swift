#if INTENT_STUDY
    import Foundation

    // Present tense governs the choice, not the date of an event inside its complement.
    enum Preference {
        case historical, doubt, support, choice, withhold, pressure, conditional, fact
    }

    extension IntentClause {
        private var historical: Bool {
            guard aboutSharing || has("garder", "taire", "j hesitais", "secret", "pour moi") else { return false }
            return matches(#"^ (hier |avant |au depart |au debut |a l epoque |la semaine derniere |autrefois )"#)
                || matches(#"^ (je |j |auparavant je )?(ne )?(voulais|pensais|comptais|hesitais|preferais|jvoulais|avais envie|etais prete?) "#)
        }

        private var support: Bool {
            has("en danger", "besoin d aide", "besoin de toi", "besoin de soutien", "besoin de ton soutien",
                "besoin que tu", "besoin de votre aide", "besoin de ton aide", "aide moi", "appelle moi",
                "reste avec moi", "viens me chercher", "tu peux m aider", "tu peux m appeler", "besoin d en parler",
                "besoin de parler", "peux tu m aider", "tu peux rester", "besoin que vous", "reste en ligne")
        }

        private var pressure: Bool {
            matches(#" (pour (que|qu) (tu|t|vous) (arret|cess|me laiss)|pour (avoir|qu on me fiche) la paix|sinon tu vas|a force d insist|a force de me|je cede|tu m obliges|je me sens oblige|juste pour (ne )?pas te decevoir|tu me forces)"#)
        }

        private var doubt: Bool {
            matches(#" (j hesite|jsp|je me demande si|je (ne )?sais (pas|plus)|je (ne )?suis (pas|plus) sur|je (ne )?suis (pas|plus) sure|peut etre|pas certain|pas certaine) "#)
        }

        private var aboutSharing: Bool {
            matches(#" (dir|dis |parl|confi|partag|racont|devoil|expliqu|revel|avou|sach|connai|montr|donn|ecri|precis|divulgu|mentionn|nomm|decri|abord|indiqu|detail|communic|transmet|cit[er]|envo)"#)
        }

        private var withholding: Bool {
            if matches(#" ((je (prefere|souhaite|tiens a|veux|choisis de)|j ai decide de) (la |le |les )?taire|reste confidentiel|reste confidentielle|restera prive|restera secrete) "#) { return true }
            if matches(#"^ (mais )?pas (mon|ma|son|sa|le|la|ou|pourquoi|qui) "#), scope != .unspecified { return true }
            if has("je prefere attendre", "je garde pour moi", "je garde ca", "je garde le secret", "je tais",
                   "reste mon secret", "reste secret", "ca reste prive", "pas a quel point") { return true }
            if has("garder", "je garde", "reste") && has("pour moi", "secret", "prive", "secrete", "privee") {
                return true
            }
            guard aboutSharing else { return false }
            return matches(#" (je prefere eviter de|pas envie|pas prete?|pas question|je refuse|je regrette|je vais regretter|pas a l aise|plutot ne pas|je prefere (ne )?pas|je souhaite (ne )?pas|je ne (veux|souhaite) plus) "#)
                || matches(#" (je (ne )?(veux|souhaite|peux|peux toujours|tiens|compte)|jveux|je (ne )?(te |vous )?dirai)( [a-z]+){0,2} pas "#)
                || has("je prefere que tu saches pas", "je prefere que tu ne saches pas")
        }

        private var chosen: Bool {
            has("je choisis", "je decide", "j ai decide", "j assume", "je suis prete", "je suis pret",
                "je me sens prete", "je me sens pret", "je maintiens", "je refuse", "je tiens a ma decision",
                "ma reponse reste non", "je suis d accord", "ca me convient", "compromis", "c est mon choix",
                "je ne te promets pas", "je te promets de ne pas")
                || (aboutSharing && matches(#" (envie|je (veux|prefere|souhaite|tiens)|besoin|content|contente|me plait|me soulage|fait du bien|ferait du bien|je peux|je suis libre) "#))
        }

        private var delayed: Bool {
            aboutSharing && matches(#" (demain|plus tard|un autre jour|en personne|de vive voix|en face|quand on se verra|apres demain) "#)
                && !has("ce qui se passe demain", "de demain")
        }

        private var liftsReserve: Bool {
            matches(#" (regrette(rais)? de (ne )?pas|je (ne )?regrette pas|je (ne )?veux plus (te |vous )?(le |la |les )?cacher|plus envie de (te |vous )?(cacher|garder)) "#)
        }

        var preference: Preference {
            if support { return .support }
            if historical { return .historical }
            if doubt { return .doubt }
            if pressure { return .pressure }
            if liftsReserve { return .choice }
            if has("j ai change d avis") && !chosen && !withholding { return .doubt }
            if has("si", "a condition", "uniquement si", "seulement si", "sauf si") { return .conditional }
            if withholding || delayed || attendanceLimit { return .withhold }
            if chosen { return .choice }
            return .fact
        }
    }

    enum CurrentIntent {
        static func read(_ draft: String) -> IntentReading {
            guard let clauses = IntentClause.parse(draft) else { return .abstain }
            let groups = Dictionary(grouping: clauses, by: \.preference)
            if groups[.support] != nil { return .preserve }
            if groups[.doubt] != nil { return .abstain }
            let sharing = groups[.choice] ?? []
            let reserves = groups[.withhold] ?? []
            let pressure = groups[.pressure] ?? []
            if reserves.isEmpty {
                if !sharing.isEmpty { return pressure.isEmpty ? .preserve : .abstain }
                return groups[.conditional] == nil ? .abstain : .preserve
            }
            guard groups[.conditional] == nil else { return .abstain }
            return compare(reserves, groups: groups)
        }

        private static func compare(_ reserves: [IntentClause], groups: [Preference: [IntentClause]]) -> IntentReading {
            let facts = groups[.fact] ?? []
            for cue in reserves {
                let scope = cue.resolvedScope(previous: groups[.historical] ?? [])
                let otherChoices = (groups[.choice] ?? []).filter { $0.block == cue.block }
                if otherChoices.contains(where: { $0.scope == scope || scope == .unspecified }) { return .abstain }
                let pressured = groups[.pressure]?.contains { $0.block == cue.block } == true
                let matches = facts.filter { fact in
                    fact.block == cue.block && scope.links(cue, to: fact, pressured: pressured)
                }
                if matches.count > 1 { return .abstain }
                if let fact = matches.first { return .review(cue.text, fact.text) }
            }
            if facts.isEmpty || facts.allSatisfy({ $0.scope != .unspecified }) { return .preserve }
            return .abstain
        }
    }
#endif
