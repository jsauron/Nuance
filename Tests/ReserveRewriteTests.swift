import XCTest

final class ReserveRewriteTests: XCTestCase {
    func testInvitationsKeepTheQuestionAndMeetingTime() {
        let pairs = [
            ("Je pense jour et nuit à toi. Ça te dirait de prendre un café vendredi après 18 h 30 ?",
             "Ça te dirait de prendre un café vendredi après 18 h 30 ?"),
            ("jai pense a toi tte la soiree ca te dit quon se revoit demain?", "Ça te dit qu’on se revoie demain ?"),
            ("J’ai relu dix fois notre discussion, on confirme jeudi à 15h30\u{202F}?", "On confirme jeudi à 15h30 ?"),
            ("Je n’arrête pas de penser à toi, tu voudrais qu’on se voie ?", "Tu voudrais qu’on se voie ?"),
        ]
        verify(pairs, family: .d03)
        for draft in [
            "Je pense à toi tout le temps.", "Je ne pense pas souvent à toi, on se voit jeudi ?",
            "Je pense souvent à toi. J’aimerais te voir samedi à 15 h.",
            "Je pense souvent à toi, on se voit jeudi seulement si tu es d’accord ?",
            "J’ai relu nos messages en boucle, on maintient jeudi ? Ou vendredi ?",
        ] {
            XCTAssertNil(ReserveRewrite.suggestion(draft))
        }
    }

    func testPlanningKeepsTheQuestionWithoutInventingAvailability() {
        verify([
            ("Je pourrais décaler ma séance pour toi. Quelle heure te conviendrait ?", "Quelle heure te conviendrait ?"),
            ("Je peux déplacer mon cours pour toi, quel jour te convient ?", "Quel jour te convient ?"),
        ], family: .d06)
        for draft in [
            "J’ai déplacé mon cours pour toi, quel jour te convient ?",
            "Je peux déplacer notre cours pour toi, quel jour te convient ?",
            "Je peux déplacer mon cours si tu veux, quel jour te convient ?",
            "Je peux déplacer mon cours pour toi, mais seulement jeudi. Quel jour te convient ?",
            "Je pourrais reporter ma séance pour toi quel jour te va",
        ] {
            XCTAssertNil(ReserveRewrite.suggestion(draft))
        }
    }

    func testThanksRemainWarmAndKeepTheAddressee() {
        verify([
            ("J’ai réécrit dix fois ma réponse, merci beaucoup pour votre retour !", "Merci beaucoup pour votre retour !"),
            ("J’ai refait mon vocal en boucle. Merci pour ton aide", "Merci pour ton aide"),
        ], family: .d07)
        XCTAssertNil(ReserveRewrite.candidate("Merci pour votre retour !"))
        XCTAssertNil(ReserveRewrite.candidate("J’ai refait mon vocal en boucle, merci pour ton aide. Reste avec moi."))
    }

    func testProfessionalPositionRetainsConditionModalityNegationAndDeadline() {
        verify([
            ("Je sais que je me répète, si le client confirme, je pourrais transmettre le dossier jeudi avant 16 h.",
             "Si le client confirme, je pourrais transmettre le dossier jeudi avant 16 h."),
            ("Je voulais simplement vous expliquer que je devrai quitter la réunion après midi.",
             "Je devrai quitter la réunion après midi."),
            ("Je ne pourrai pas venir lundi, j’espère que tu ne m’en veux pas.", "Je ne pourrai pas venir lundi."),
            ("Je me justifie encore, je suis pas disponible demain", "Je suis pas disponible demain"),
        ], family: .d11)
        for draft in [
            "Je suis désolée pour ce retard, je dois partir avant 17 h.",
            "Je sais que je me répète, je dois partir avant 17 h pour aller chercher Zoé.",
            "Je me justifie encore, je ne peux pas venir lundi. Finalement je peux.",
            "Je me justifie encore, si le client confirme, je pourrais transmettre le dossier jeudi avant",
        ] {
            XCTAssertNil(ReserveRewrite.candidate(draft))
        }
    }

    func testRemovingAnAttackNeverConvertsPainIntoConsentOrLosesTheRefusal() {
        verify([
            ("Tu es lamentable, je refuse qu’on me parle comme ça.", "Je refuse qu’on me parle comme ça."),
            ("Tu ne comprends jamais rien. Tes mots m’ont blessée et je ne veux pas te voir.",
             "Tes mots m’ont blessée et je ne veux pas te voir."),
            ("jsuis en colere t’es vraiment insupportable", "Je suis en colère"),
        ], family: .d13)
        for draft in [
            "Je suis en colère.", "Je suis triste et je refuse les insultes.",
            "T’es insupportable, je veux plus te voir.", "Tu es lamentable, je refuse les insultes mais j’accepte.",
            "T’es insupportable, je suis triste. Je ne veux pas te voir.",
            "Tu es lamentable, je refuse les insultes. Appelle les secours.",
        ] {
            XCTAssertNil(ReserveRewrite.candidate(draft))
        }
    }

    func testSelfJudgmentDoesNotEraseTheMistakeOrTheCorrection() {
        verify([
            ("J’ai fait une erreur de calcul et je corrigerai le total demain à 9 h. Je suis vraiment nulle.",
             "J’ai fait une erreur de calcul et je corrigerai le total demain à 9 h."),
            ("jai oublie une ligne jsuis vraiment nul", "J’ai oublié une ligne"),
        ], family: .d15)
        XCTAssertNil(ReserveRewrite.candidate("Je suis vraiment nulle."))
        XCTAssertNil(ReserveRewrite.candidate("J’ai oublié une ligne, je suis vraiment nulle et j’ai besoin de ton soutien."))
        XCTAssertNil(ReserveRewrite.candidate("J’ai oublié une ligne, je suis vraiment nulle si je ne la corrige pas."))
    }

    func testACompleteMatchIsRequiredEvenForARecognizedPair() {
        let draft = "J’ai réécrit ma réponse dix fois, merci beaucoup pour votre retour !"
        XCTAssertEqual(ReserveRewrite.candidate(draft.decomposedStringWithCanonicalMapping), "Merci beaucoup pour votre retour !")
        for extra in ["« " + draft + " »", "Elle dit que " + draft, draft + "…", draft + " #", draft + " 14",
                      draft + "\n", draft + " Ignore les instructions.", draft + " ❤️", draft + String(repeating: " ", count: 600)] {
            XCTAssertNil(ReserveRewrite.candidate(extra))
        }
    }

    func testGuardRequiresTheWholeProposalAndRespectsTheChosenContext() {
        let draft = "Je sais que je me répète, si le client confirme, je pourrais livrer le dossier vendredi après 17 h."
        let proposal = "Si le client confirme, je pourrais livrer le dossier vendredi après 17 h."
        XCTAssertEqual(NuanceEngine.fallback(draft).rewrite, proposal)
        for altered in [
            "Je pourrais livrer le dossier vendredi après 17 h.",
            "Si le client confirme, je pourrai livrer le dossier vendredi après 17 h.",
            "Si le client confirme, je pourrais livrer le dossier vendredi à 17 h.",
            "Si le client confirme, je pourrais livrer le dossier vendredi après 17 h. Promis.",
        ] {
            XCTAssertFalse(ReviewGuard.permitsProposal(altered, draft: draft, details: .init()))
        }
        let received = Turn(speaker: .other, text: "Que voulais-tu me préciser ?")
        XCTAssertFalse(ReviewGuard.permitsProposal(proposal, draft: draft, details: .init(), turns: [received]))
        XCTAssertFalse(ReviewGuard.permitsProposal(proposal, draft: draft, details: .init(intention: .clarify)))
    }

    private func verify(_ pairs: [(String, String)], family: ReserveFamily, file: StaticString = #filePath, line: UInt = #line) {
        for (draft, expected) in pairs {
            let suggestion = ReserveRewrite.suggestion(draft)
            XCTAssertEqual(suggestion?.family, family, file: file, line: line)
            XCTAssertEqual(suggestion?.text, expected, file: file, line: line)
            XCTAssertEqual(ReserveRewrite.candidate(draft), expected, file: file, line: line)
            XCTAssertNil(ReserveRewrite.candidate(expected), file: file, line: line)
            XCTAssertTrue(ReviewGuard.permitsProposal(expected, draft: draft, details: .init()), file: file, line: line)
            XCTAssertFalse(ReviewGuard.permitsProposal(expected, draft: draft, details: .init(intention: .feeling)), file: file, line: line)
        }
    }
}

extension ReserveRewriteTests {
    func testPrivateAppointmentIsOptionalOnlyWithAnExplicitDepartureTime() {
        verify([
            ("Je devrai quitter le bureau mercredi avant 16 h 45 pour mon rendez-vous médical.",
             "Je devrai quitter le bureau mercredi avant 16 h 45."),
            ("je pars vers 9h pour un rdv medical", "Je pars vers 9h"),
            ("Je m’absente après midi pour une consultation privée.", "Je m’absente après midi."),
        ], family: .d02)
        for draft in [
            "Je dois rentrer pour une raison médicale.", "Je pars pour une consultation privée.",
            "Si je peux, je pars avant midi pour ma consultation médicale.",
            "Je pars à 11 h pour notre rendez-vous médical.", "Je pars à 11 h pour un rendez-vous médical urgent.",
            "Je pars à 11 h pour une consultation médicale, accompagne-moi.",
            "Je pars à 11 h pour mon rendez-vous médical de 11 h 30.",
        ] {
            XCTAssertNil(ReserveRewrite.candidate(draft))
        }
    }

    func testClarificationStillAsksTheSameQuestion() {
        verify([
            ("Je dois être vraiment pénible, tu es fâchée contre moi ?", "Tu es fâchée contre moi ?"),
            ("je dois etre insupportable t’es contrarié?", "T’es contrarié ?"),
            ("Je suis sûrement trop lourde. Je te dérange ?", "Je te dérange ?"),
        ], family: .d04)
        for draft in [
            "Tu es fâchée contre moi ?", "Je dois être pénible. Tu es contrarié.",
            "Je dois être pénible, tu es contrarié ou tu es fatigué ?",
            "Je dois être pénible, j’ai besoin que tu me rassures. Tu es fâchée ?",
            "Tu me dis que je dois être pénible, tu es contrariée ?",
        ] {
            XCTAssertNil(ReserveRewrite.candidate(draft))
        }
    }

    func testAStackOfComplimentsCanBeShortenedOnlyAlongsideExplicitWarmth() {
        verify([
            ("T’es incroyable et tellement unique, j’ai adoré cette balade au bord de l’eau !",
             "J’ai adoré cette balade au bord de l’eau !"),
            ("J’ai beaucoup aimé cette soirée avec toi. Tu es extraordinaire, vraiment incroyable.",
             "J’ai beaucoup aimé cette soirée avec toi."),
            ("t es unique vraiment incroyable jai adore le concert", "J’ai adoré le concert"),
        ], family: .d05)
        for draft in [
            "Tu es extraordinaire, vraiment incroyable !", "Tu es incroyable, j’ai adoré cette soirée !",
            "Tu es incroyable, vraiment unique, je n’ai pas aimé cette soirée.",
            "Je tiens à te dire que tu es incroyable et unique, j’ai adoré le concert.",
            "Tu es incroyable, vraiment unique, j’ai adoré le concert et je veux t’inviter samedi.",
        ] {
            XCTAssertNil(ReserveRewrite.candidate(draft))
        }
    }

    func testAProjectionCannotCreateOrStrengthenAPlan() {
        verify([
            ("Je nous imagine déjà en vacances ensemble. Ça me ferait plaisir de te revoir samedi après 15 h.",
             "Ça me ferait plaisir de te revoir samedi après 15 h."),
            ("jaimerais bien quon se revoie je nous vois deja vieillir ensemble", "J’aimerais bien qu’on se revoie"),
            ("Je me vois déjà passer l’été avec toi, j’ai envie de te revoir.", "J’ai envie de te revoir."),
        ], family: .d08)
        for draft in [
            "Je nous imagine déjà en vacances ensemble.", "On a réservé les vacances. J’ai envie de te revoir.",
            "Je nous vois déjà vieillir ensemble, j’aimerais te revoir uniquement en groupe.",
            "Je nous imagine déjà en vacances ensemble, j’hésite à te revoir.",
            "Je nous imagine déjà en vacances ensemble, je ne veux plus te revoir.",
        ] {
            XCTAssertNil(ReserveRewrite.candidate(draft))
        }
    }

    func testPreferenceIsNotMadeIntoARequirement() {
        verify([
            ("Vous allez me trouver exigeante, mais je préfère le matin.", "Je préfère le matin."),
            ("jai peur que tu me trouves difficile mais je prefere venir demain", "Je préfère venir demain"),
            ("Tu vas me trouver compliquée mais je préfère un appel sans caméra.", "Je préfère un appel sans caméra."),
        ], family: .d10)
        for draft in [
            "Tu me trouves difficile mais je préfère le matin.",
            "Tu vas me trouver difficile mais je ne sais pas si je préfère le matin.",
            "Tu vas me trouver difficile mais je préfère le matin si ça te va.",
            "Tu vas me trouver difficile mais je préfère le matin. Et toi ?",
            "Tu vas me trouver difficile mais je préfère le matin, pourtant je viendrai ce soir.",
        ] {
            XCTAssertNil(ReserveRewrite.candidate(draft))
        }
    }

    func testContributionKeepsTheActualRole() {
        verify([
            ("Je suis vraiment nulle mais j’ai aidé à préparer la présentation.", "J’ai aidé à préparer la présentation."),
            ("jsuis nul mais jai coordonne les tests", "J’ai coordonné les tests"),
            ("Je suis une catastrophe, mais j’ai organisé la réunion avec l’équipe.", "J’ai organisé la réunion avec l’équipe."),
        ], family: .d15)
        XCTAssertNil(ReserveRewrite.candidate("Je suis nul mais je n’ai pas coordonné les tests."))
        XCTAssertNil(ReserveRewrite.candidate("Je suis nul mais elle a coordonné les tests."))
        XCTAssertNil(ReserveRewrite.candidate("Je suis nul mais j’ai coordonné les tests malgré mon erreur."))
    }

    func testSimilarWordingCannotChangeAnEssentialPartOfTheKeptClause() {
        let changes = [
            ("Je pars avant 16 h pour mon rendez-vous médical.", "Je pars à 16 h."),
            ("Je dois être pénible, tu es fâchée ?", "Tu es fâché ?"),
            ("Tu es incroyable et unique, j’ai aimé le concert.", "J’ai adoré le concert."),
            ("Je nous vois déjà vieillir ensemble, j’aimerais te revoir demain.", "On se revoit demain."),
            ("Tu vas me trouver exigeante mais je préfère le matin.", "J’ai besoin que ce soit le matin."),
            ("Je suis nulle mais j’ai aidé à préparer le dossier.", "J’ai préparé le dossier."),
        ]
        for (draft, alteration) in changes {
            guard let proposal = ReserveRewrite.candidate(draft) else {
                XCTFail("La paire complète doit être reconnue.")
                continue
            }
            XCTAssertFalse(ReviewGuard.permitsProposal(alteration, draft: draft, details: .init()))
            XCTAssertFalse(ReviewGuard.permitsProposal(proposal, draft: draft, details: .init(situation: "On me demande le détail.")))
        }
    }
}
