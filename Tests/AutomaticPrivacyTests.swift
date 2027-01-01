import Foundation
import XCTest

final class AutomaticPrivacyTests: XCTestCase {
    private func accepts(_ draft: String) -> Bool {
        AutomaticPrivacy.allows(MacInput(draft, received: "", options: .init()))
    }

    func testEverydayFrenchAndEnglish() {
        for text in ["Tu m’en veux ?", "Je t’aime", "Je suis là", "T’es où maintenant ?", "Je suis épuisée", "Je te déteste", "Vraiment désolée",
                     "J’ai trop pensé à toi toute la nuit ❤️", "J'ai trop envie de te revoir !!!",
                     "On se retrouve demain à 19h30 ?", "Je peux venir demain 👩‍🚀", "Are you angry with me?"] {
            XCTAssertTrue(accepts(text), text)
        }
    }

    func testNoReceivedTextOrFreeFormContext() throws {
        let context = ReviewContext(relationship: .friend, intention: .reserve, situation: "Note pour moi")
        let draft = "Tu veux toujours venir demain ?"
        let safe = MacInput(draft, received: "", options: context)
        XCTAssertTrue(AutomaticPrivacy.allows(safe))
        XCTAssertFalse(String(decoding: try JSONEncoder().encode(safe), as: UTF8.self).contains(context.situation))
        let withReply = MacInput(draft, received: "Jeudi c’est parfait.", options: context)
        XCTAssertTrue(withReply.allowed)
        XCTAssertFalse(AutomaticPrivacy.allows(withReply))
        for field in ["relation", "intention"] {
            var values = ["draft": draft, "received": "", "relation": "", "intention": ""]
            values[field] = "Valeur libre"
            let input = try JSONDecoder().decode(MacInput.self, from: JSONEncoder().encode(values))
            XCTAssertFalse(AutomaticPrivacy.allows(input))
        }
    }

    func testShortOrUnfinishedDraftsStayLocal() {
        for draft in ["", "  ", "Ça va", "😊 😊", "Coucouuuu", "Je voudrais te dire que",
                      "Ce serait mieux d’", "Je préfère attendre parce que…", "Please send me the"] {
            XCTAssertFalse(accepts(draft), draft)
        }
    }

    func testSensitiveDraftsStayLocalEvenAfterNormalization() {
        for draft in ["Mon mot de passe est fictif", "Voici mon mot_de_passe", "C’est mon n° de téléphone",
                      "Je suis au 12 chemin des étoiles", "Je reste à l’appartement 3", "My name is Example",
                      "Je suis sous antibiotiques", "Une consultation chez le psy", "I need my medication",
                      "C’est le compte de ma banque", "Je te dois 40 €", "Le numéro est 1 2 3", "Essaie 1 2 3", "Je suis au 4 place du Jeu",
                      "Garde bien １２３", "Voici abc42xyz", "Mon pseudo est Exemple", "C’est bien Example24", "Voici exemple.xyz/page", "Regarde exemple．test",
                      "Écris à moi＠exemple.test", "Regarde exemple point com", "Voici mon pаssword",
                      "Regarde le mess\u{202E}age", "Voici ce faux m\u{200D}ot", "Motif\u{2028}invisible"] {
            XCTAssertFalse(accepts(draft), draft)
        }
    }
}
