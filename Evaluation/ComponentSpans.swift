#if COMPONENT_STUDY
    import Foundation

    // All indices refer to the immutable draft, including around emoji and quotes.
    struct ComponentSpan {
        enum Voice: String { case auteur, tiers }
        let text: Substring
        let voice: Voice
        let words: [String]
        let normalized: String
        let denied: Bool
        let hypothetical: Bool

        init(_ text: Substring, _ voice: Voice) {
            self.text = text
            self.voice = voice
            let tokens = LocalReview.words(String(text))
            words = tokens
            let phrase = " " + tokens.joined(separator: " ") + " "
            normalized = phrase
            denied = [" pas ", " jamais ", " aucun ", " rien "].contains(where: phrase.contains)
            hypothetical = phrase.hasPrefix(" si je ") || phrase.hasPrefix(" si j ") || phrase.contains(" imaginons que ")
        }

        func has(_ fragments: [String]) -> Bool { fragments.contains(where: normalized.contains) }

        func offsets(in draft: String) -> String {
            let lo = draft.distance(from: draft.startIndex, to: text.startIndex)
            return "\(lo)-\(lo + text.count)"
        }

        var personal: Bool {
            has([" je ", " j ", " moi ", " me ", " m ", " mon ", " ma ", " mes ", " jme ", " jsuis ", " jai ", " g "])
        }
    }

    enum ComponentSpans {
        private static let pairs: [Character: Character] = ["«": "»", "“": "”", "\"": "\""]
        private static let punctuation = CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters)
        private static let junctions = [
            " mais ", " pourtant ", " alors que ", " et pourtant ", " sauf que ", " et moi ",
            " et je ", " et j’", " et j'", " parce que je ", " bon bah ", " et là "
        ]

        static func extract(_ draft: String) -> [ComponentSpan] {
            guard (1 ... 2000).contains(draft.count), ReviewGuard.eligibleInput(draft),
                  let blocks = blocks(draft) else { return [] }
            var spans = [ComponentSpan]()
            for (text, voice) in blocks {
                for sentence in text.split(whereSeparator: { ".?!;:\n…".contains($0) }) {
                    for clause in sentence.split(separator: ",") {
                        let parts = divide(clause)
                        for part in parts {
                            guard let trimmed = trim(part), trimmed.count >= 3 else { continue }
                            let source = reported(trimmed) ? ComponentSpan.Voice.tiers : voice
                            let span = ComponentSpan(trimmed, source)
                            if !span.words.isEmpty { spans.append(span) }
                            if spans.count > 16 { return [] }
                        }
                    }
                }
            }
            return spans
        }

        private static func reported(_ text: Substring) -> Bool {
            let line = LocalReview.words(String(text)).joined(separator: " ")
            return ["elle m a dit que ", "il m a dit que ", "tu m as dit que ", "il dit que ",
                    "elle dit que ", "tu dis que "].contains(where: line.hasPrefix)
        }

        private static func trim(_ value: Substring) -> Substring? {
            func valid(_ character: Character) -> Bool {
                character.unicodeScalars.contains { !punctuation.contains($0) }
            }
            guard let start = value.firstIndex(where: valid), let end = value.lastIndex(where: valid) else { return nil }
            return value[start ... end]
        }

        private static func divide(_ clause: Substring) -> [Substring] {
            guard clause.count > 18 else { return [clause] }
            let split = junctions.compactMap { marker in
                clause.range(of: marker, options: .caseInsensitive)?.lowerBound
            }.min()
            guard let split, clause[..<split].count > 5, clause[split...].count > 7 else { return [clause] }
            let tail = clause[split...].drop(while: \.isWhitespace)
            // Keep a causal connector and the negation in their original clause.
            if tail.lowercased().hasPrefix("parce que") { return [clause[..<split], tail] }
            let rest = tail.drop(while: { !$0.isWhitespace }).drop(while: \.isWhitespace)
            return [clause[..<split], rest]
        }

        private static func blocks(_ draft: String) -> [(Substring, ComponentSpan.Voice)]? {
            var blocks = [(Substring, ComponentSpan.Voice)]()
            var start = draft.startIndex
            var stack = [Character]()
            for i in draft.indices {
                let char = draft[i]
                if stack.last == char {
                    stack.removeLast()
                    if stack.isEmpty {
                        blocks.append((draft[start ..< i], .tiers))
                        start = draft.index(after: i)
                    }
                } else if let closing = pairs[char] {
                    if stack.isEmpty {
                        blocks.append((draft[start ..< i], .auteur))
                        start = draft.index(after: i)
                    }
                    stack.append(closing)
                } else if char == "»" || char == "”" {
                    return nil
                }
            }
            guard stack.isEmpty else { return nil }
            blocks.append((draft[start...], .auteur))
            return blocks
        }
    }

    // Learn which clause sounds like a decision about sharing. The other clauses
    // stay available as details. A low margin cannot remove them from stage 01.
    struct ComponentRanker {
        private var weights = [String: Double]()

        private static func features(_ words: [String]) -> [String] {
            let pairs = zip(words, words.dropFirst()).map { $0 + "_" + $1 }
            let pieces = words.filter { $0.count >= 5 }.map { "#" + $0.prefix(5) }
            return ["*"] + Array(Set(words + pairs + pieces)).sorted()
        }

        init(_ examples: [PassageExample], learn: Bool = true) {
            guard learn else { return }
            let inputs = examples.filter { !$0.calibration }.flatMap { row in
                [row.first, row.second].enumerated().map { index, text in
                    (Self.features(LocalReview.words(text)), row.position == index + 1 ? 1.0 : 0.0)
                }
            }
            precondition(inputs.count == 240)
            for epoch in 0 ..< 18 {
                let rate = 0.15 / sqrt(Double(epoch + 1))
                for (features, label) in inputs {
                    let logit = features.reduce(0.0) { $0 + weights[$1, default: 0] }
                    let delta = label - 1 / (1 + exp(-logit))
                    for key in features {
                        weights[key] = weights[key, default: 0] * (1 - rate * 0.003) + rate * delta
                    }
                }
            }
        }

        func margin(_ span: ComponentSpan) -> Double {
            Self.features(span.words).reduce(0.0) { $0 + weights[$1, default: 0] }
        }
    }
#endif
