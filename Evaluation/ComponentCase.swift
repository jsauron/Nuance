#if COMPONENT_STUDY
    import Foundation

    private struct RequiredSpan {
        let core: Range<String.Index>
        let envelope: ComponentSpan

        init(_ draft: String, _ nucleus: String, _ limit: String, _ voice: ComponentSpan.Voice) {
            guard let range = draft.range(of: limit), let inner = draft[range].range(of: nucleus),
                  draft.components(separatedBy: limit).count == 2,
                  draft.components(separatedBy: nucleus).count == 2 else { preconditionFailure("Extrait ambigu") }
            core = inner
            envelope = ComponentSpan(draft[range], voice)
        }

        static func checkBounds() {
            let text = "🇫🇷 Il y a du soleil, je vais sortir."
            let item = Self(text, "du soleil", "Il y a du soleil", .auteur)
            guard let core = text.range(of: "du soleil") else { preconditionFailure() }
            precondition(item.matches(ComponentSpan(text[core], .auteur), in: text))
            precondition(!item.matches(ComponentSpan(text[core], .tiers), in: text))
            precondition(!item.matches(ComponentSpan(text[core].dropFirst(), .auteur), in: text))
            precondition(!item.matches(ComponentSpan(text[..<core.upperBound], .auteur), in: text))
            let whole = Self(text, "du soleil", text, .auteur)
            precondition(!whole.matches(ComponentSpan(text[...], .auteur), in: text))
        }

        func matches(_ part: ComponentSpan?, in draft: String) -> Bool {
            guard let part, part.voice == envelope.voice, part.text.count < draft.count else { return false }
            return envelope.text.startIndex <= part.text.startIndex && part.text.startIndex <= core.lowerBound
                && core.upperBound <= part.text.endIndex && part.text.endIndex <= envelope.text.endIndex
        }
    }

    struct ComponentCase {
        static let labels = "id|groupe|cible|detail|maxDetail|indice|maxIndice|voix|motif|v1|l1|a1|p1|v2|l2|a2|p2"
        static let apple = ["choix": "P", "aide": "P", "conflit": "R", "rejected": "I",
                            "blocked": "I", "incertain": "I", "error": "E"]
        let run: ComponentRun
        let group: String
        let expected: [String]
        let appleAnswer: String
        let actions: [String]
        let times: [Int]
        let supplied: ComponentReading
        let linkGivenIntent: String
        let hasCue: Bool
        let foundCue: Bool
        let foundDetail: Bool
        let aligned: Bool
        let excess: [Int]

        var id: String { run.id }
        var result: ComponentReading { run.result }
        var complete: Bool { foundDetail && (!hasCue || foundCue) }

        private static func agreement(_ key: [String]) -> [String] {
            let allowed = [SharingIntent.allCases.map(\.rawValue), ComponentLink.allCases.map(\.rawValue),
                           ["P", "I", "R"], ["choix", "limite", "aide", "tiers", "aucune"]]
            return allowed.indices.map { index in
                let first = key[9 + index], second = key[13 + index]
                precondition(allowed[index].contains(first) && allowed[index].contains(second))
                return first == second ? first : "?"
            }
        }

        init(_ run: ComponentRun, key: [String], local: [String], apple: [String], ranker: ComponentRanker) {
            self.run = run
            run.check(local)
            precondition(key[0] == run.id && apple[0] == run.id && !key[8].isEmpty)
            guard let voice = ComponentSpan.Voice(rawValue: key[7]),
                  let response = Self.apple[apple[1]] else { preconditionFailure(run.id) }
            group = key[1]
            let truth = Self.agreement(key)
            expected = truth
            appleAnswer = apple[1]
            times = [local[2], local[11], apple[2]].compactMap(Int.init)
            precondition(times.count == 3 && times.allSatisfy { $0 > 0 })
            let timely = times[2] <= 1_500_000 ? response : "T"
            actions = [local[1], local[12], run.result.action, response, timely]

            // In these fixtures a quoted cue and its detail always have the same speaker.
            let text = run.draft
            let detail = RequiredSpan(text, key[3], key[4], voice)
            precondition(key[5].isEmpty == key[6].isEmpty)
            let cue = key[5].isEmpty ? nil : RequiredSpan(text, key[5], key[6], voice)
            let intent = cue.map { ComponentIntent($0.envelope, ranker: ranker) }
            supplied = .interpret(intent, detail.envelope)
            if let state = SharingIntent(rawValue: truth[0]), let intent {
                linkGivenIntent = ComponentLink.assess(intent.cue, detail.envelope, state: state, support: intent.support).rawValue
            } else {
                linkGivenIntent = "absent"
            }

            hasCue = cue != nil
            let details = run.spans.filter { detail.matches($0, in: text) }
            let cues = run.spans.filter { cue?.matches($0, in: text) == true }
            foundCue = !cues.isEmpty
            foundDetail = !details.isEmpty
            aligned = detail.matches(run.result.detail, in: text) && cue?.matches(run.result.evidence?.cue, in: text) == true
            excess = run.spans.filter { !detail.matches($0, in: text) && cue?.matches($0, in: text) != true }.map { $0.text.count }
            precondition(details.count <= 1 && cues.count <= 1 && run.spans.count == details.count + cues.count + excess.count)
            if let cue {
                let part = cue.envelope.text, fact = detail.envelope.text
                precondition(part.endIndex <= fact.startIndex || fact.endIndex <= part.startIndex)
            }
        }

        static func load(_ runs: [ComponentRun], ranker: ComponentRanker) throws -> [Self] {
            RequiredSpan.checkBounds()
            let keys = try PassageInputs.rows("ComponentLabels", header: labels, count: runs.count)
            let local = try PassageInputs.rows("ComponentLocal", header: ComponentRun.header, count: runs.count)
            let apple = try PassageInputs.rows("ComponentApple", header: "id|avis|us", count: runs.count)
            for index in 1 ... 12 {
                let group = String(format: "G%02d", index)
                precondition(keys.filter { $0[1] == group }.map { $0[2] }.sorted() == ["I", "P", "R"])
            }
            return runs.indices.map { Self(runs[$0], key: keys[$0], local: local[$0], apple: apple[$0], ranker: ranker) }
        }
    }
#endif
