#if INTENT_STUDY
    import Foundation

    // Keep indices in the source, including through French elision and decomposed accents.
    struct IntentClause {
        let text: Substring
        let words: String
        let block: Int

        init(_ text: Substring, block: Int) {
            self.text = text
            words = " " + LocalReview.words(String(text)).joined(separator: " ") + " "
            self.block = block
        }

        func has(_ expressions: String...) -> Bool {
            expressions.contains { words.contains(" " + $0 + " ") }
        }

        func matches(_ pattern: String) -> Bool {
            words.range(of: pattern, options: .regularExpression) != nil
        }

        // A quotation is a hard boundary. Don't treat embedded first-person speech as the writer's.
        private static let quotes: [Character: Character] = ["«": "»", "“": "”", "\"": "\""]

        private static func blocks(_ draft: String) -> [Substring]? {
            var pieces = [Substring]()
            var stack = [Character]()
            var start = draft.startIndex
            for i in draft.indices {
                let character = draft[i]
                if character == stack.last {
                    stack.removeLast()
                    if stack.isEmpty { start = draft.index(after: i) }
                } else if let closing = quotes[character] {
                    if stack.isEmpty { pieces.append(draft[start ..< i]) }
                    stack.append(closing)
                } else if character == "»" || character == "”" {
                    return nil
                }
            }
            guard stack.isEmpty, pieces.count <= 8 else { return nil }
            return pieces + [draft[start...]]
        }

        // Split before the revealed fact, never inside a negation or a decimal number.
        private static let separator = try? NSRegularExpression(pattern:
            #"(?i),(?!\d)\s*|\s+(?:mais|pourtant|sauf que|alors que|et pourtant|et là|et moi|et|oups)(?=\s+(?:je\b|j[’']|jveux\b|pas (?:à quel point|mon|ma|son|sa|le|la|où|pourquoi|qui)|puisque tu|tu insistes|tant pis|parce qu|aujourd|finalement|maintenant|en fait|bon|pour\b|c[’']))\s+"#
                + #"|(?<=\bdire)\s+que\s+|(?<=\bconfier)\s+que\s+|(?<=\braconter)\s+que\s+|(?<=\bécris)\s+que\s+|(?<=\bconfie)\s+que\s+"#
                + #"|(?<=\bquestion)\s+(?=j['’]|je )|(?<=\bdemander)\s+(?=j['’]|je )"#
                + #"|\s+(?=(?:juste )?pour (?:que|qu[’'])|(?:aujourd[’']hui|maintenant) (?:je |j[’']))"#)

        private static func split(_ sentence: Substring, in draft: String, block: Int) -> [Self] {
            guard let separator else { return [] }
            let range = NSRange(sentence.startIndex ..< sentence.endIndex, in: draft)
            var start = sentence.startIndex
            var clauses = [Self]()
            func append(_ end: String.Index) {
                let value = draft[start ..< end]
                func word(_ c: Character) -> Bool { c.isLetter || c.isNumber || "€$£".contains(c) }
                guard let lo = value.firstIndex(where: word), let hi = value.lastIndex(where: word) else { return }
                var part = Self(value[lo ... hi], block: block)
                // Keep "Hier, je…" together, including when a topic is fronted.
                if let last = clauses.last, last.introducesPreference {
                    clauses.removeLast()
                    part = Self(draft[last.text.startIndex ... hi], block: block)
                }
                clauses.append(part)
            }
            for match in separator.matches(in: draft, range: range) {
                guard let bounds = Range(match.range, in: draft) else { return [] }
                append(bounds.lowerBound)
                start = bounds.upperBound
            }
            append(sentence.endIndex)
            return clauses
        }

        private var introducesPreference: Bool {
            matches(#"^ (hier|au depart|avant|au debut|aujourd hui|maintenant|finalement|a present|cette fois|pour l instant|en fait|apres reflexion) $"#)
                || matches(#"^ (la (vraie )?(raison|cause)|le (motif|lieu|montant)|son (nom|identite)|qui m) "#)
        }

        private var reported: Bool {
            matches(#" (dit|dis|ecrit|explique|raconte|repete|affirme|pense)( que | qu | $)"#)
                || matches(#"^ (selon |d apres |tu crois que |tu penses que |je ne dis pas que |elle dit |il dit |tu dis )"#)
        }

        static func parse(_ draft: String) -> [Self]? {
            guard (1 ... 2000).contains(draft.count), ReviewGuard.eligibleInput(draft),
                  let pieces = blocks(draft) else { return nil }
            var clauses = [Self]()
            for (block, piece) in pieces.enumerated() {
                for sentence in piece.split(whereSeparator: { ".!?;…\n".contains($0) }) {
                    guard !sentence.drop(while: \.isWhitespace).hasPrefix(">") else { return nil }
                    for section in sentence.split(separator: ":") {
                        if Self(section, block: block).reported {
                            if section.endIndex == piece.endIndex, block < pieces.count - 1 { continue }
                            return nil
                        }
                        clauses += split(section, in: draft, block: block)
                        if clauses.count > 16 { return nil }
                    }
                }
            }
            return clauses.isEmpty ? nil : clauses
        }
    }
#endif
