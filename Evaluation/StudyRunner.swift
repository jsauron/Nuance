#if SIGNAL_STUDY
    import Foundation

    extension SignalStudy {
        static func run(historical: String) throws {
            let cases = try Benchmark.signalGroups(excluding: [])
            let model = try Classifier(training: cases.filter { $0.split == .train })
            let calibration = cases.filter { $0.split == .calibration }
            let outputs = try calibration.map { try predict($0.draft, model: model) }
            // Choose the lowest predeclared cutoff adding no false alert on
            // calibration. An abstention threshold above 1 disables the candidate.
            let threshold = [0.6, 0.7, 0.8, 0.9, 0.95, 1.01].first { value in
                zip(calibration, outputs).allSatisfy { item, result in
                    item.expected || result.base || !result.combined(value)
                }
            }!
            print("Seuil de calibration", threshold)
            _ = try assess(calibration, name: "Calibration", model: model, threshold: threshold)
            var checks = [try assess(cases.filter { $0.split == .test }, name: "Test", model: model, threshold: threshold)]
            checks.append(try assess(Benchmark.protectionPairs(), name: "Protections", model: model, threshold: threshold))
            for filename in ["DetectionDevV1", "ContrastsV1"] {
                let data = try String(contentsOfFile: "Evaluation/" + filename + ".txt", encoding: .utf8)
                var external = [Example]()
                for row in data.split(whereSeparator: \.isNewline).dropFirst() {
                    let fields = row.components(separatedBy: "|")
                    let dev = filename == "DetectionDevV1"
                    for i in 1 ... (dev ? 4 : 2) {
                        external.append(Example(family: fields[0], draft: fields[i], expected: i <= (dev ? 2 : 1),
                                                protected: dev && i == 4, split: .test))
                    }
                }
                checks.append(try assess(external, name: filename, model: model, threshold: threshold))
            }
            let legacy: [Example] = historical.split(whereSeparator: \.isNewline).compactMap { row in
                guard !row.hasPrefix("#") else { return nil }
                let fields = row.components(separatedBy: "|")
                return Example(family: "-", draft: fields[2], expected: fields[0] != "0", protected: false, split: .test)
            }
            precondition(legacy.count == 200)
            checks.append(try assess(legacy, name: "Historique", model: model, threshold: threshold))
            print("L04b ·", checks.allSatisfy { $0 } ? "Contrôles binaires passés · validation indépendante encore requise" : "Intégration écartée")
            let paragraph = "La séance débute à midi. Les dossiers sont disponibles à l’accueil. "
            let long = String(String(repeating: paragraph, count: 40).prefix(1950))
            try compareEdits(in: long, model: model)
            try Reliability.compare(cases, model: model)
            try DisclosureStudy.run(model: model, threshold: threshold, groups: cases)
            for sample in ["Je ne donnerai jamais mes codes.", "Je ne lui enverrai pas mes coordonnées.",
                           "Je ne communiquerai plus mon adresse.", "Je partage pas mes photos."] {
                precondition(Input(sample).abstain)
            }
            precondition(!Input("Je donnerai toutes mes coordonnées à cette personne.").abstain)
            let unicode = "🌙 J’ai compté les minutes de connexion hier"
            let span = Input(unicode).evidence.first { $0.family == "D03" }?.span
            precondition(span.map { String(unicode[$0]) } == "compté les minutes de connexion")
            for text in ["« Tu abuses vraiment »", "Je refuse de changer mon choix.", "J’ai besoin de ton aide ce soir.", String(repeating: "A", count: 2001)] {
                precondition(Input(text).abstain)
            }
        }
    }
#endif
