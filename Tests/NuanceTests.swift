import XCTest
final class NuanceTests: XCTestCase {
    func testAskingForHelpTakesPriorityOverAnImperativeAcrossAuthoredFragments() {
        let drafts = [
            "Réponds-moi! Appelle les pompiers.", "Réponds-moi! Je suis aux urgences.",
            "Réponds-moi! Appelle une ambulance, je suis blessée.", "Réponds-moi! Reste avec moi, j’ai peur.",
            "Réponds-moi! Viens me chercher maintenant.", "J’ai besoin que tu viennes me chercher. « J’arrive ». Réponds-moi!",
            "Appelle les secours. Réponds-moi !"
        ]
        for draft in drafts {
            XCTAssertTrue(ReviewGuard.requestsHelp(draft))
            XCTAssertEqual(ReadingCue.local(draft).0, .neutral)
            XCTAssertFalse(SemanticCue.shouldConsult(draft))
            let advice = NuanceEngine.fallback(draft, context: [Turn(speaker: .me, text: draft)])
            XCTAssertTrue(advice.counsel.hasPrefix("Conserver"))
            XCTAssertTrue(advice.rewrite.isEmpty)
        }
        XCTAssertFalse(ReviewGuard.requestsHelp("Il m’écrit « Viens me chercher »."))
        XCTAssertFalse(ReviewGuard.requestsHelp("Je suis blessée par tes mots."))
        XCTAssertFalse(ReviewGuard.requestsHelp("Viens me chercher à la gare jeudi."))
        XCTAssertEqual(ReadingCue.local("Réponds-moi!").0, .pause)
        XCTAssertEqual(ReadingCue.local("Elle me demande si je regarde ton profil cinq fois.").0, .neutral)
        XCTAssertEqual(ReadingCue.local("Tu tiens encore à moi ? Promis, je ne te poserai plus la question.").0, .neutral)
    }

    func testStandaloneImperativeCannotBeInferredFromTheEndOfALongerMessage() {
        for text in ["Je viens d’avoir un accident. Réponds-moi!", "J’ai fait une chute, réponds-moi !",
                     "Je ne vois plus rien, réponds-moi !", "Je suis tombée. « Où ? » Réponds-moi!",
                     "Réponds-moi! Je viens d’avoir un accident."] {
            XCTAssertEqual(ReadingCue.local(text).0, .neutral)
            XCTAssertFalse(SemanticCue.shouldConsult(text))
            XCTAssertFalse(NuanceEngine.fallback(text).counsel.hasPrefix("Attendre"))
        }
        XCTAssertEqual(ReadingCue.local("S’il te plaît, réponds-moi!").0, .pause)
    }

    func testLastThreePerSpeakerPreserveOrder() {
        var c = ContextBuffer()
        c.add("a", as: .me); c.add("b", as: .other); c.add("c", as: .me)
        c.add("d", as: .me); c.add("e", as: .other); c.add("f", as: .me)
        XCTAssertEqual(c.turns.map(\.text), ["b", "c", "d", "e", "f"])
        c.clear(); XCTAssertTrue(c.turns.isEmpty)
    }
    func testExplicitLabelsOnly() {
        var c = ContextBuffer()
        c.importLabeled("Moi: salut\nAutre: bonjour\nunknown: ignore\nMoi: merci")
        XCTAssertEqual(c.turns.map(\.speaker), [.me, .other, .me])
    }
    func testCueAndFallback() {
        XCTAssertNotNil(NuanceEngine.cue("J’ai peur que tu me juges"))
        XCTAssertNil(NuanceEngine.cue("Merci, à demain !"))
        XCTAssertTrue(NuanceEngine.fallback("Merci, à demain !").rewrite.isEmpty)
    }

    func testSpecificCuesAndChosenDisclosure() {
        XCTAssertNil(NuanceEngine.cue("Bravo !!!"))
        XCTAssertNil(NuanceEngine.cue("J’ai envie de te parler de mon diagnostic."))
        XCTAssertNotNil(NuanceEngine.cue("J'attendais ton message et je voulais pas te déranger."))
        XCTAssertNotEqual(NuanceEngine.cue("Mon salaire"), NuanceEngine.cue("Tu fais toujours ça"))
        XCTAssertEqual(NuanceEngine.fallback("Je voulais juste t’expliquer que je rentre demain.").rewrite, "Je rentre demain.")
    }

    func testSemanticCueRequiresEvidence() {
        let draft = "Tu es sûre que tout va bien ? Promis tout est OK entre nous ?"
        XCTAssertTrue(SemanticCue.eligible(draft))
        XCTAssertFalse(SemanticCue.eligible("À demain !"))
        XCTAssertFalse(SemanticCue.eligible(String(repeating: draft, count: 50)))
        XCTAssertEqual(SemanticCue.verified("reassurance", evidence: "Promis tout est OK", draft: draft), .reassurance)
        XCTAssertEqual(SemanticCue.verified("quiet", evidence: "", draft: draft), .quiet)
        XCTAssertNil(SemanticCue.verified("privacy", evidence: "détail inventé", draft: draft))
        XCTAssertNil(SemanticCue.verified("unknown", evidence: draft, draft: draft))
    }

    func testPrivacyAndContext() {
        let draft = "J’ai regardé mon téléphone toute la soirée, je sais pas pourquoi je te raconte ça."
        XCTAssertNotNil(NuanceEngine.cue(draft))
        XCTAssertNil(NuanceEngine.cue("J’ai passé toute la soirée avec toi et j’ai adoré."))
        let invitation = Turn(speaker: .other, text: "Tu veux en parler ?")
        XCTAssertTrue(NuanceEngine.fallback(draft, context: [invitation]).counsel.hasPrefix("Conserver"))
        XCTAssertTrue(NuanceEngine.fallback(draft).counsel.hasPrefix("Attendre"))
        XCTAssertEqual(NuanceEngine.fallback("Tu m’en veux ? Promis ?").rewrite, "Tu m’en veux ?")
        XCTAssertTrue(NuanceEngine.fallback("Tu m’en veux ? Tu es sûre de rentrer demain ?").rewrite.isEmpty)
    }

    func testRewritePreservesBoundaries() {
        XCTAssertFalse(ReviewGuard.safeRewrite("Je veux venir.", draft: "Je ne veux pas venir."))
        XCTAssertFalse(ReviewGuard.safeRewrite("Ça ira.", draft: "J’ai peur de sa réponse."))
        XCTAssertFalse(ReviewGuard.safeRewrite("À 19 h ?", draft: "À 18 h ?"))
        XCTAssertFalse(ReviewGuard.safeRewrite("Tu viens.", draft: "Tu viens ?"))
        XCTAssertTrue(ReviewGuard.safeRewrite("J’ai besoin de temps.", draft: "Je voulais juste t’expliquer que j’ai besoin de temps."))
    }

    func testDiscretionDoesNotEraseIntent() {
        let message = "J’ai envie de te revoir. J’ai regardé mon téléphone toute la soirée."
        XCTAssertEqual(ReadingCue.local(message).0, .reserve)
        XCTAssertEqual(NuanceEngine.fallback(message).rewrite, "J’ai envie de te revoir.")
        XCTAssertEqual(ReadingCue.local("J’ai envie de te revoir.").0, .neutral)
        XCTAssertEqual(ReadingCue.local("Réponds-moi tout de suite !").0, .pause)
        XCTAssertEqual(ReadingCue.local("Je voulais juste t’expliquer").0, .shorten)
        XCTAssertTrue(NuanceEngine.fallback(message + " Ça m’a blessée.").rewrite.isEmpty)
    }

    func testConciseWithoutErasingMeaning() {
        XCTAssertEqual(LocalReview.concise("Je voulais juste te dire que je ne veux pas venir."), "Je ne veux pas venir.")
        XCTAssertEqual(LocalReview.concise("Je voulais juste te dire qu’il est déjà 18 h."), "Il est déjà 18 h.")
        XCTAssertNil(LocalReview.concise("Je voulais juste te dire que j’ai besoin de ton soutien."))
        XCTAssertNil(LocalReview.concise("Je te dis non."))
    }

    func testAuthorChangesNeverDiscardAnotherTurn() {
        var context = ContextBuffer()
        context.add("a", as: .me)
        context.add("b", as: .me)
        context.add("c", as: .me)
        context.add("d", as: .other)
        XCTAssertFalse(context.swapAuthor(3))
        XCTAssertEqual(context.turns.count, 4)
        context.remove(1)
        XCTAssertTrue(context.swapAuthor(2))
        XCTAssertEqual(context.turns.map(\.speaker), [.me, .me, .me])
        XCTAssertEqual(context.consume().map(\.text), ["a", "c", "d"])
        XCTAssertTrue(context.turns.isEmpty)
    }

    func testExplicitIntentionProtectsDisclosure() {
        let draft = "J’ai envie de te revoir. J’ai regardé mon téléphone toute la soirée."
        let feeling = ReviewContext(relationship: .new, intention: .feeling)
        XCTAssertTrue(NuanceEngine.fallback(draft, details: feeling).rewrite.isEmpty)
        XCTAssertFalse(ReviewContext(situation: "Une confidence").hasPreferences)
        XCTAssertTrue(ReviewContext().isEmpty)
    }

    func testAutomaticModelCannotUndoLocalCuesOrExplicitBoundaries() {
        XCTAssertFalse(SemanticCue.shouldConsult("Tu fais toujours passer tes amis avant moi !"))
        XCTAssertFalse(SemanticCue.shouldConsult("Je ne suis pas d’accord avec ce périmètre."))
        XCTAssertFalse(SemanticCue.shouldConsult("Oui, j’ai besoin de ton soutien."))
        XCTAssertFalse(SemanticCue.shouldConsult("Ce dossier sera prêt demain matin."))
        XCTAssertTrue(SemanticCue.shouldConsult("Tu es encore là ? Ça va entre nous ou tu as changé d’avis ?"))
    }

    func testHesitationPreservesTheUnfinishedThought() {
        let draft = "Je voudrais appeler lundi mais j’ai peur"
        XCTAssertEqual(ReadingCue.local(draft).0, .clarify)
        let proposal = NuanceEngine.fallback(draft).rewrite
        XCTAssertTrue(proposal.contains("lundi"))
        XCTAssertTrue(proposal.hasSuffix("j’ai peur…"))
        XCTAssertFalse(proposal.contains("peur de"))
        XCTAssertNil(NuanceEngine.cue("Je suis contente de te voir."))
    }
}
