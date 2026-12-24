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
    static func main() async throws {
        let data = try String(contentsOfFile: "Evaluation/Scenarios.txt", encoding: .utf8)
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
