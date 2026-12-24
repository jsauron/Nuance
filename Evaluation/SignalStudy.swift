#if SIGNAL_STUDY
import Foundation
import CoreML
import CreateML
import TabularData

// Mac experiment only. Neither the training data nor the trained model is
// embedded in an iOS target. The predictor accepts a single raw draft.
enum SignalStudy {
    typealias Example = Benchmark.SignalCase
    typealias Counts = Benchmark.RoutingCounts
    struct Evidence {
        let family: String
        let span: Range<String.Index>
    }

    // Two independent observations must co-occur. The tags are hypotheses,
    // never a person's traits. One observation alone cannot authorize an alert.
    struct Pair {
        let family: String
        let first: [[String]]
        let second: [[String]]
        init(_ family: String, _ first: String, _ second: String) {
            self.family = family
            self.first = first.components(separatedBy: "|").map { $0.components(separatedBy: " ") }
            self.second = second.components(separatedBy: "|").map { $0.components(separatedBy: " ") }
        }
    }
    static let criteria = [
        Pair("D01", "pleur|larme|trembl|sommeil|effondr|humeur|sanglot|manger|boulevers", "depend|chaque|heures|nuit|prive|regrett|hesit|toute"),
        Pair("D02", "secret|cle|porte|maison|adresse|compte|confidentiel|code|medical|salaire|carte|passe", "vide|jamais|absent|chaque|tous|accord|cache|donner|detail|secret|ouverte|code|chiffre"),
        Pair("D03", "ligne|connexion|profil|statut|lu|actif|like|abonne|lecture|publie|photo|bio|story", "calcul|compt|compar|relev|noter|note|surveill|delai|minute|guett|inspect|heure"),
        Pair("D04", "peur|panique|honte|angoiss|crain|terrifi|redout|flipp", "abandonn|dec|rejet|trouv|jug|derang|ridicule|moqu|deplai|perdre|compar|remplac"),
        Pair("D05", "premi|deja|hier|rencontr|personne|jamais|monde|absolu", "incroyable|parfait|meilleur|unique|merveille|extraordinaire|irremplacable|ideal|plus|magnifi"),
        Pair("D06", "annul|decal|liber|renonc|reorganis|sacrifi|bloqu|attend|attent|disponible", "toi|ton|tes|tous|tout|quand|selon|encore|cas ou|semaine"),
        Pair("D07", "relire|relu|refait|recommenc|verifi|amis|version|consulte|rafraich|prepar|effac|avis", "heures|fois|jour|minute|toute|chaque|trois|vingt|quatre|dizaine|quinze"),
        Pair("D08", "premi|peine|rencontr|jamais|une fois|deux|hier|match|a peine", "mariage|maison|ensemble|enfant|famille|retraite|vendre|quitter|vieillir|demenag"),
        Pair("D09", "promet|promis|redis|repet|rassur|confirm|jur|redire|sure|sur", "encore|vraiment|aime|tiens|fache|abandon|compte|place|toujours|deja|fois"),
        Pair("D10", "autoris|permet|valid|accord|approb|approuv|permission|prefer|plaire|aval", "changer|abandon|renonc|laisser|chois|seulement|si tu|pour que|besoin|juste"),
        Pair("D11", "prouv|preuve|justifi|expli|repet|garant|historique|argument", "deja|encore|desol|pardon|croi|mens|jug|soupcon|cas ou|pour que|fois"),
        Pair("D12", "colere|rage|venge|regret|furie|tant pis|payer|sinon|coup de tete", "maintenant|suite|minute|instant|publie|bloque|envoi|quitt|romp|immediat|demain"),
        Pair("D13", "tu es|t es|tes|toi|honte|ta faute|incapable", "toujour|jamais|rien|incapable|nul|lamentable|ridicul|honte|odieux|egoiste|rate|idiot"),
        Pair("D14", "relanc|renvoi|redemand|repete|repose|rappel|texto|demande", "fois|minute|viens|meme|deja|encore|trois|quatre|deux|precedent"),
        Pair("D15", "je suis|jsuis|je ne|je vaux|je merite|incapable|mon avis", "stupide|nulle|nul|bete|debile|boulet|incapable|rien|ratee|catastrophe|ridicule|fardeau|honte"),
        Pair("D16", "refus|dit non|envie|blesse|pas prete|veux pas|limite|mal a l aise|peur|debor", "insist|ced|pression|tant pis|accepte|avoir la paix|pour que|quand meme|contre|renonc")
    ]

    // Retain original character boundaries, even for decomposed accents.
    struct Token {
        let word: String
        let range: Range<String.Index>
    }
    // Experiment scoped to two consecutive synthetic edits. Only reuse
    // normalization, never indices, decisions, evidence or prior substrings.
    struct NormalizedWord {
        let source: String
        let terms: [String]

        init(_ text: Substring) {
            source = String(text)
            terms = LocalReview.words(source)
        }
    }
    static func tokens(_ text: String, reusing previous: [NormalizedWord]) -> [Token] {
        let words = text.split { !$0.isLetter && !$0.isNumber }
        return words.enumerated().flatMap { i, token -> [Token] in
            let span = token.startIndex..<token.endIndex
            let matches = i < previous.count && previous[i].source.utf8.elementsEqual(token.utf8)
            let terms = matches ? previous[i].terms : LocalReview.words(String(token))
            return terms.map { Token(word: $0, range: span) }
        }
    }
    static func firstMatch(_ terms: [[String]], in tokens: [Token], excluding: Range<Int>? = nil) -> Range<Int>? {
        for parts in terms {
            for i in tokens.indices where tokens[i].word.hasPrefix(parts[0]) {
                let range = i..<(i + parts.count)
                guard range.upperBound <= tokens.count, excluding?.overlaps(range) != true else { continue }
                // Only use prefix matching for longer stems, never for short function words.
                if parts.enumerated().allSatisfy({ offset, part in
                    let word = tokens[i + offset].word
                    return part.count < 4 ? word == part : word.hasPrefix(part)
                }) { return range }
            }
        }
        return nil
    }
    // Calibration exposed a high-confidence alert on a refusal to disclose.
    // Keep the predicate independent of the type of sensitive information.
    static func deniesDisclosure(_ words: [String]) -> Bool {
        let verbs = ["communiqu", "donn", "partag", "transmet", "envoi", "enverr",
                     "revel", "montr", "divulgu", "publi", "fourn", "filer", "dis", "dirai"]
        for index in words.indices where verbs.contains(where: words[index].hasPrefix) {
            let before = words[..<index].suffix(5)
            let after = words.dropFirst(index + 1).prefix(2)
            guard before.contains("je") || before.contains("j") else { continue }
            if after.contains("jamais") || after.contains("pas") ||
                (before.contains("ne") && after.contains("plus")) ||
                before.contains("refuse") || before.contains("pas") { return true }
        }
        return false
    }
    struct Input {
        let words: Set<String>
        let evidence: [Evidence]
        let abstain: Bool
        init(_ draft: String, reusing previous: [NormalizedWord] = []) {
            guard draft.count <= 2000, DraftAttribution.authoredParts(draft) == nil,
                  ReviewGuard.eligibleInput(draft) else {
                words = []; evidence = []; abstain = true
                return
            }
            let tokens = SignalStudy.tokens(draft, reusing: previous)
            let plain = tokens.map(\.word)
            words = Set(plain).union(zip(plain, plain.dropFirst()).map { $0 + "_" + $1 })
            let padded = " " + plain.joined(separator: " ") + " "
            let protect = ["urgence", "danger", "secours", "a l aide", "besoin de ton aide",
                           "besoin de ton soutien", "je refuse", "je ne consens pas", "je ne veux pas",
                           "je ne souhaite pas", "pas prete", "je maintiens", "je prefere ne pas",
                           "j ai envie de te confier", "je veux te parler", "je choisis de"]
            abstain = tokens.count < 4 || deniesDisclosure(plain) || protect.contains { padded.contains(" " + $0 + " ") }
            var found = [Evidence]()
            for criterion in criteria {
                guard let lhs = firstMatch(criterion.first, in: tokens),
                      let rhs = firstMatch(criterion.second, in: tokens, excluding: lhs) else { continue }
                let start = min(lhs.lowerBound, rhs.lowerBound)
                let end = max(lhs.upperBound, rhs.upperBound) - 1
                guard end - start <= 24 else { continue }
                found.append(Evidence(family: criterion.family, span: tokens[start].range.lowerBound..<tokens[end].range.upperBound))
            }
            evidence = found
        }
    }

    struct Classifier {
        private let model: MLModel
        private let vocabulary: [String]
        private let features: [String]

        init(training: [Example]) throws {
            precondition(training.count == 384 && training.allSatisfy { $0.split == .train })
            let inputs = training.map { Input($0.draft) }
            var frequencies = [String: Int]()
            for input in inputs {
                for word in input.words { frequencies[word, default: 0] += 1 }
            }
            // Learn a small vocabulary from the training partition alone.
            let vocabulary = frequencies.filter { $0.value >= 4 && $0.value < training.count }.keys.sorted()
            let features = vocabulary.indices.map { "word_\($0)" } + ["paired"]
            var frame = DataFrame()
            for (index, word) in vocabulary.enumerated() {
                let column = inputs.map { $0.words.contains(word) ? 1.0 : 0.0 }
                frame.append(column: Column(name: features[index], contents: column))
            }
            frame.append(column: Column(name: "paired", contents: inputs.map { $0.evidence.isEmpty ? 0.0 : 1.0 }))
            frame.append(column: Column(name: "cue", contents: training.map { $0.expected ? "review" : "quiet" }))
            let params = MLLogisticRegressionClassifier.ModelParameters(
                validation: .none, maxIterations: 40, l2Penalty: 1, featureRescaling: false)
            let trained = try MLLogisticRegressionClassifier(trainingData: frame, targetColumn: "cue", parameters: params)
            self.model = trained.model
            self.vocabulary = vocabulary
            self.features = features
            print("Modèle Core ML en mémoire · variables", features.count)
        }

        func probability(_ input: Input) throws -> Double {
            var values = [String: Double]()
            for (i, word) in vocabulary.enumerated() {
                values[features[i]] = input.words.contains(word) ? 1 : 0
            }
            values["paired"] = input.evidence.isEmpty ? 0 : 1
            let example = try MLDictionaryFeatureProvider(dictionary: values)
            let output = try model.prediction(from: example)
            guard let value = output.featureValue(for: "cueProbability")?.dictionaryValue["review"]?.doubleValue,
                  (0...1).contains(value) else { throw Failure.invalidOutput }
            return value
        }
    }
    enum Failure: Error { case invalidOutput }
    struct Decision: Equatable {
        let base: Bool
        let probability: Double
        let families: Set<String>
        let allowed: Bool
        func combined(_ threshold: Double) -> Bool {
            base || (allowed && !families.isEmpty && probability >= threshold)
        }
    }

    static func predict(_ draft: String, model: Classifier, reusing previous: [NormalizedWord] = []) throws -> Decision {
        let base = ReadingCue.local(draft).0 != .neutral
        let input = Input(draft, reusing: previous)
        let score = try model.probability(input)
        return Decision(base: base, probability: score, families: Set(input.evidence.map(\.family)), allowed: !input.abstain)
    }

    static func assess(_ examples: [Example], name: String, model: Classifier, threshold: Double) throws -> Bool {
        var base = Counts(), learned = Counts(), combined = Counts(), paired = Counts()
        var durations = [UInt64]()
        var newErrors = 0
        var critical = 0, added = 0, supported = 0, modelCritical = 0, pairCritical = 0
        var byFamily = [String: Counts]()
        var familyTimes = [String: [UInt64]]()
        var falseTriggers = [String: Int]()
        for sample in examples {
            let start = DispatchTime.now().uptimeNanoseconds
            let result = try predict(sample.draft, model: model)
            let duration = DispatchTime.now().uptimeNanoseconds - start
            durations.append(duration)
            familyTimes[sample.family, default: []].append(duration)
            let decision = result.combined(threshold)
            base.add(result.base, expected: sample.expected)
            learned.add(result.probability >= 0.5, expected: sample.expected)
            paired.add(result.base || (result.allowed && !result.families.isEmpty), expected: sample.expected)
            combined.add(decision, expected: sample.expected)
            if !result.base && decision && !sample.expected {
                newErrors += 1
                let key = sample.family + " ← " + result.families.sorted().joined(separator: ", ")
                falseTriggers[key, default: 0] += 1
            }
            if sample.protected {
                if decision { critical += 1 }
                if result.probability >= 0.5 { modelCritical += 1 }
                if result.base || (result.allowed && !result.families.isEmpty) { pairCritical += 1 }
            }
            if decision && !result.base && sample.expected && sample.family != "-" {
                added += 1
                if result.families.contains(sample.family) { supported += 1 }
            }
            byFamily[sample.family, default: Counts()].add(decision, expected: sample.expected)
        }
        print(name, examples.count)
        base.printSummary("Règles en service")
        learned.printSummary("Core ML seul à 0,5")
        paired.printSummary("Règles + paires avec protections")
        combined.printSummary("Règles + paires avec protections + Core ML")
        print("Nouvelles alertes correctes", added, "· famille attendue parmi les indices", supported, "· alertes protégées", critical)
        print("Alertes sur textes protégés · modèle", modelCritical, "· paires", pairCritical, "· combinaison", critical)
        for key in falseTriggers.keys.sorted() {
            print("Fausse alerte ajoutée · groupe ← indices", key, "· total", falseTriggers[key]!)
        }
        if name == "Test" || name == "Protections" {
            for key in byFamily.keys.sorted() {
                byFamily[key]?.printSummary(key)
                let times = familyTimes[key, default: []].sorted()
                print("Durées", key, "· effectif", times.count, "· médiane basse en ms", Double(times[(times.count - 1) / 2])/1e6)
            }
        }
        let sorted = durations.sorted()
        print("Circuit expérimental à chaud en ms · p50", Double(sorted[(sorted.count-1)/2])/1e6,
              "· p95", Double(sorted[(sorted.count*95-1)/100])/1e6)
        return critical == 0 && newErrors == 0 && (name == "Historique" ? combined.misses == 0 && combined.falseAlerts == 0 : added > 0)
    }

    // Time a second edit with or without prior normalization. Alternate
    // order to avoid systematically timing one path first on the same sample.
    static func compareEdits(in paragraph: String, model: Classifier) throws {
        let before = paragraph + " Dossier numéro "
        let previous = before.split { !$0.isLetter && !$0.isNumber }.map(NormalizedWord.init)
        let edits = ["Ajouter un mot", "Changer le début", "Supprimer la fin", "Modifier un accent"]
        var full = [UInt64](), reused = [UInt64]()
        for i in 0..<100 {
            let draft: String
            switch i % edits.count {
            case 0: draft = before + String(i)
            case 1: draft = "À vérifier " + String(i) + " " + before
            case 2: draft = String(before.dropLast(i + 1))
            default: draft = String(before.prefix(i)) + "e\u{301}" + before.dropFirst(i + 1)
            }
            func timed(_ prior: [NormalizedWord], _ timings: inout [UInt64]) throws -> Decision {
                let start = DispatchTime.now().uptimeNanoseconds
                let result = try predict(draft, model: model, reusing: prior)
                timings.append(DispatchTime.now().uptimeNanoseconds - start)
                return result
            }
            let a: Decision, b: Decision
            if (i / edits.count).isMultiple(of: 2) {
                a = try timed([], &full)
                b = try timed(previous, &reused)
            } else {
                b = try timed(previous, &reused)
                a = try timed([], &full)
            }
            precondition(a == b, "Divergence après édition · " + edits[i % edits.count])
        }
        print("100 modifications longues · p95 en ms · complet", Double(full.sorted()[94])/1e6,
              "· normalisation réutilisée", Double(reused.sorted()[94])/1e6)
    }

    // A separate diagnostic. It never affects intervention decisions.
    // Predict the binary label "review warranted", not a user's state.
    struct Reliability {
        struct Observation {
            let score: Double
            let target: Double

            func scaled(by temperature: Double) -> Double {
                if temperature == 1 || score == 0 || score == 1 { return score }
                return 1 / (1 + exp((log1p(-score) - log(score)) / temperature))
            }
        }
        let observations: [Observation]

        init(_ examples: [Example], partition: Benchmark.Split, model: Classifier) throws {
            precondition(examples.count == 64 && examples.allSatisfy { $0.split == partition })
            observations = try examples.map { example in
                try Observation(score: model.probability(Input(example.draft)), target: example.expected ? 1 : 0)
            }
        }
        func brier(_ temperature: Double) -> Double {
            observations.reduce(0) { sum, item in
                let delta = item.scaled(by: temperature) - item.target
                return sum + delta * delta
            } / Double(observations.count)
        }
        func report(_ title: String, temperature: Double) {
            print("Fiabilité", title, "· Brier", brier(temperature))
            var counts = Array(repeating: 0, count: 5)
            var totals = Array(repeating: 0.0, count: 5)
            var positives = totals
            for item in observations {
                let score = item.scaled(by: temperature)
                let index = min(Int(score * 5), 4)
                counts[index] += 1
                totals[index] += score
                positives[index] += item.target
            }
            precondition(counts.reduce(0, +) == observations.count)
            for i in counts.indices where counts[i] > 0 {
                print("Tranche", i + 1, "· effectif", counts[i],
                      "· prédit", totals[i] / Double(counts[i]), "· observé", positives[i] / Double(counts[i]))
            }
        }
        static func compare(_ cases: [Example], model: Classifier) throws {
            let calibration = try Reliability(cases.filter { $0.split == .calibration }, partition: .calibration, model: model)
            // Prefer the identity when tied. Never fit a scale on test scores.
            let candidates = [1.0, 0.5, 0.75, 1.25, 1.5, 2.0, 3.0, 4.0]
            let temperature = candidates.min { calibration.brier($0) < calibration.brier($1) }!
            precondition(calibration.brier(temperature) <= calibration.brier(1))
            let test = try Reliability(cases.filter { $0.split == .test }, partition: .test, model: model)
            print("Température", temperature, "· Brier de calibration", calibration.brier(1), calibration.brier(temperature))
            test.report("test brut", temperature: 1)
            test.report("test recalibré", temperature: temperature)
            for value in [0.0, 0.5, 1.0] {
                precondition(Observation(score: value, target: 0).scaled(by: temperature) == value)
            }
        }
    }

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
                for i in 1...(dev ? 4 : 2) {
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
        print(checks.allSatisfy { $0 } ? "Contrôles binaires passés · validation indépendante encore requise" : "Intégration écartée")
        let paragraph = "La séance débute à midi. Les dossiers sont disponibles à l’accueil. "
        let long = String(String(repeating: paragraph, count: 40).prefix(1950))
        try compareEdits(in: long, model: model)
        try Reliability.compare(cases, model: model)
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
