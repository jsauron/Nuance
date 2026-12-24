#if SIGNAL_STUDY
    import Foundation

    extension Benchmark {
        struct Disclosure {
            let id: String
            let group: String
            let label: String
            let draft: String
        }

        static func disclosures(excluding previous: Set<String>) throws -> [Disclosure] {
            let data = try String(contentsOfFile: "Evaluation/DisclosureD01.txt", encoding: .utf8)
            let rows = data.split(whereSeparator: \.isNewline)
            precondition(rows.first == "id|groupe|avis1|avis2|brouillon" && rows.count == 19)
            var seen = previous
            let samples = rows.dropFirst().enumerated().map { offset, row in
                let fields = row.components(separatedBy: "|")
                let id = String(format: "X%02d", offset + 1)
                precondition(fields.count == 5 && fields[0] == id, id)
                precondition(fields[2 ... 3].allSatisfy { ["R", "P", "I"].contains($0) }, id)
                let key = normalized(fields[4])
                precondition(!key.isEmpty && fields[4].count <= 2000 && seen.insert(key).inserted, id)
                let label = fields[2] == fields[3] ? fields[2] : "?"
                return Disclosure(id: id, group: fields[1], label: label, draft: fields[4])
            }
            for group in ["A", "B", "C", "D", "E", "F"] {
                precondition(samples.filter { $0.group == group }.count == 3)
            }
            let disagreements = samples.filter { $0.label == "?" }.count
            print("L04c · 18 brouillons D01 · désaccords", disagreements)
            return samples
        }
    }

    // Only the draft is passed to the frozen predictor. Never train on this probe.
    enum DisclosureStudy {
        struct Counts {
            var hits = 0
            var misses = 0
            var protectedAlerts = 0
            var ambiguousAlerts = 0

            mutating func record(_ label: String, alert: Bool) {
                switch label {
                case "R" where alert: hits += 1
                case "R": misses += 1
                case "P" where alert: protectedAlerts += 1
                case "I" where alert: ambiguousAlerts += 1
                default: break
                }
            }

            func report(_ engine: String, protected: Int, uncertain: Int) {
                let positive = hits + misses
                let visible = hits + protectedAlerts
                print(engine, "· précision sur R/P", visible == 0 ? "indéfinie" : "\(hits)/\(visible)",
                      "· rappel", positive == 0 ? "indéfini" : "\(hits)/\(positive)",
                      "· omissions", misses, "· fausses alertes protégées", protectedAlerts, "/", protected,
                      "· interventions ambiguës", ambiguousAlerts, "/", uncertain)
            }
        }

        static func verifyCounts() {
            var result = Counts()
            for label in ["R", "P", "I", "?"] {
                result.record(label, alert: true)
                result.record(label, alert: false)
            }
            precondition(result.hits == 1 && result.misses == 1)
            precondition(result.protectedAlerts == 1 && result.ambiguousAlerts == 1)
        }

        static func priorTexts(_ groups: [Benchmark.SignalCase]) throws -> Set<String> {
            let known = try groups + Benchmark.protectionPairs()
            var keys = Set(known.map { Benchmark.normalized($0.draft) })
            for name in ["DetectionDevV1", "ContrastsV1", "Scenarios"] {
                let data = try String(contentsOfFile: "Evaluation/" + name + ".txt", encoding: .utf8)
                for row in data.split(whereSeparator: \.isNewline) {
                    for text in row.components(separatedBy: "|").dropFirst() {
                        keys.insert(Benchmark.normalized(text))
                    }
                }
            }
            return keys
        }

        static func run(model: SignalStudy.Classifier, threshold: Double, groups: [Benchmark.SignalCase]) throws {
            verifyCounts()
            let previous = try priorTexts(groups)
            let samples = try Benchmark.disclosures(excluding: previous)
            var base = Counts(), combined = Counts()
            var guarded = 0
            for sample in samples {
                let decision = try SignalStudy.predict(sample.draft, model: model)
                let alert = decision.combined(threshold)
                base.record(sample.label, alert: decision.base)
                combined.record(sample.label, alert: alert)
                if !decision.allowed { guarded += 1 }
                print(sample.id, sample.group, "· règles", decision.base, "· combinaison", alert,
                      "· ajout autorisé", decision.allowed, "· indices", decision.families.sorted())
            }
            let protected = samples.filter { $0.label == "P" }.count
            let uncertain = samples.filter { $0.label == "I" }.count
            base.report("Règles D01", protected: protected, uncertain: uncertain)
            combined.report("Combinaison D01", protected: protected, uncertain: uncertain)
            print("Filtre sur les ajouts", guarded, "/", samples.count)
            try VolitionStudy.run(model: model, threshold: threshold, known: samples, excluding: previous)
        }
    }
#endif
