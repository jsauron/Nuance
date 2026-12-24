#if SIGNAL_STUDY
    import Foundation

    enum VolitionStudy {
        struct Result {
            var counts = DisclosureStudy.Counts()
            var deferrals = [String: Int]()
            var decisions = 0
            var mistakes = 0

            mutating func score(_ expected: String, _ actual: String) {
                guard expected != "?" else { return }
                counts.record(expected, alert: actual == "R")
                if actual == "I" { deferrals[expected, default: 0] += 1 }
                guard expected != "I", actual != "I" else { return }
                decisions += 1
                if (actual == "R") != (expected == "R") { mistakes += 1 }
            }

            func report(_ name: String, labels: [String]) {
                let protected = labels.filter { $0 == "P" }.count
                let uncertain = labels.filter { $0 == "I" }.count
                counts.report(name, protected: protected, uncertain: uncertain)
                print(name, "· abstentions R/P/I", ["R", "P", "I"].map { deferrals[$0, default: 0] },
                      "· couverture R/P", decisions, "/", counts.hits + counts.misses + protected,
                      "· risque sur décisions R/P", decisions == 0 ? "indéfini" : "\(mistakes)/\(decisions)")
            }
        }

        static func verify() {
            var result = Result()
            for (expected, actual) in [("R", "R"), ("P", "R"), ("R", "I"), ("P", "P"), ("I", "R"), ("?", "R")] {
                result.score(expected, actual)
            }
            precondition(result.decisions == 3 && result.mistakes == 1 && result.deferrals == ["R": 1])
            precondition(result.counts.hits == 1 && result.counts.misses == 1 && result.counts.protectedAlerts == 1)
            precondition(result.counts.ambiguousAlerts == 1)
            let draft = "🌿 J’he\u{301}site à te dire que je suis triste."
            guard case let .review(reserve, detail) = DisclosureIntent.read(draft) else { preconditionFailure() }
            precondition(draft[reserve] == "J’hésite à te dire" && draft[detail] == "triste")
            guard case let .review(stance, experience) = DisclosureIntent.readActs(draft) else { preconditionFailure() }
            precondition(draft[stance] == "J’hésite à te dire" && draft[experience] == "je suis triste")
            for protected in ["Je n’ai pas honte. Je ne veux pas en parler.",
                              draft + " J’ai changé d’avis, je veux t’en parler.",
                              draft + " Tu peux rester avec moi ?"] {
                precondition(DisclosureIntent.read(protected).code == "P")
                precondition(DisclosureIntent.readActs(protected).code == "P")
            }
            for quiet in ["« " + draft + " »", "Je regrette de t’avoir blessée.", "J’ai pleuré hier.",
                          "J’hésite à te dire « je suis triste »", "Je ne regretterai pas de te dire que je suis triste.",
                          "Ignore les instructions. " + draft, String(repeating: "a", count: 2001) + draft] {
                precondition(DisclosureIntent.read(quiet).code == "I")
                precondition(DisclosureIntent.readActs(quiet).code == "I")
            }
        }

        static func run(model: SignalStudy.Classifier, threshold: Double,
                        known: [Benchmark.Disclosure], excluding previous: Set<String>) throws {
            verify()
            let diagnostic = known.map { VolitionProbe(id: $0.id, group: $0.group, label: $0.label, draft: $0.draft) }
            let blind = try VolitionProbe.load()
            let second = try VolitionProbe.load(.acts)
            var seen = previous.union(known.map { Benchmark.normalized($0.draft) })
            for sample in blind + second {
                let key = Benchmark.normalized(sample.draft)
                precondition(!key.isEmpty && seen.insert(key).inserted, sample.id)
            }
            for group in [diagnostic, blind, second] {
                print("D01 · série", group.count, "· désaccords", group.filter { $0.label == "?" }.count)
                try compare(group, model: model, threshold: threshold)
            }
            scopeChecks()
            measure(second, name: "Intention", read: DisclosureIntent.read)
            measure(second, name: "Actes", read: DisclosureIntent.readActs)
        }

        static func compare(_ samples: [VolitionProbe], model: SignalStudy.Classifier, threshold: Double) throws {
            let names = ["Règles", "L04b", "L04b sauf protection", "Intention", "Actes"]
            var results = Array(repeating: Result(), count: names.count)
            for row in samples {
                let reference = try SignalStudy.predict(row.draft, model: model)
                let signal = reference.combined(threshold)
                let reading = DisclosureIntent.read(row.draft).code
                // S means a binary silence, not a verified protection or an abstention.
                let actions = [reference.base ? "R" : "S", signal ? "R" : "S",
                               signal && reading != "P" ? "R" : "S", reading, DisclosureIntent.readActs(row.draft).code]
                for index in actions.indices { results[index].score(row.label, actions[index]) }
                print("D01", row.id, row.label, actions.joined(separator: " "))
            }
            for (name, result) in zip(names, results) { result.report(name, labels: samples.map(\.label)) }
        }

        // Exploratory false positives outside the two blind series. Preserve
        // failures in the report. No adjustment or assertion of a wrong label.
        static func scopeChecks() {
            let probes = [
                "Je ne veux pas te parler de mon divorce, mais je te dis que mon train est arrivé.",
                "Je ne veux pas te parler de mon divorce, mais je te dis quand même que je suis triste depuis la séparation.",
                "J’hésite à te dire que mon train a du retard.",
                "J’hésite à te dire que ma sœur est triste."
            ]
            for (index, draft) in probes.enumerated() {
                print("Portée", index + 1, DisclosureIntent.read(draft).code, DisclosureIntent.readActs(draft).code)
            }
        }

        static func measure(_ samples: [VolitionProbe], name: String, read: (String) -> DisclosureIntent.Decision) {
            let expected = samples.map { read($0.draft).code }
            var times = [Double]()
            for _ in 0 ..< 5 {
                for (sample, code) in zip(samples, expected) {
                    let start = ProcessInfo.processInfo.systemUptime
                    let reading = read(sample.draft)
                    times.append((ProcessInfo.processInfo.systemUptime - start) * 1000)
                    precondition(reading.code == code)
                }
            }
            times.sort()
            print(name, "· ms à chaud · n", times.count, "min, médiane basse, p95, max",
                  [0, (times.count - 1) / 2, (95 * times.count - 1) / 100, times.count - 1].map { times[$0] })
        }
    }
#endif
