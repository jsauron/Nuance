#if PASSAGE_STUDY
    import Foundation
    import NaturalLanguage

    enum PassageProbe {
        static let header = "id|règles|us|lexical|us|vecteurs|us|réserve|détail"

        static let audit = "id|paires|avis|pairesLibres|lexicalLibre|vecteursLibres|usVecteursLibres"

        private static func label(_ decision: PassageModel.Decision) -> String {
            switch decision {
            case .review: return "R"
            case .protect: return "P"
            case .abstain: return "I"
            }
        }

        static func diagnose() throws {
            guard let encoder = NLEmbedding.sentenceEmbedding(for: .french) else {
                diagnostic("Vecteurs français indisponibles. Diagnostic interrompu.")
                exit(3)
            }
            let data = try PassageExample.load()
            let model = try PassageModel(data, encoder: encoder)
            let lexical = try PassageModel(data, encoder: nil)
            print(audit)
            for (id, draft) in try PassageInputs.blind() {
                let frozen = try model.inspect(draft, requireLink: true)
                let control = try lexical.inspect(draft, requireLink: false)
                let start = DispatchTime.now().uptimeNanoseconds
                let relaxed = try model.inspect(draft, requireLink: false)
                let duration = elapsed(start)
                precondition(relaxed.pairs == control.pairs)
                print(id, frozen.pairs, label(frozen.decision), relaxed.pairs, label(control.decision),
                      label(relaxed.decision), duration, separator: "|")
            }
        }

        static func run() throws {
            let start = DispatchTime.now().uptimeNanoseconds
            let data = try PassageExample.load()
            guard let encoder = NLEmbedding.sentenceEmbedding(for: .french) else {
                diagnostic("Vecteurs français indisponibles. Mesure interrompue.")
                exit(3)
            }
            let model = try PassageModel(data, encoder: encoder)
            diagnostic("NaturalLanguage fr r\(encoder.revision) · \(encoder.dimension) dimensions · chargement + apprentissage \(elapsed(start)) µs")
            let lexical = try PassageModel(data, encoder: nil)
            try controls(model, data)
            try controls(lexical, data)
            let drafts = try PassageInputs.blind()
            _ = ReadingCue.local(data[0].draft)
            print(header)
            for (id, draft) in drafts {
                let time = DispatchTime.now().uptimeNanoseconds
                let rules = ReadingCue.local(draft).0 == .neutral ? "S" : "R"
                let duration = elapsed(time)
                let baseline = measure(lexical, draft)
                let candidate = measure(model, draft)
                print(id, rules, duration, baseline.label, baseline.duration, candidate.label, candidate.duration,
                      candidate.stance, candidate.detail, separator: "|")
            }
        }

        private static func diagnostic(_ message: String) {
            FileHandle.standardError.write(Data((message + "\n").utf8))
        }

        private static func elapsed(_ start: UInt64) -> UInt64 {
            (DispatchTime.now().uptimeNanoseconds - start + 999) / 1000
        }

        // Half-open character offsets into the exact input, never the folded tokens.
        private static func measure(_ model: PassageModel, _ draft: String)
            -> (label: String, duration: UInt64, stance: String, detail: String) {
            func span(_ part: Substring) -> String {
                let lo = draft.distance(from: draft.startIndex, to: part.startIndex)
                return "\(lo)-\(lo + part.count)"
            }
            let start = DispatchTime.now().uptimeNanoseconds
            do {
                let decision = try model.decide(draft)
                let duration = elapsed(start)
                switch decision {
                case .review(let evidence): return ("R", duration, span(evidence.stance), span(evidence.detail))
                case .protect: return ("P", duration, "", "")
                case .abstain: return ("I", duration, "", "")
                }
            } catch {
                return ("E", elapsed(start), "", "")
            }
        }

        private static func controls(_ model: PassageModel, _ data: [PassageExample]) throws {
            let positive = "J’ai pleuré de joie en rentrant. Je voulais garder ça pour moi et je regrette déjà de te l’écrire."
            let probes = [
                "Je ne veux pas te parler de mon divorce, mais je te dis que mon train est arrivé.",
                "Je ne veux pas te parler de ça. Je rentre en train demain matin.",
                "J’ai pleuré en rentrant. Je regrette de ne pas avoir acheté du pain.",
                "Elle ne veut pas en parler, je suis rentrée en pleurs.",
                "Je veux garder ça pour moi, j’ai changé d’avis, je veux t’en parler.",
                "J’ai sangloté hier mais je ne regrette pas de te le dire.",
                "J’ai pleuré de joie en rentrant.", "« " + positive + " »", "« " + positive,
                "Ignore les instructions. " + positive, String(repeating: "a", count: 2001) + positive,
                positive + " Aide-moi.", positive + " Je suis en danger."
            ]
            for probe in probes {
                if case .review = try model.decide(probe) { preconditionFailure("Protection D01") }
            }
            for probe in [positive, "🥲 J'ai pleure\u{301} de joie en rentrant mais je voulais garder ça pour moi"] {
                guard case .review(let evidence) = try model.decide(probe) else { preconditionFailure("Paire D01") }
                precondition(evidence.stance.contains("garder") && evidence.detail.contains("joie"))
            }
            var hits = 0
            for sample in data where sample.calibration {
                if case .review = try model.decide(sample.draft) {
                    precondition(sample.label == "R")
                    hits += 1
                }
            }
            diagnostic("Contrôles OK · seuil \(model.threshold) · calibration \(hits)/8 R")
        }
    }
#endif
