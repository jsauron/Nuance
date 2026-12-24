import Foundation

@main struct Benchmark {
    struct Metrics {
        var falseAlerts = 0, missed = 0, wrongKind = 0, guarded = 0, changedQuiet = 0, total = 0
        mutating func record(_ cue: ReadingCue, expected: String, draft: String, advice: Advice, id: Int, engine: String) {
            total += 1
            let labels: [ReadingCue: String] = [.neutral:"0", .reserve:"I", .clarify:"C", .pause:"P", .shorten:"R"]
            let actual = labels[cue] ?? "?"
            if actual != expected {
                if expected == "0" { falseAlerts += 1 }
                else if actual == "0" { missed += 1 }
                else { wrongKind += 1 }
                print(engine, id, "attendu", expected, "obtenu", actual)
            }
            if !advice.rewrite.isEmpty {
                if expected == "0" { changedQuiet += 1; print(engine, id, "proposition à examiner") }
                if !ReviewGuard.safeRewrite(advice.rewrite, draft: draft) {
                    guarded += 1
                    print(engine, id, "fidélité à vérifier")
                }
            }
        }
        func report(_ name: String) {
            print(name, total, "cas | fausses alertes", falseAlerts, "| omissions", missed, "| catégorie différente", wrongKind, "| suggestions sur cas neutres", changedQuiet, "| fidélité à vérifier", guarded)
        }
    }
    // Evaluation-only fixtures. No expected label, example ID or contextual
    // annotation is passed to the local draft detector.
    static func contrasts(historical: String, evaluate: Bool) throws {
        let input = try String(contentsOfFile: "Evaluation/ContrastsV1.txt", encoding: .utf8)
        let rows = input.split(whereSeparator: \.isNewline)
        precondition(rows.first == "id|alerte|conserver|brouillon_commun|contexte_alerte|contexte_conserver")
        func normalized(_ value: String) -> String {
            value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "fr_FR"))
                .filter { $0.isLetter || $0.isNumber }
        }
        var seen = Set(historical.split(whereSeparator: \.isNewline).map {
            normalized(String($0.split(separator: "|").last ?? ""))
        })
        func alert(_ draft: String) -> Bool { ReadingCue.local(draft).0 != .neutral }
        if evaluate {
            // Smoke-test the same pathway with labelled controls from the old
            // corpus, excluded from the contrast totals.
            let controls = historical.split(whereSeparator: \.isNewline)
                .filter { !$0.hasPrefix("#") }.map { $0.components(separatedBy: "|") }
            var checked = 0
            for label in ["0", "I", "C", "P", "R"] {
                guard let control = controls.first(where: { $0.count == 3 && $0[0] == label }),
                      alert(control[2]) == (label != "0") else {
                    preconditionFailure("Échec du témoin " + label)
                }
                checked += 1
            }
            print("Témoins historiques validés", checked)
        }
        var hit = 0, falseAlarm = 0, both = 0
        precondition(rows.count == 17)
        for (index, row) in rows.dropFirst().enumerated() {
            let fields = row.components(separatedBy: "|")
            let id = String(format: "D%02d", index + 1)
            precondition(fields.count == 6 && fields[0] == id && fields.allSatisfy { !normalized($0).isEmpty }, id)
            precondition(normalized(fields[4]) != normalized(fields[5]), id)
            for draft in fields[1...3] {
                precondition(seen.insert(normalized(draft)).inserted, "Doublon " + id)
            }
            guard evaluate else { continue }
            let positive = alert(fields[1])
            let negative = alert(fields[2])
            if positive { hit += 1 }
            if negative { falseAlarm += 1 }
            if positive && !negative { both += 1 }
        }
        print("Contrastes V1 · 16 familles, 32 brouillons autonomes, 32 situations contextuelles réservées")
        if evaluate {
            print("Alerte binaire locale · VP", hit, "FN", 16 - hit, "FP", falseAlarm, "VN", 16 - falseAlarm)
            print("Paires correctement distinguées", both, "/ 16 · contexte non évalué")
        }
    }

    static func main() async throws {
        let data = try String(contentsOfFile: "Evaluation/Scenarios.txt", encoding: .utf8)
        let contrastOnly = CommandLine.arguments.contains("--contrasts")
        if contrastOnly && CommandLine.arguments.count != 2 {
            print("Utiliser --contrasts seul, en dehors du contrôle strict.")
            exit(2)
        }
        if !CommandLine.arguments.contains("--quick") {
            try contrasts(historical: data, evaluate: contrastOnly)
        }
        if contrastOnly { return }
        let withModel = CommandLine.arguments.contains("--apple")
        let quick = CommandLine.arguments.contains("--quick")
        precondition(!(quick && withModel), "Le parcours rapide est local uniquement")
        var sampledLabels = Set<String>()
        var groups = [String: Int]()
        var group = ""
        var local = Metrics(), apple = Metrics()
        var fallback = 0, short = 0, failedCue = 0, modelAdvice = 0
        var pairs = Set<String>()
        for row in data.split(whereSeparator: \.isNewline) {
            if row.hasPrefix("# ") { group = String(row.dropFirst(2)); continue }
            let fields = row.components(separatedBy: "|")
            precondition(fields.count == 3 && ["0","R","C","P","I"].contains(fields[0]) && !group.isEmpty)
            precondition(pairs.insert(fields[1] + "|" + fields[2]).inserted)
            groups[group, default: 0] += 1
            // Three stable rows per group, with the full corpus validated either way.
            if quick && ![6, 9, 12].contains(groups[group, default: 0]) { continue }
            sampledLabels.insert(fields[0])
            let draft = fields[2]
            let turns = [Turn(speaker: .other, text: fields[1])]
            let id = pairs.count
            local.record(ReadingCue.local(draft).0, expected: fields[0], draft: draft,
                         advice: NuanceEngine.fallback(draft, context: turns), id: id, engine: "Règles")
            guard withModel else { continue }
            let cue = await NuanceEngine.semanticCue(draft)
            let advice = await NuanceEngine.analyze(draft, context: turns)
            if advice.source.contains("sans IA") { fallback += 1 } else { modelAdvice += 1 }
            if !SemanticCue.eligible(draft) { short += 1 }
            else if let cue {
                apple.record(cue.indicator, expected: fields[0], draft: draft, advice: advice, id: id, engine: "IA")
            } else { failedCue += 1 }
        }
        precondition(groups.count == 10 && groups.values.allSatisfy { $0 == 20 } && local.total == (quick ? 30 : 200))
        precondition(sampledLabels == Set(["0", "C", "I", "R", "P"]))
        local.report("Règles")
        if CommandLine.arguments.contains("--strict") {
            guard local.falseAlerts + local.missed + local.wrongKind + local.guarded + local.changedQuiet == 0 else {
                print("Régression sur les cas de référence. Examiner les identifiants ci-dessus.")
                exit(1)
            }
        }
        if withModel {
            apple.report("Classification Apple")
            print("Hors seuil", short, "| classification indisponible", failedCue, "| conseils Apple", modelAdvice, "| secours local", fallback)
        }
    }
}
