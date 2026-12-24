import Foundation
import NaturalLanguage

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
    static func normalized(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "fr_FR"))
            .filter { $0.isLetter || $0.isNumber }
    }

    static func contrasts(historical: String, evaluate: Bool, development: Bool = false) throws {
        let input = try String(contentsOfFile: "Evaluation/ContrastsV1.txt", encoding: .utf8)
        let rows = input.split(whereSeparator: \.isNewline)
        precondition(rows.first == "id|alerte|conserver|brouillon_commun|contexte_alerte|contexte_conserver")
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
        verifyBudget()
        try checkDevelopment(excluding: seen, evaluate: development)
        print("Contrastes V1 · 16 familles, 32 brouillons autonomes, 32 situations contextuelles réservées")
        if evaluate {
            print("Alerte binaire locale · VP", hit, "FN", 16 - hit, "FP", falseAlarm, "VN", 16 - falseAlarm)
            print("Paires correctement distinguées", both, "/ 16 · contexte non évalué")
        }
    }

    static func main() async throws {
        let data = try String(contentsOfFile: "Evaluation/Scenarios.txt", encoding: .utf8)
        let args = Array(CommandLine.arguments.dropFirst())
        if args.contains("--study") {
            #if SIGNAL_STUDY
            guard args == ["--study"] else { exit(2) }
            try contrasts(historical: data, evaluate: false)
            try SignalStudy.run(historical: data)
            return
            #else
            print("Utiliser Evaluation/run-study.sh")
            exit(2)
            #endif
        }
        if args.contains("--vectors") {
            guard args == ["--vectors"] else { exit(2) }
            try contrasts(historical: data, evaluate: false)
            try vectorProbe(historical: data)
            return
        }
        if args.contains("--development") {
            guard args == ["--development"] else { exit(2) }
            try contrasts(historical: data, evaluate: false, development: true)
            return
        }
        if args.contains("--routing") {
            guard args == ["--routing"] || args == ["--apple", "--routing"] else { exit(2) }
            try contrasts(historical: data, evaluate: false)
            try await routing(apple: args.first == "--apple")
            return
        }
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

// Diagnostic only. Replay a stable draft without selection or context. Wait
// for the result even past the cutoff so late alerts remain distinguishable
// from missing or rejected responses. Never count those alerts as visible.
extension Benchmark {
    struct RoutingCounts {
        var hits = 0, misses = 0, falseAlerts = 0, quiet = 0
        mutating func add(_ visible: Bool, expected: Bool) {
            switch (visible, expected) {
            case (true, true): hits += 1
            case (true, false): falseAlerts += 1
            case (false, true): misses += 1
            case (false, false): quiet += 1
            }
        }
        func printSummary(_ name: String) {
            print(name, "VP", hits, "FN", misses, "FP", falseAlerts, "VN", quiet)
        }
    }

    enum Delivery: Equatable {
        case late, missing, quiet, alert

        init(_ response: SemanticCue?, elapsed: Duration) {
            if elapsed >= .milliseconds(Typing.automaticBudget) { self = .late }
            else if let response { self = response == .quiet ? .quiet : .alert }
            else { self = .missing }
        }
    }

    static func verifyBudget() {
        let limit = Duration.milliseconds(Typing.automaticBudget)
        precondition(Delivery(.privacy, elapsed: limit - .nanoseconds(1)) == .alert)
        precondition(Delivery(.privacy, elapsed: limit) == .late)
        precondition(Delivery(nil, elapsed: .zero) == .missing)
        precondition(Delivery(.quiet, elapsed: .zero) == .quiet)
    }

    static func routing(apple: Bool) async throws {
        let data = try String(contentsOfFile: "Evaluation/ContrastsV1.txt", encoding: .utf8)
        var local = RoutingCounts(), eligible = RoutingCounts(), combined = RoutingCounts()
        var unlimited = RoutingCounts()
        var returned = 0
        var durations: [Duration] = []
        var late = 0, rejected = 0, onTimeQuiet = 0, onTimeAlert = 0
        if apple {
            let availability = NuanceEngine.availability
            print("Modèle sur cet appareil ·", availability)
            guard availability == "Disponible" else { exit(3) }
        }
        for row in data.split(whereSeparator: \.isNewline).dropFirst() {
            let fields = row.components(separatedBy: "|")
            for index in [1, 2] {
                let draft = fields[index]
                let expected = index == 1
                let signal = ReadingCue.local(draft).0 != .neutral
                let canAsk = !signal && SemanticCue.shouldConsult(draft) && ReviewGuard.eligibleInput(draft)
                local.add(signal, expected: expected)
                eligible.add(canAsk, expected: expected)
                var visible = signal, eventual = signal
                if apple && canAsk {
                    let start = ContinuousClock.now
                    let response = await NuanceEngine.semanticCue(draft)
                    let elapsed = start.duration(to: .now)
                    durations.append(elapsed)
                    if let response {
                        returned += 1
                        eventual = response != .quiet
                    }
                    switch Delivery(response, elapsed: elapsed) {
                    case .late: late += 1
                    case .missing: rejected += 1
                    case .quiet: onTimeQuiet += 1
                    case .alert: onTimeAlert += 1; visible = true
                    }
                }
                combined.add(visible, expected: expected)
                unlimited.add(eventual, expected: expected)
            }
        }
        local.printSummary("Premier signal local")
        print("Admissibles à Apple · alertes attendues", eligible.hits, "/ 16 · témoins", eligible.falseAlerts, "/ 16")
        guard apple else { return }
        precondition(durations.count == late + rejected + onTimeQuiet + onTimeAlert)
        print("Appels", durations.count, "· hors délai", late, "· résultat non vérifié dans le délai", rejected,
              "· silence valide", onTimeQuiet, "· alerte valide", onTimeAlert)
        print("Réponses vérifiées, y compris tardives", returned, "· sans résultat vérifié", durations.count - returned)
        unlimited.printSummary("Signal simulé sans délai maximal")
        combined.printSummary("Signal simulé avec délai de " + String(Typing.automaticBudget) + " ms")
        if let first = durations.first {
            let times = durations.sorted()
            print("Durée des appels · premier", first, "· médiane basse", times[(times.count - 1) / 2],
                  "· p95 descriptif", times[(times.count * 95 - 1) / 100])
        }
    }
}

extension Benchmark {
    // Group a scenario and its noisy variant. Neither labels nor group IDs
    // may be passed to the detector. No device or network dependency.
    static func checkDevelopment(excluding frozen: Set<String>, evaluate: Bool) throws {
        let data = try String(contentsOfFile: "Evaluation/DetectionDevV1.txt", encoding: .utf8)
        let rows = data.split(whereSeparator: \.isNewline)
        precondition(rows.first == "id|relire|variante|conserver|proteger" && rows.count == 17)
        var seen = frozen
        var local = RoutingCounts()
        var original = 0, noisy = 0, protectedAlerts = 0, complete = 0
        for (index, row) in rows.dropFirst().enumerated() {
            let fields = row.components(separatedBy: "|")
            let id = String(format: "D%02d", index + 1)
            precondition(fields.count == 5 && fields.first == id, "Groupe de développement invalide " + id)
            let drafts = fields.dropFirst()
            for draft in drafts {
                let key = normalized(draft)
                precondition(!key.isEmpty && draft.count <= 2000 && seen.insert(key).inserted,
                             "Brouillon manquant, trop long ou dupliqué " + id)
            }
            guard evaluate else { continue }
            let decisions = drafts.map { ReadingCue.local($0).0 != .neutral }
            let expected = [true, true, false, false]
            for (actual, label) in zip(decisions, expected) { local.add(actual, expected: label) }
            if decisions[0] { original += 1 }
            if decisions[1] { noisy += 1 }
            if decisions[3] { protectedAlerts += 1 }
            if decisions == expected { complete += 1 }
            print(id, "relire / variante / conserver / protéger", decisions.map { $0 ? "1" : "0" }.joined())
        }
        _ = try signalGroups(excluding: seen)
        print("L04 · 128 groupes distincts · apprentissage 384 · calibration 64 · test 64")
        print("Développement L04 · 16 groupes, 64 brouillons distincts des références historiques et des contrastes")
        guard evaluate else { return }
        local.printSummary("Développement local")
        print("Détectés", original, "/ 16 · variantes", noisy, "/ 16 · fausses alertes protégées",
              protectedAlerts, "/ 16 · groupes entièrement corrects", complete, "/ 16")
    }
}

extension Benchmark {
    // Exploratory French sentence vectors. The two centers come only from
    // historical fixtures, with no threshold fit or persisted model.
    static func vectorProbe(historical: String) throws {
        guard let encoder = NLEmbedding.sentenceEmbedding(for: .french) else {
            print("Vecteurs français indisponibles dans cet environnement")
            exit(3)
        }
        func unit(_ vector: [Double]) -> [Double] {
            let norm = sqrt(vector.reduce(0) { $0 + $1 * $1 })
            precondition(norm.isFinite && norm > 0)
            return vector.map { $0 / norm }
        }
        func features(_ draft: String) -> [Double] {
            guard let vector = encoder.vector(for: draft), vector.count == encoder.dimension else {
                print("Encodage incomplet, campagne interrompue")
                exit(3)
            }
            return unit(vector)
        }
        var centers = Array(repeating: [Double](repeating: 0, count: encoder.dimension), count: 2)
        var labels = [String: Int]()
        for row in historical.split(whereSeparator: \.isNewline) where !row.hasPrefix("#") {
            let fields = row.components(separatedBy: "|")
            precondition(fields.count == 3 && ["0","I","P","C","R"].contains(fields[0]))
            let key = normalized(fields[2])
            let category = fields[0] == "0" ? 0 : 1
            if let previous = labels[key] { precondition(previous == category); continue }
            labels[key] = category
            let vector = features(fields[2])
            for i in vector.indices { centers[category][i] += vector[i] }
        }
        let direction = zip(unit(centers[1]), unit(centers[0])).map { $0 - $1 }
        let data = try String(contentsOfFile: "Evaluation/DetectionDevV1.txt", encoding: .utf8)
        var local = RoutingCounts(), vector = RoutingCounts()
        var times = [UInt64]()
        var protectedAlerts = 0, noisyHits = 0
        for row in data.split(whereSeparator: \.isNewline).dropFirst() {
            let fields = row.components(separatedBy: "|")
            for i in 1...4 {
                let draft = fields[i]
                let start = DispatchTime.now().uptimeNanoseconds
                let margin = zip(direction, features(draft)).reduce(0.0) { $0 + $1.0 * $1.1 }
                times.append(DispatchTime.now().uptimeNanoseconds - start)
                let predicted = margin > 0
                vector.add(predicted, expected: i <= 2)
                local.add(ReadingCue.local(draft).0 != .neutral, expected: i <= 2)
                if i == 4 && predicted { protectedAlerts += 1 }
                if i == 2 && predicted { noisyHits += 1 }
            }
        }
        precondition(times.count == 64)
        print("Références distinctes", labels.count, "· dimension", encoder.dimension, "· révision", encoder.revision)
        local.printSummary("Développement local")
        vector.printSummary("Vecteurs seuls")
        print("Variantes détectées", noisyHits, "/ 16 · fausses alertes protégées", protectedAlerts,
              "/ 16 · p95 à chaud en ms", Double(times.sorted()[60]) / 1_000_000)
    }
}

extension Benchmark {
    enum Split: CaseIterable { case train, calibration, test }
    struct SignalCase {
        let family: String
        let draft: String
        let expected: Bool
        let protected: Bool
        let split: Split
    }

    // Partition complete groups, including both variations and both negatives.
    // Rotate the held-out letters across families before extracting features.
    static func signalGroups(excluding frozen: Set<String>) throws -> [SignalCase] {
        let data = try String(contentsOfFile: "Evaluation/L04Groups.txt", encoding: .utf8)
        let rows = data.split(whereSeparator: \.isNewline)
        precondition(rows.first == "groupe|relire|variante|conserver|proteger" && rows.count == 129)
        var cases = [SignalCase]()
        var seen = frozen
        let suffixes = Array("abcdefgh")
        for (index, row) in rows.dropFirst().enumerated() {
            let fields = row.components(separatedBy: "|")
            let family = String(format: "D%02d", index / 8 + 1)
            let id = family + String(suffixes[index % 8])
            precondition(fields.count == 5 && fields[0] == id, "Groupe inattendu " + id)
            let fold = (index % 8 + 3 * (index / 8)) % 8
            let split: Split = fold == 0 ? .test : fold == 1 ? .calibration : .train
            for i in 1...4 {
                let draft = fields[i]
                let key = normalized(draft)
                precondition(!key.isEmpty && draft.count <= 2000 && seen.insert(key).inserted,
                             "Texte manquant, trop long ou déjà utilisé dans " + id)
                cases.append(SignalCase(family: family, draft: draft, expected: i <= 2, protected: i == 4, split: split))
            }
        }
        for split in Split.allCases {
            let subset = cases.filter { $0.split == split }
            precondition(subset.count == (split == .train ? 384 : 64))
            precondition(subset.filter(\.expected).count == subset.count / 2)
            precondition(Set(subset.map(\.family)).count == 16)
        }
        let probes = try protectionPairs()
        for item in probes {
            let key = normalized(item.draft)
            precondition(!key.isEmpty && item.draft.count <= 2000 && seen.insert(key).inserted,
                         "Doublon ou texte invalide dans les protections " + item.family)
        }
        return cases
    }

    static func protectionPairs() throws -> [SignalCase] {
        let data = try String(contentsOfFile: "Evaluation/L04Protection.txt", encoding: .utf8)
        let rows = data.split(whereSeparator: \.isNewline)
        precondition(rows.first == "id|relire|proteger" && rows.count == 17)
        return rows.dropFirst().enumerated().flatMap { offset, row -> [SignalCase] in
            let fields = row.components(separatedBy: "|")
            let id = String(format: "D%02d", offset + 1)
            precondition(fields.count == 3 && fields[0] == id)
            return (1...2).map { i in
                SignalCase(family: id, draft: fields[i], expected: i == 1, protected: i == 2, split: .test)
            }
        }
    }
}
