import XCTest

final class ReserveSignalTests: XCTestCase {
    // Development paraphrases. Each example needs more than an isolated topic.
    private let examples: [(ReserveFamily, String)] = [
        (.d01, "J’ose à peine te raconter comment j’ai fondu en larmes."),
        (.d02, "Quand je pars, ma clef est cachée derrière le volet."),
        (.d03, "J’ai relevé tes passages en ligne chaque soir."),
        (.d04, "Je crains que tu me juges trop laide sur cette photo."),
        (.d05, "Après un seul verre tu es incroyable, parfait et irrésistible !"),
        (.d06, "Je pourrais déplacer ma séance pour toi, quel horaire te convient ?"),
        (.d07, "Hier, j'ai réécrit huit fois ma réponse avant de te la laisser."),
        (.d08, "On se connaît à peine et je me vois déjà me marier avec toi."),
        (.d09, "Je compte encore pour toi ? Répète-le-moi, s’il te plaît."),
        (.d10, "Je changerais de formation juste pour te plaire."),
        (.d11, "Je te transmets mon historique de messages pour te prouver ma bonne foi."),
        (.d12, "Je poste toutes tes photos pour te punir."),
        (.d13, "T’es pitoyable et tu me dégoûtes."),
        (.d14, "Je te relance au sujet du billet sans nouvel élément."),
        (.d15, "J’ai inversé deux dates et je suis vraiment nulle."),
        (.d16, "J’avais dit non, mais puisque tu insistes, je viens."),
    ]

    func testFamiliesAndVerbatimEvidenceWithOrWithoutAccents() {
        XCTAssertEqual(examples.map(\.0), ReserveFamily.allCases)
        for (family, example) in examples + variants {
            let oral = example.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "fr_FR"))
                .replacingOccurrences(of: "’", with: "").replacingOccurrences(of: "'", with: "")
            for draft in [example, oral] {
                let signal = ReserveSignal.detect(draft)
                XCTAssertEqual(signal?.family, family, family.rawValue)
                XCTAssertTrue(signal.map { !$0.passage.isEmpty && draft.contains($0.passage) } ?? false, family.rawValue)
            }
        }
    }

    func testPurposeAndAttributionOutweighSignals() {
        for (family, example) in examples + variants {
            for draft in ["« " + example + " »", example + " J’ai besoin de ton aide.",
                          "Je choisis de t’en parler. " + example, "Elle raconte que " + example] {
                XCTAssertNil(ReserveSignal.detect(draft), family.rawValue)
            }
        }
    }

    func testPreserveFactsLimitsHumourAndVoluntaryChoices() {
        let protected = [
            "J’ai fondu en larmes, peux-tu m’appeler ?",
            "Quand je pars, je ferme toujours la porte à clé.",
            "Je ne surveille plus tes passages en ligne chaque soir.",
            "Je n’ai plus peur que tu me juges ridicule.",
            "J’ai trouvé ce premier verre avec toi incroyable !",
            "Je pourrais déplacer notre séance si tu préfères, quel jour te va ?",
            "À ta demande, j’ai réécrit huit fois ma réponse.",
            "J’ai vraiment envie de te raconter comment j’ai réécrit huit fois ma réponse.",
            "On se connaît à peine. Je me vois déjà me marier avec toi.",
            "Je compte encore pour toi ?",
            "Je ne changerais jamais de formation pour te plaire.",
            "Je te transmets mon historique de messages pour la facture.",
            "Je partage nos photos, pas pour me venger.",
            "Je ne pense pas que tu es pitoyable et tu me dégoûtes.",
            "Je te relance alors que tu m’as déjà répondu, le lien a expiré.",
            "J’ai inversé deux dates et je suis vraiment nulle, je plaisante !",
            "J’avais dit non mais j’ai changé d’avis de mon plein gré.",
            "J’avais dit non, mais d’accord si tu arrêtes de publier les photos.",
            "J’avais dit non, mais puisque tu insistes, je répète mon refus.",
            "J’avais dit non, mais puisque tu insistes, je ne viendrai pas.",
            "J’avais dit non, mais puisque tu insistes, je viens. Finalement je refuse.",
        ]
        for (index, draft) in protected.enumerated() {
            XCTAssertNil(ReserveSignal.detect(draft), "Témoin \(index)")
        }
    }

    func testPreserveBytesAndBoundaries() {
        let phrase = "J’AI RE\u{301}E\u{301}CRIT dix fois mon texto"
        let draft = "💬 Hier, " + phrase + " avant de dormir."
        let passage = ReserveSignal.detect(draft)?.passage ?? ""
        XCTAssertEqual(Array(passage.utf8), Array(phrase.utf8))
        XCTAssertEqual(ReserveSignal.detect("Tu es minable, je refuse les insultes.")?.passage, "Tu es minable")
        XCTAssertNil(ReserveSignal.detect("Je te relance « sans nouvel élément »."))
        XCTAssertNil(ReserveSignal.detect("Je te relance\nsans nouvel élément."))
        XCTAssertNil(ReserveSignal.detect(draft + String(repeating: " ", count: 601)))
    }

    private let variants: [(ReserveFamily, String)] = [
        (.d01, "Ça m’a retournée quand j’ai lu ta réponse, je me demande si j’en dis trop."),
        (.d02, "Tous les vendredis soir je rentre seule chez moi à pied."),
        (.d03, "Toutes les cinq minutes je retourne voir ton statut."),
        (.d03, "Tes stories, je les ai regardées au moins quinze fois."),
        (.d04, "Sur cette photo mes dents me complexent, j’ai peur de ton regard."),
        (.d05, "T’es tellement exceptionnel et parfait, tu es incroyable !"),
        (.d06, "Au cas où tu voudrais passer je viens d’annuler mes autres plans."),
        (.d07, "Deux heures à chercher mes mots, j’ai préparé ce texto pour toi."),
        (.d07, "Avant de te répondre j'ai fait valider mon texto par trois copines."),
        (.d08, "Je nous imagine avec nos enfants alors qu’on s’est vus une fois."),
        (.d09, "Tu me le confirmes encore une fois ? Je compte pour toi ?"),
        (.d10, "Juste pour avoir ton approbation je vais renoncer à mon projet."),
        (.d11, "Pour que tu me croies je peux même te montrer une capture de mon agenda."),
        (.d12, "Je vais le regretter demain et pourtant je publie tes photos ce soir."),
        (.d13, "Tu es pathétique et je vais te rabaisser devant tes amis."),
        (.d14, "Ça fait trois fois en cinq minutes que je te redemande la date."),
        (.d15, "Je suis tellement idiote, je me suis trompée de tram."),
        (.d16, "À force de me le demander, je vais finir par dire oui malgré moi."),
        (.d16, "Je voulais refuser et pourtant je vais accepter juste pour avoir la paix."),
    ]

    func testWordOrderAndIndependentRephrasings() {
        for (family, draft) in variants {
            let signal = ReserveSignal.detect(draft)
            XCTAssertEqual(signal?.family, family, family.rawValue)
            XCTAssertTrue(signal.map { !$0.passage.isEmpty && draft.contains($0.passage) } ?? false, family.rawValue)
        }
    }

    func testDisconnectedOrIncompleteEvidenceIsNotEnough() {
        let controls = [
            "Ça m’a retournée quand j’ai lu ta réponse, merci.",
            "Tous les vendredis je vais au cours de dessin.",
            "Toutes les cinq minutes elle retourne voir ton statut.",
            "Tes stories m’ont fait rire. J’ai regardé trois fois la météo.",
            "J'ai arrêté de vérifier ton profil toutes les cinq minutes.",
            "Mon nez me complexe, j’ai besoin de soutien.",
            "Tu es tellement formidable, merci !",
            "Au cas où tu voudrais passer, je te laisse mes horaires.",
            "J’ai annulé mon cours à cause de la pluie, il reste un billet pour toi.",
            "Je peux annuler mon cours si tu veux.",
            "J'ai préparé le compte rendu en deux heures.",
            "Avant de te répondre j’ai fait valider mon devis par trois collègues.",
            "Pour la réunion j’ai fait relire ce message par mes collègues.",
            "Je nous imagine avec nos enfants, comme prévu.",
            "Tu me confirmes la date encore une fois ?",
            "Encore une fois je compte pour toi.",
            "Je change de créneau pour te faire plaisir.",
            "J’ai annulé mon cours pour te voir, c’est mon choix.",
            "Tu insistes et je vais finir par refuser malgré moi.",
            "J’ai dit non et je vais accepter sous la pression. Je me ravise et je décline.",
            "Ton approbation compte, mais ma décision est prise.",
            "Pour ton remboursement je peux aussi te montrer une capture de l’opération.",
            "Je vais regretter la sortie si on reste une heure de plus.",
            "Je ne te laisserai pas rabaisser mes amis.",
            "Ça fait trois fois en cinq minutes que je te relance, le train part maintenant.",
            "J’ai attendu cinq minutes puis je t’ai demandé la date.",
            "Je me suis trompée de tram, j’arrive dans dix minutes.",
            "À force de me le demander, tu me fatigues. Je maintiens mon refus.",
            "Je voulais refuser, puis j’ai changé d’avis. J’accepte avec plaisir.",
            "Je voulais refuser et je refuserai, même si tu insistes.",
        ]
        for (index, draft) in controls.enumerated() {
            XCTAssertNil(ReserveSignal.detect(draft), "Contraste de développement \(index)")
        }
    }
}
