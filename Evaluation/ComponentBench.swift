#if COMPONENT_STUDY
    import Foundation

    struct ComponentRun {
        static let header = "id|règles|usRègles|volonté|lien|action|protection|indice|détail|paires|extraits|us|sansPoids|volontéSansPoids|lienSansPoids"
        let id: String
        let draft: String
        let spans: [ComponentSpan]
        let result: ComponentReading
        let record: [String]

        private static func micros(_ start: UInt64) -> String {
            String((DispatchTime.now().uptimeNanoseconds - start + 999) / 1000)
        }

        init(id: String, draft: String, pipeline: ComponentPipeline, control: ComponentPipeline) {
            self.id = id
            self.draft = draft
            let start = DispatchTime.now().uptimeNanoseconds
            (spans, result) = pipeline.run(draft)
            let duration = Self.micros(start)
            let baseline = DispatchTime.now().uptimeNanoseconds
            let rules = ReadingCue.local(draft).0 == .neutral ? "S" : "R"
            let ruleDuration = Self.micros(baseline)
            let ablated = control.run(draft).result
            let all = spans.map { $0.voice.rawValue + ":" + $0.offsets(in: draft) }
            record = [
                id, rules, ruleDuration, result.intent.rawValue, result.link.rawValue, result.action,
                result.protection, result.evidence?.cue.offsets(in: draft) ?? "", result.detail?.offsets(in: draft) ?? "",
                String(result.pairs), all.joined(separator: ","), duration,
                ablated.action, ablated.intent.rawValue, ablated.link.rawValue
            ]
        }

        func check(_ saved: [String]) {
            for index in record.indices where index != 2 && index != 11 {
                precondition(saved[index] == record[index], "Divergence \(id) champ \(index)")
            }
            var previous = draft.startIndex
            for span in spans {
                precondition(previous <= span.text.startIndex && span.text.endIndex <= draft.endIndex)
                precondition(draft[span.text.startIndex ..< span.text.endIndex] == span.text)
                previous = span.text.endIndex
            }
        }
    }

    @main enum ComponentBench {
        static func main() throws {
            let measure = CommandLine.arguments.dropFirst().elementsEqual(["--measure"])
            precondition(measure || CommandLine.arguments.count == 1)
            let start = DispatchTime.now().uptimeNanoseconds
            let examples = try PassageExample.load()
            let pipeline = ComponentPipeline(ranker: ComponentRanker(examples))
            let loading = (DispatchTime.now().uptimeNanoseconds - start) / 1000
            let control = ComponentPipeline(ranker: ComponentRanker(examples, learn: false))
            let drafts = try PassageInputs.components()
            let all = drafts.map(\.draft) + examples.map(\.draft)
            precondition(Set(all.map { LocalReview.words($0) }).count == all.count)
            // Finish all autonomous predictions before opening the key or Apple measurements.
            let runs = drafts.map { ComponentRun(id: $0.id, draft: $0.draft, pipeline: pipeline, control: control) }
            ComponentChecks.run(pipeline)
            if measure {
                FileHandle.standardError.write(Data("Lecture et apprentissage · \(loading) µs\n".utf8))
                print(ComponentRun.header)
                for run in runs { print(run.record.joined(separator: "|")) }
                return
            }
            try ComponentReport.run(runs, ranker: pipeline.ranker)
        }
    }
#endif
