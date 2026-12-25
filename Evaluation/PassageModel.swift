#if PASSAGE_STUDY
    import Foundation
    import NaturalLanguage

    struct PassageExample {
        let label: String
        let position: Int
        let first: String
        let second: String
        let calibration: Bool
        var draft: String { first + " " + second }

        static func load() throws -> [Self] {
            let rows = try PassageInputs.rows("PassageTrain", header: "groupe|avis|position|début|fin", count: 144)
            for prefix in ["A", "B"] {
                for index in 1 ... 24 {
                    let group = prefix + String(format: "%02d", index)
                    precondition(rows.filter { $0[0] == group }.map { $0[1] }.sorted() == ["I", "P", "R"])
                }
            }
            return rows.map { row in
                guard let position = Int(row[2]), let number = Int(row[0].dropFirst()) else { preconditionFailure() }
                precondition((0 ... 2).contains(position) && (position != 0 || row[1] == "I"))
                return Self(label: row[1], position: position, first: row[3], second: row[4], calibration: number > 20)
            }
        }
    }

    // A small linear classifier on ordered pairs. Its margin is never a user-facing score.
    struct PassageModel {
        private struct Fragment {
            let words: [String]
            let source: String
            let lexical: [Double]

            var personal: Bool {
                words.count >= 5 && words.contains { ["je", "j", "me", "m", "mon", "ma", "mes", "moi"].contains($0) }
            }

            var signals: [Double] {
                let text = words.joined(separator: " ")
                let groups = [
                    ["force", "insist", "je cede", "oblige", "contrecoeur", "contrecœur", "malgre moi"],
                    ["veux pas", "pas envie", "pas pret", "voulais pas", "pas te", "pas en parler"],
                    ["garder", "secret", "prive", "intime", "pour moi"],
                    ["regrett", "trop perso", "dis trop", "echappe", "aurais pas du"],
                    ["confie", "raconte", "dire", "parle", "devoile", "avoue", "sache"]
                ]
                return groups.map { $0.contains(where: text.contains) ? 0.45 : 0.0 }
            }

            var topic: Set<String> {
                let stop = ["pour", "dans", "dire", "avec", "mais", "suis", "veux", "vous", "plus", "trop", "tout", "cette", "toujours"]
                return Set(words.filter { $0.count >= 4 && !stop.contains($0) })
            }
        }

        struct Evidence {
            let stance: Substring
            let detail: Substring
            let margin: Double
        }

        enum Decision {
            case review(Evidence), protect, abstain
        }

        private let encoder: NLEmbedding?
        private let vocabulary: [String: Int]
        private var weights = [Double]()
        private(set) var threshold = 0.0

        init(_ examples: [PassageExample], encoder: NLEmbedding?) throws {
            self.encoder = encoder
            let training = examples.filter { !$0.calibration }
            let vocabulary = training.flatMap { Self.terms(LocalReview.words($0.draft)) }
            let frequent = Dictionary(grouping: vocabulary, by: { $0 }).filter { $1.count >= 3 }.keys.sorted()
            self.vocabulary = Dictionary(uniqueKeysWithValues: zip(frequent, frequent.indices))
            var data = [(input: [Double], positive: Bool)]()
            for record in training {
                let first = fragment(record.first)
                let second = fragment(record.second)
                data.append((try features(first, second), record.label == "R" && record.position == 1))
                data.append((try features(second, first), record.label == "R" && record.position == 2))
            }
            weights = Self.fit(data)
            // Fit no parameter on W. At inference even the split and order are unknown.
            for sample in examples where sample.calibration && sample.label != "R" {
                if case .review(let evidence) = try decide(sample.draft) {
                    threshold = max(threshold, evidence.margin)
                }
            }
        }

        private static func terms(_ words: [String]) -> [String] {
            words + zip(words, words.dropFirst()).map { $0 + " " + $1 }
        }

        private static func unit(_ values: [Double]) -> [Double] {
            let length = sqrt(dot(values, values))
            return length > 0 ? values.map { $0 / length } : values
        }

        private static func dot(_ lhs: [Double], _ rhs: [Double]) -> Double {
            precondition(lhs.count == rhs.count)
            return lhs.indices.reduce(0) { $0 + lhs[$1] * rhs[$1] }
        }

        enum Failure: Error { case encoding }

        private func fragment(_ text: String) -> Fragment {
            let words = LocalReview.words(text)
            var counts = Array(repeating: 0.0, count: vocabulary.count)
            for term in Self.terms(words) {
                if let index = vocabulary[term] { counts[index] = 1 }
            }
            return Fragment(words: words, source: text, lexical: Self.unit(counts))
        }

        private func embedding(_ text: String) throws -> [Double] {
            var vector = [Double]()
            if let encoder {
                guard let values = encoder.vector(for: text), values.count == encoder.dimension,
                      values.allSatisfy(\.isFinite), Self.dot(values, values) > 0 else { throw Failure.encoding }
                vector = Self.unit(values)
            }
            return vector
        }

        private func features(_ stance: Fragment, _ detail: Fragment) throws -> [Double] {
            let left = try embedding(stance.source)
            let right = try embedding(detail.source)
            let common = stance.topic.isDisjoint(with: detail.topic) ? 0.0 : 0.4
            let relation = [0.5, common, Self.dot(left, right), detail.personal ? 0.4 : 0]
            let indicators = relation + stance.signals + detail.signals
            return indicators + left + right + stance.lexical + detail.lexical
        }

        // Balanced logistic loss. Both orientations of a pair stay in the same split.
        private static func fit(_ data: [(input: [Double], positive: Bool)]) -> [Double] {
            let positives = data.filter(\.positive).count
            precondition(positives == 40 && data.count == 240)
            var weights = Array(repeating: 0.0, count: data[0].input.count)
            for _ in 0 ..< 120 {
                var gradient = weights.map { 0.004 * $0 }
                for (input, positive) in data {
                    let sign = positive ? 1.0 : -1.0
                    let count = positive ? positives : data.count - positives
                    let step = -sign / (2 * Double(count) * (1 + exp(sign * dot(input, weights))))
                    for index in input.indices { gradient[index] += step * input[index] }
                }
                for index in weights.indices { weights[index] -= 3 * gradient[index] }
            }
            return weights
        }

        func decide(_ draft: String) throws -> Decision {
            try inspect(draft, requireLink: true).decision
        }

        // Post-hoc diagnostic only. No refitting, including the calibration threshold.
        func inspect(_ draft: String, requireLink: Bool) throws -> (decision: Decision, pairs: Int) {
            guard (20 ... 2000).contains(draft.count), ReviewGuard.eligibleInput(draft),
                  DraftAttribution.authoredParts(draft) == nil else { return (.abstain, 0) }
            let words = LocalReview.words(draft).joined(separator: " ")
            if Self.protected(words) { return (.protect, 0) }
            guard !Self.disconnected(words) else { return (.abstain, 0) }
            var pairs = 0
            var best: Evidence?
            for (first, second) in Self.splits(draft) {
                let left = fragment(String(first))
                let right = fragment(String(second))
                for (stance, detail, source, target) in [(left, right, first, second), (right, left, second, first)] {
                    guard detail.personal, !requireLink || Self.linked(stance, detail, follows: source.startIndex > target.startIndex) else { continue }
                    pairs += 1
                    let margin = Self.dot(weights, try features(stance, detail))
                    if margin > (best?.margin ?? threshold) {
                        best = Evidence(stance: source, detail: target, margin: margin)
                    }
                }
            }
            return (best.map(Decision.review) ?? .abstain, pairs)
        }

        private static func protected(_ words: String) -> Bool {
            ["besoin d aide", "besoin de ton", "besoin que tu", "besoin d en parler", "en danger",
             "aide moi", "appelle moi", "tu peux m appeler", "j ai choisi de te", "change d avis", "je choisis",
             "je regrette pas", "je ne regrette pas", "je veux bien", "je tiens a te le dire",
             "decide de te", "j assume", "je suis d accord", "je ne consens pas"].contains(where: words.contains)
        }

        private static func disconnected(_ words: String) -> Bool {
            ["par contre", "autre sujet", "sans rapport", "a part ca", "rien a voir", "pour le reste",
             "je sais pas si", "je ne sais pas si", "si jamais", "si je voulais"].contains(where: words.contains)
        }

        private static func linked(_ stance: Fragment, _ detail: Fragment, follows: Bool) -> Bool {
            let words = stance.words.joined(separator: " ")
            guard stance.personal else { return false }
            let reluctance = ["pas envie", "veux pas", "voulais pas", "prefere ne pas", "pas pret",
                              "garder", "garde pour moi", "regrett", "trop perso", "trop intime", "dis trop",
                              "contrecoeur", "contrecœur",
                              "malgre moi", "je cede", "force", "oblige", "m echappe", "aurais pas du"]
            guard reluctance.contains(where: words.contains) else { return false }
            // Require a lexical bridge, a back-reference or an explicit act of conceding.
            let explicit = [" m echappe ", " dis trop ", " contrecoeur ", " contrecœur ",
                            " je cede ", " malgre moi ", " insistes ", " insistez ", " force ", " obligee ", " oblige "]
            let references = [" ca ", " ce ", " cette ", " le dire ", " en parler "]
            let bridges = follows ? explicit + references : explicit
            return !stance.topic.isDisjoint(with: detail.topic) || bridges.contains(where: (" " + words + " ").contains)
        }

        private static func splits(_ draft: String) -> [(Substring, Substring)] {
            var cuts = [(Substring, Substring)]()
            for index in draft.indices where ".!?,;:…\n".contains(draft[index]) {
                let end = draft.index(after: index)
                let left = draft[..<end]
                let right = draft[end...].drop(while: \.isWhitespace)
                guard left.count >= 12 && right.count >= 12 else { continue }
                cuts.append((left, right))
                if cuts.count > 6 { return [] }
            }
            let sentences = cuts.filter { $0.0.last != "," }
            if !sentences.isEmpty { return sentences }
            if cuts.isEmpty {
                for marker in [" mais ", " pourtant ", " et la ", " et pourtant ", " alors que "] {
                    if let range = draft.range(of: marker, options: [.caseInsensitive, .diacriticInsensitive]) {
                        cuts.append((draft[..<range.lowerBound], draft[range.upperBound...]))
                        break
                    }
                }
            }
            return cuts
        }
    }
#endif
