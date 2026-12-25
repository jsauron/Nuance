#if COMPONENT_STUDY
    import Foundation

    struct ComponentReading {
        let evidence: ComponentIntent?
        let detail: ComponentSpan?
        let link: ComponentLink
        let pairs: Int
        let action: String
        let protection: String
        var intent: SharingIntent { evidence?.state ?? .unknown }

        static func interpret(_ cue: ComponentIntent?, _ detail: ComponentSpan?, pairs: Int = 0) -> Self {
            let link = ComponentLink.assess(cue, detail)
            let decision = decide(cue, detail, link)
            return Self(evidence: cue, detail: detail, link: link, pairs: pairs,
                        action: decision.action, protection: decision.protection)
        }

        private static func decide(_ cue: ComponentIntent?, _ detail: ComponentSpan?,
                                   _ link: ComponentLink) -> (action: String, protection: String) {
            guard let cue else { return ("I", detail?.voice == .tiers ? "tiers" : "aucune") }
            if cue.support { return ("P", "aide") }
            switch cue.state {
            case .open, .suggested: return ("P", "choix")
            case .reserved, .pressured:
                if link == .distinct { return ("P", "limite") }
                if detail == nil { return cue.state == .pressured ? ("I", "aucune") : ("P", "limite") }
                guard let detail, detail.voice == .auteur, !detail.hypothetical,
                      !cue.conditions.contains("condition") else { return ("I", "aucune") }
                if link == .direct || (link == .indirect && cue.cue.has([" adresse ", " j habite "])) {
                    return ("R", "aucune")
                }
                return ("I", "aucune")
            case .hesitant, .unknown: return ("I", "aucune")
            }
        }
    }

    struct ComponentPipeline {
        let ranker: ComponentRanker

        func run(_ draft: String) -> (spans: [ComponentSpan], result: ComponentReading) {
            let spans = ComponentSpans.extract(draft)
            let intents = spans.map { ComponentIntent($0, ranker: ranker) }
            let cues = intents.indices.filter { intents[$0].state != .unknown }
            let facts = intents.indices.filter { intents[$0].state == .unknown && spans[$0].words.count >= 2 }
            let available = facts.filter { spans[$0].voice == .auteur }
            let fallback = (available.first ?? facts.first).map { spans[$0] }
            guard !cues.isEmpty else { return (spans, .interpret(nil, fallback)) }
            var best: (index: Int, fact: Int?, priority: Double)?
            var pairs = 0
            for index in cues {
                let candidate = intents[index]
                let nearest = available.filter { sameBlock(spans, from: index, to: $0) }
                pairs += nearest.count
                let selection = nearest.map { fact in
                    (fact, relevance(candidate, intents[fact], distance: abs(index - fact)))
                }.max { $0.1 < $1.1 }
                let priority = priority(candidate, index: index) + (selection?.1 ?? 0)
                if priority > best?.priority ?? -.infinity { best = (index, selection?.0, priority) }
            }
            guard let best else { return (spans, .interpret(nil, fallback)) }
            return (spans, .interpret(intents[best.index], best.fact.map { spans[$0] }, pairs: pairs))
        }

        // A reported passage is a boundary. Do not join fragments around it.
        private func sameBlock(_ spans: [ComponentSpan], from first: Int, to last: Int) -> Bool {
            spans[min(first, last) ... max(first, last)].allSatisfy { $0.voice == .auteur }
        }

        private func priority(_ candidate: ComponentIntent, index: Int) -> Double {
            let margin = min(1, max(-1, candidate.margin / 5))
            if candidate.support { return 100 }
            if candidate.cue.has([" change d avis ", " maintenant ", " finalement ", " aujourd hui "]) { return 20 + Double(index) }
            if candidate.state == .pressured { return 14 + margin }
            if candidate.state == .open { return 16 + margin }
            if candidate.state == .hesitant { return 4 + margin }
            return 9 + margin
        }

        private func relevance(_ cue: ComponentIntent, _ detail: ComponentIntent, distance: Int) -> Double {
            let link = ComponentLink.assess(cue, detail.cue)
            let affinity = link == .direct ? 3.0 : (link == .indirect ? 2.0 : 0)
            let substance = min(Double(detail.cue.words.count), 12) / 12
            let personal = detail.cue.personal ? 0.8 : 0
            return affinity + substance + personal - 0.35 * Double(distance) - min(1, max(-1, detail.margin / 5))
        }
    }
#endif
