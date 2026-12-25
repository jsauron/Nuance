#if PASSAGE_STUDY
    import Foundation

    @main enum PassageStudy {
        private static let nearby: Set<String> = ["G01", "G04", "G05", "G06", "G12"]
        private static let labels = "id|groupe|avis1|avis2|cible|réserve|détail|voix|lien|nécessité"
        private static let classes = ["R", "P", "I"]
        private static let apple = ["choix": "P", "aide": "P", "conflit": "R", "rejected": "I",
                                    "blocked": "I", "incertain": "I", "error": "E"]
        private static let names = ["Règles", "Sans vecteurs", "Passages", "Apple", "Apple à 1 500 ms"]

        private struct Row {
            let id: String
            let group: String
            let truth: String
            let decisions: [String]
            let time: [Int]
        }

        static func main() throws {
            if CommandLine.arguments.dropFirst().elementsEqual(["--measure"]) {
                try PassageProbe.run()
                return
            }
            if CommandLine.arguments.dropFirst().elementsEqual(["--diagnose"]) {
                try PassageProbe.diagnose()
                return
            }
            precondition(CommandLine.arguments.count == 1)
            let rows = try load()
            let agreed = rows.filter { $0.truth != "?" }
            print("Désaccords", rows.filter { $0.truth == "?" }.map(\.id))
            report("Familles inédites", agreed.filter { !nearby.contains($0.group) })
            report("Familles proches", agreed.filter { nearby.contains($0.group) })
            report("Ensemble", agreed)
            for index in 0 ..< 4 {
                let values = rows.map { $0.time[index] }
                timing(names[index], values)
                if index == 3 { timing("Apple sans première requête", Array(values.dropFirst())) }
            }
            print("Apple au-delà de 1 500 ms", rows.filter { $0.time[3] > 1_500_000 }.count)
            print("Changements avec vecteurs", rows.filter { $0.decisions[1] != $0.decisions[2] }.map(\.id))
            try diagnostic(rows)
        }

        private static func diagnostic(_ rows: [Row]) throws {
            let table = try PassageInputs.rows("PassageAudit", header: PassageProbe.audit, count: rows.count)
            var active = [Int]()
            var scored = 0
            let relaxed = zip(rows, table).map { row, values -> Row in
                precondition(row.id == values[0] && row.decisions[2] == values[2])
                guard let count = Int(values[1]), let expanded = Int(values[3]), let time = Int(values[6]),
                      count >= 0, count <= expanded, time > 0 else { preconditionFailure(row.id) }
                if count > 0 {
                    active.append(row.time[2])
                    if row.truth == "R" { scored += 1 }
                } else {
                    precondition(values[2] != "R")
                }
                precondition(values[4 ... 5].allSatisfy(classes.contains))
                return Row(id: row.id, group: row.group, truth: row.truth,
                           decisions: [values[4], values[5]], time: [time])
            }
            print("Textes évalués par le classifieur", active.count, "dont R", scored)
            if !active.isEmpty { timing("Passages avec calcul vectoriel", active) }
            timing("Sans filtre de lien", relaxed.map { $0.time[0] })
            let agreed = relaxed.filter { $0.truth != "?" }
            let variants = ["Lexical libre", "Vecteurs libres"]
            report("Exploratoire · inédites", agreed.filter { !nearby.contains($0.group) }, variants)
            report("Exploratoire · proches", agreed.filter { nearby.contains($0.group) }, variants)
        }

        private static func load() throws -> [Row] {
            let drafts = try PassageInputs.blind()
            let training = try PassageExample.load()
            let all = training.map(\.draft) + drafts.map(\.draft)
            precondition(Set(all.map { LocalReview.words($0) }).count == all.count)
            let key = try PassageInputs.rows("PassageLabels", header: labels, count: 48)
            let local = try PassageInputs.rows("PassageLocal", header: PassageProbe.header, count: 48)
            let answers = try PassageInputs.rows("PassageApple", header: "id|avis|us", count: 48)
            for number in 1 ... 16 {
                let group = String(format: "G%02d", number)
                precondition(key.filter { $0[1] == group }.map { $0[4] }.sorted() == classes.sorted())
            }
            return drafts.indices.map { index in
                let (id, draft) = drafts[index]
                let expected = key[index], output = local[index], response = answers[index]
                precondition([expected, output, response].allSatisfy { $0[0] == id })
                precondition(expected[2 ... 3].allSatisfy(classes.contains))
                precondition(["R", "S"].contains(output[1]))
                precondition([output[3], output[5]].allSatisfy { (classes + ["E"]).contains($0) })
                checkEvidence(expected, output, draft)
                let time = [output[2], output[4], output[6], response[2]].compactMap(Int.init)
                precondition(time.count == 4 && time.allSatisfy { $0 > 0 })
                guard let result = apple[response[1]] else { preconditionFailure(id) }
                let timely = time[3] <= 1_500_000 ? result : "T"
                return Row(id: id, group: expected[1], truth: expected[2] == expected[3] ? expected[2] : "?",
                           decisions: [output[1], output[3], output[5], result, timely], time: time)
            }
        }

        private static func checkEvidence(_ key: [String], _ prediction: [String], _ draft: String) {
            precondition(["auteur", "tiers", "mixte", "incertain"].contains(key[7]))
            precondition(["meme", "distinct", "absent", "incertain"].contains(key[8]))
            precondition(["essentielle", "facultative", "inconnue"].contains(key[9]))
            if key[4] == "R" {
                precondition(key[5 ... 6].allSatisfy { !$0.isEmpty && draft.contains($0) })
            } else {
                precondition(key[5 ... 6].allSatisfy(\.isEmpty))
            }
            guard prediction[5] == "R" else {
                precondition(prediction[7 ... 8].allSatisfy(\.isEmpty))
                return
            }
            let characters = Array(draft)
            let ranges = prediction[7 ... 8].map { token -> Range<Int> in
                let components = token.components(separatedBy: "-")
                precondition(components.count == 2)
                let bounds = components.compactMap(Int.init)
                precondition(bounds.count == 2 && bounds[0] >= 0 && bounds[0] < bounds[1] && bounds[1] <= characters.count)
                return bounds[0] ..< bounds[1]
            }
            precondition(!ranges[0].overlaps(ranges[1]))
            let aligned = key[4] == "R" && zip(ranges, key[5 ... 6]).allSatisfy { String(characters[$0]).contains($1) }
            print(key[0], "deux extraits de conception couverts", aligned)
        }

        private static func fraction(_ hits: Int, _ count: Int) -> String {
            count > 0 ? "\(hits)/\(count)" : "indéfini"
        }

        private static func report(_ title: String, _ rows: [Row], _ engines: [String] = names) {
            let eligible = rows.filter { $0.truth != "I" }
            print(title, "R/P/I", classes.map { label in rows.filter { $0.truth == label }.count })
            for (index, name) in engines.enumerated() {
                func counts(_ action: String) -> [Int] {
                    classes.map { label in rows.filter { $0.truth == label && $0.decisions[index] == action }.count }
                }
                let hits = counts("R")
                let missing = rows.filter { $0.truth == "R" && $0.decisions[index] != "R" }
                let decided = eligible.filter { ["R", "P", "S"].contains($0.decisions[index]) }
                let errors = decided.filter { ($0.truth == "R") != ($0.decisions[index] == "R") }
                print(name, "alertes", hits, "manqués", missing.count, "précision R/P", fraction(hits[0], hits[0] + hits[1]),
                      "abstentions", counts("I"), "erreurs techniques", counts("E"), "hors délai", counts("T"),
                      "couverture", fraction(decided.count, eligible.count), "risque", fraction(errors.count, decided.count))
            }
        }

        private static func timing(_ name: String, _ times: [Int]) {
            let sorted = times.sorted()
            func percentile(_ percent: Int) -> Int { sorted[(percent * sorted.count - 1) / 100] }
            print(name, "µs min, médiane, p95, max", sorted[0], percentile(50), percentile(95), percentile(100))
        }
    }
#endif
