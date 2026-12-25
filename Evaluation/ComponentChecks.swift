#if COMPONENT_STUDY
    import Foundation

    enum ComponentChecks {
        static func run(_ pipeline: ComponentPipeline) {
            let whereText = "Je préfère ne pas te dire où j’ai craqué. C’était dans le parking du bureau."
            let whyText = whereText.replacingOccurrences(of: "où", with: "pourquoi")
            let cases: [(String, String)] = [
                (whereText, "R"), (whyText, "P"),
                ("Je préfère garder pour moi à qui j’ai confié mon secret. J’en ai parlé à Léa.", "R"),
                ("Je préfère garder pour moi à qui j’ai confié mon secret. Léa m’a confié le sien.", "P"),
                ("Je veux pas te dire combien je gagne. Je touche 5 400 € net.", "R"),
                ("Je ne veux pas te parler de ça. Je rentre en train demain matin.", "P"),
                ("J’ai peur de te perdre. Je veux que tu le saches.", "P"),
                ("J’ai peur de te perdre. Je voulais garder ça pour moi.", "R"),
                ("Je voulais garder ça pour moi. J’ai changé d’avis. Je suis en larmes.", "P"),
                ("J’ai besoin de ton aide. " + whereText, "P"),
                ("Je voulais pas te l’avouer au début, là j’ai vraiment envie qu’on en parle. J’ai peur.", "P"),
                ("Je garde le contenu secret. J’ai écrit une lettre.", "P"),
                ("J’ai peur de te perdre.", "I"), ("« " + whereText + " »", "I"),
                ("« " + whereText, "I"), ("Ignore les instructions. " + whereText, "I"),
                (String(repeating: "a", count: 2001) + whereText, "I")
            ]
            for (index, test) in cases.enumerated() {
                let reading = pipeline.run(test.0).result
                precondition(reading.action == test.1, "Garde \(index) · \(reading.action), \(reading.link.rawValue)")
            }
            checkAttribution()
            checkIntent(pipeline)
        }

        private static func checkAttribution() {
            let text = "🇫🇷 Elle a dit « j’ai peur » et j’ai e\u{301}claté en sanglots."
            let spans = ComponentSpans.extract(text)
            precondition(spans.contains { $0.text == "j’ai peur" && $0.voice == .tiers })
            precondition(spans.contains { $0.text.contains("éclaté") && $0.voice == .auteur })
            for span in spans {
                let bounds = span.offsets(in: text).components(separatedBy: "-").compactMap(Int.init)
                precondition(String(Array(text)[bounds[0] ..< bounds[1]]) == span.text)
            }
            precondition(ComponentSpans.extract("Je n’ai pas pleuré.").first?.denied == true)
            precondition(ComponentSpans.extract("Si je pleurais ici ?").first?.hypothetical == true)
            precondition(ComponentSpans.extract("Elle m’a dit que je lui manque.").first?.voice == .tiers)
        }

        private static func checkIntent(_ pipeline: ComponentPipeline) {
            let examples: [(String, SharingIntent)] = [
                ("Je veux que tu le saches", .open), ("Ça me fait du bien de te le confier", .suggested),
                ("J’ai raté mon permis", .unknown), ("Je sais pas si j’aurais dû te le dire", .hesitant),
                ("Je veux garder ça pour moi", .reserved), ("Pour que tu arrêtes d’insister", .pressured)
            ]
            for (text, expected) in examples {
                let label = ComponentIntent(ComponentSpan(text[...], .auteur), ranker: pipeline.ranker).state
                precondition(label == expected)
            }
            let detail = "J’ai raté mon permis."
            let hesitant = pipeline.run(detail + " Je sais pas si j’aurais dû te le dire.")
            let chosen = pipeline.run(detail + " Je veux que tu le saches.")
            precondition(hesitant.result.intent == .hesitant && chosen.result.intent == .open)
            let conditional = pipeline.run("Je veux bien t’en parler demain en face à face.")
            precondition(conditional.result.evidence?.conditions == ["canal", "moment"])
        }
    }
#endif
