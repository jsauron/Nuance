#if INTENT_STUDY
    import Foundation

    enum IntentReading {
        case review(Substring, Substring)
        case preserve
        case abstain
    }

    @main enum IntentBench {
        // Match L04f's binary signal. Silence is not a claim that the rules understood the draft.
        private struct Result: Encodable {
            let rules: String
            let verdict: String
            var intent = ""
            var detail = ""

            init(_ draft: String) {
                rules = ReadingCue.local(draft).0 == .neutral ? "préserver" : "alerter"
                switch CurrentIntent.read(draft) {
                case let .review(cue, fact):
                    precondition(cue.endIndex <= fact.startIndex || fact.endIndex <= cue.startIndex)
                    precondition(!cue.isEmpty && !fact.isEmpty)
                    intent = String(cue)
                    detail = String(fact)
                    verdict = "alerter"
                case .preserve: verdict = "préserver"
                case .abstain: verdict = "abstention"
                }
            }
        }

        static func main() throws {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            while let draft = readLine() {
                var output = try encoder.encode(Result(draft))
                output.append(10)
                FileHandle.standardOutput.write(output)
            }
        }
    }
#endif
