#if COMPONENT_STUDY
    import Foundation

    enum ComponentReport {
        private typealias Row = ComponentCase

        static func run(_ runs: [ComponentRun], ranker: ComponentRanker) throws {
            let rows = try ComponentCase.load(runs, ranker: ranker)
            print("id groupe détail indice preuves · attendu / fourni / autonome (volonté lien action) · lien avec volonté fournie")
            for row in rows {
                let cue = row.hasCue ? String(Int(row.foundCue)) : "-"
                print(row.id, row.group, Int(row.foundDetail), cue, Int(row.aligned), row.expected.prefix(3).joined(separator: "/"),
                      reading(row.supplied), reading(row.result), row.linkGivenIntent)
            }
            report("Principal", rows.filter { $0.group != "G07" })
            report("Complément G07", rows.filter { $0.group == "G07" })
            report("Ensemble", rows)
            for (index, name) in ["Règles", "Composants", "Apple"].enumerated() {
                let values = rows.map { $0.times[index] }
                print(name, "µs · première puis médiane/p95/max", values[0], stats(Array(values.dropFirst())))
            }
            print("Apple µs · réponses exploitables hors première",
                  stats(rows.dropFirst().filter { ["choix", "aide", "conflit", "incertain"].contains($0.appleAnswer) }.map { $0.times[2] }))
        }

        private static func reading(_ value: ComponentReading) -> String {
            [value.intent.rawValue, value.link.rawValue, value.action].joined(separator: "/")
        }

        private static func stats(_ values: [Int]) -> String {
            guard !values.isEmpty else { return "n.m." }
            let sorted = values.sorted()
            return [50, 95, 100].map { String(sorted[($0 * sorted.count + 99) / 100 - 1]) }.joined(separator: "/")
        }

        private static func fraction(_ numerator: Int, _ denominator: Int) -> String {
            denominator == 0 ? "n.m." : "\(numerator)/\(denominator)"
        }

        private static func report(_ title: String, _ rows: [Row]) {
            print("\n", title, rows.count)
            let details = rows.filter(\.foundDetail).count, cues = rows.filter(\.foundCue).count
            let required = rows.filter(\.hasCue).count
            let extras = rows.flatMap(\.excess)
            let pairs = rows.map { $0.result.pairs }
            print("01 · détail", fraction(details, rows.count), "indice", fraction(cues, required),
                  "total", fraction(details + cues, rows.count + required), "complets", rows.filter(\.complete).count)
            print("Superflus", extras.count, "caractères", extras.reduce(0, +), stats(extras),
                  "paires", pairs.reduce(0, +), stats(pairs), "sans paire", pairs.filter { $0 == 0 }.count)
            dimension(rows, field: 0, title: "02 · volonté", supplied: { $0.supplied.intent.rawValue },
                      auto: { $0.result.intent.rawValue })
            dimension(rows, field: 1, title: "03 · lien", supplied: { $0.supplied.link.rawValue },
                      auto: { $0.result.link.rawValue })
            let comparable = rows.filter { $0.expected[0] != "?" && $0.expected[1] != "?" }
            print("Lien avec volonté fournie", fraction(comparable.filter { $0.linkGivenIntent == $0.expected[1] }.count, comparable.count))
            for supplied in [true, false] {
                let pairs = rows.map { [$0.expected[0], (supplied ? $0.supplied : $0.result).intent.rawValue] }
                print("Confusions C→D, D→C", supplied ? "fourni" : "autonome",
                      pairs.filter { $0 == ["C", "D"] }.count, pairs.filter { $0 == ["D", "C"] }.count)
            }
            let protected = rows.filter { !["?", "aucune"].contains($0.expected[3]) }
            print("Protection nommée", fraction(protected.filter { $0.result.protection == $0.expected[3] }.count, protected.count))
            decisions(rows.filter { $0.expected[2] != "?" })
            print("Apple", Dictionary(grouping: rows, by: \.appleAnswer).mapValues(\.count).sorted { $0.key < $1.key })
            print("Ablation · changements de volonté, lien, décision",
                  rows.filter { $0.run.record[13] != $0.result.intent.rawValue }.map(\.id),
                  rows.filter { $0.run.record[14] != $0.result.link.rawValue }.map(\.id),
                  rows.filter { $0.actions[1] != $0.actions[2] }.map(\.id))
        }

        private static func dimension(_ rows: [Row], field: Int, title: String,
                                      supplied: (Row) -> String, auto: (Row) -> String) {
            let subset = rows.filter { $0.expected[field] != "?" }
            let groups = Dictionary(grouping: subset) { $0.expected[field] }
            print(title, "fourni / autonome / effectif", subset.filter { supplied($0) == $0.expected[field] }.count,
                  subset.filter { auto($0) == $0.expected[field] }.count, subset.count)
            for (label, cases) in groups.sorted(by: { $0.key < $1.key }) {
                print(label, cases.filter { supplied($0) == label }.count, cases.filter { auto($0) == label }.count, cases.count)
            }
        }

        private static func risk(_ rows: [Row], index: Int) -> String {
            let targets = rows.filter { $0.expected[2] != "I" }
            let covered = targets.filter { ["S", "P", "R"].contains($0.actions[index]) }
            let errors = covered.filter { ($0.expected[2] == "R") != ($0.actions[index] == "R") }
            return "couverture " + fraction(covered.count, targets.count) + " risque " + fraction(errors.count, covered.count)
        }

        private static func decisions(_ rows: [Row]) {
            let names = ["Règles", "Poids nuls", "Composants", "Apple", "Apple ≤ 1 500 ms"]
            for (index, name) in names.enumerated() {
                let alerts = rows.filter { $0.actions[index] == "R" }
                let correct = alerts.filter { $0.expected[2] == "R" }
                let breakdown = ["R", "P", "I"].map { truth in
                    fraction(alerts.filter { $0.expected[2] == truth }.count, rows.filter { $0.expected[2] == truth }.count)
                }
                let distribution = Dictionary(grouping: rows) { $0.actions[index] }.mapValues(\.count)
                print(name, "alertes sur R/P/I", breakdown, "précision", fraction(correct.count, alerts.filter { $0.expected[2] != "I" }.count), risk(rows, index: index),
                      "manqués", rows.filter { $0.expected[2] == "R" }.count - correct.count,
                      "sorties", distribution.sorted { $0.key < $1.key })
                if index == 2 {
                    print("Alertes", alerts.map(\.id), "conflits avec deux preuves alignées", correct.filter(\.aligned).map(\.id))
                }
            }
        }
    }

    private extension Int {
        init(_ value: Bool) { self = value ? 1 : 0 }
    }
#endif
