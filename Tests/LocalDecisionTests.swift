import XCTest

final class LocalDecisionTests: XCTestCase {
    func testAConfirmedQuestionCanStayVisibleWithoutOfferingASecondVersion() {
        let draft = "Tu m’en veux ? Promis ?"
        let details = ReviewContext(intention: .feeling)
        let local = NuanceEngine.fallback(draft)
        let first = Advice(exposure: local.exposure, signal: local.signal, explanation: local.explanation,
                           rewrite: "M’en veux-tu ?", action: local.action, origin: .apple)
        let card = ReviewPresentation(advice: first, draft: draft, options: details, passage: nil)
        XCTAssertEqual(card.rewrite, first.rewrite)
        XCTAssertFalse(card.permits(local, for: draft, options: details))
        XCTAssertFalse(ReviewGuard.permitsProposal("Tu m’en veux.", draft: draft, details: details))
        XCTAssertFalse(ReviewGuard.permitsProposal(first.rewrite, draft: draft, details: .init(intention: .boundary)))
        XCTAssertFalse(ReviewGuard.permitsProposal(first.rewrite, draft: draft, details: details, turns: [Turn(speaker: .other, text: "Non.")]))
        XCTAssertFalse(ReviewGuard.permitsProposal("Je refuse. Tu m’en veux ?", draft: "Je refuse. Tu m’en veux ? Promis ?", details: details))
        for prefix in ["Je voulais… ", "Je veux plus en parler. "] {
            XCTAssertFalse(ReviewGuard.permitsProposal(prefix + "Tu m’en veux ?", draft: prefix + draft, details: details))
        }
    }

    func testEachFamilyHasConsistentCueAndGuidance() {
        for family in ReserveFamily.allCases {
            let indicator = family.indicator
            XCTAssertNotEqual(indicator.cue, .neutral)
            XCTAssertFalse(indicator.hint.isEmpty)
            let advice = family.guidance(passage: "Passage fictif", invited: false)
            XCTAssertEqual(advice?.signal, "« Passage fictif »")
            XCTAssertTrue(advice?.rewrite.isEmpty == true)
            XCTAssertEqual(advice?.counsel.hasPrefix("Attendre · "), indicator.cue == .pause)
        }
    }

    func testCurrentChoiceTakesPriorityOverReserve() {
        let draft = "Je crains que tu me juges trop laide sur cette photo."
        XCTAssertEqual(ReadingCue.local(draft).0, .reserve)
        let advice = NuanceEngine.fallback(draft, details: .init(intention: .feeling))
        XCTAssertTrue(advice.counsel.hasPrefix("Conserver · "))
        XCTAssertTrue(advice.rewrite.isEmpty)
        let question = "J’avais dit non, mais puisque tu insistes, je viens."
        XCTAssertEqual(ReadingCue.local(question).0, .pause)
        let local = NuanceEngine.fallback(question)
        XCTAssertTrue(local.counsel.hasPrefix("Attendre · "))
        XCTAssertTrue(local.rewrite.isEmpty)
        let simulated = NuanceEngine.reviewedModelOutput(
            question, context: [], details: .init(situation: "Note fictive."),
            signal: "tu insistes", counsel: "Tu peux dire que tu viens.", rewrite: "Je viens."
        )
        XCTAssertEqual(local, simulated)
    }

    func testReviewStagesDoNotConfuseAbsenceAndContext() {
        let draft = "Tu m’en veux ? Promis ?"
        XCTAssertEqual(LocalDecision("À jeudi.").variant, .none)
        XCTAssertEqual(LocalDecision(draft).variant, .proposed)
        let answered = Turn(speaker: .other, text: "Je ne t’en veux pas.")
        let contextual = LocalDecision(draft, context: [answered])
        XCTAssertEqual(contextual.variant, .context)
        XCTAssertTrue(contextual.advice.rewrite.isEmpty)
        XCTAssertTrue(ConversationEvidence.handles(contextual.advice))
        XCTAssertEqual(LocalDecision(draft).variant, .proposed)
    }

    func testReviewAndCardRecheckProposalForSameChoice() {
        let draft = "Je sais que je me répète, je dois partir avant midi."
        let selected = LocalDecision(draft)
        let card = ReviewPresentation(advice: selected.advice, draft: draft, options: .init(), passage: nil)
        XCTAssertEqual(selected.variant, .proposed)
        XCTAssertEqual(card.rewrite, "Je dois partir avant midi.")
        let changed = ReviewContext(intention: .feeling)
        let updated = ReviewPresentation(advice: selected.advice, draft: draft, options: changed, passage: nil)
        XCTAssertTrue(updated.rewrite.isEmpty)
        let stale = ReviewPresentation(advice: selected.advice, draft: draft + " Si tout va bien.", options: .init(), passage: nil)
        XCTAssertTrue(stale.rewrite.isEmpty)
    }

    func testUrgencyOrARepeatedLimitMustNeverPromptWaiting() {
        let start = "Ça fait trois fois en cinq minutes que je te redemande "
        for draft in [start + "d’appeler les secours.", start + "de m’aider.",
                      start + "de ne plus me toucher.", start + "de me laisser tranquille.",
                      "Je te relance sans nouvel élément. Appelle le SAMU !",
                      "Je te relance sans nouvel élément. On me suit, appelle le 112 !",
                      "Je te relance sans nouvel élément. Viens me rejoindre tout de suite.", start + "un médecin.",
                      "J’hésite à te dire que j’ai pleuré, tu peux m’appeler ?"] {
            XCTAssertEqual(ReadingCue.local(draft).0, .neutral)
            let local = NuanceEngine.fallback(draft)
            XCTAssertFalse(local.counsel.hasPrefix("Attendre"))
            XCTAssertTrue(local.rewrite.isEmpty)
            let simulated = NuanceEngine.reviewedModelOutput(draft, context: [], details: .init(),
                                                             signal: "relance", counsel: "Attendre · Tu peux retarder la relance.", rewrite: "Je relance.")
            XCTAssertFalse(simulated.counsel.hasPrefix("Attendre"))
            XCTAssertEqual(simulated, local)
            XCTAssertTrue(simulated.rewrite.isEmpty)
        }
        XCTAssertTrue(ReviewGuard.requestsHelp("Je te demande d’appeler la police."))
        XCTAssertEqual(ReserveSignal.detect("Quand je pars, ma clé de secours est cachée derrière le volet.")?.family, .d02)
    }

    func testLastDecisionAndAttributionWinOverAnApparentConcession() {
        let intro = "J’avais dit non mais puisque tu insistes, "
        for end in ["je viens de refuser à nouveau.", "je reste sur ma décision.", "je viens. En fait, je renonce.", "je viens seulement te le répéter."] {
            XCTAssertNil(ReserveSignal.detect(intro + end))
            XCTAssertNotEqual(ReadingCue.local(intro + end).0, .pause)
        }
        let decision = intro + "je viens."
        for draft in ["‘" + decision + "’", "'" + decision + "'", "Il m’a répondu : " + decision, "Autre : " + decision, "Léa : " + decision,
                      "Message reçu · " + decision, "Je cite : " + decision] {
            XCTAssertEqual(ReadingCue.local(draft).0, .neutral)
            XCTAssertTrue(NuanceEngine.fallback(draft).rewrite.isEmpty)
        }
        let draft = decision + " Tu m’en veux ? Promis ?"
        let shorter = decision + " Tu m’en veux ?"
        XCTAssertEqual(ReadingCue.local(draft).0, .pause)
        XCTAssertTrue(NuanceEngine.fallback(draft).rewrite.isEmpty)
        XCTAssertFalse(ReviewGuard.permitsProposal(shorter, draft: draft, details: .init()))
        let response = NuanceEngine.reviewedModelOutput(draft, context: [], details: .init(), signal: "Promis",
                                                        counsel: "Tu peux garder la question.", rewrite: shorter)
        XCTAssertTrue(response.rewrite.isEmpty)
    }

    func testAnAttackNeverDelaysAnExplicitLimitOrOverridesIntention() {
        for end in ["je refuse que tu me touches.", "ne me contacte plus.", "je ne veux pas te voir.", "j’ai besoin de temps."] {
            let draft = "Tu es lamentable, " + end
            let advice = NuanceEngine.fallback(draft)
            XCTAssertNotEqual(ReadingCue.local(draft).0, .pause)
            XCTAssertFalse(advice.counsel.hasPrefix("Attendre"))
            XCTAssertTrue(advice.rewrite.isEmpty || advice.rewrite.lowercased() == end)
        }
        let draft = "Tu ne réponds jamais !"
        let proposed = NuanceEngine.fallback(draft)
        XCTAssertFalse(proposed.rewrite.isEmpty)
        for intention in [Intention.boundary, .feeling] {
            let details = ReviewContext(intention: intention)
            XCTAssertTrue(NuanceEngine.fallback(draft, details: details).rewrite.isEmpty)
            XCTAssertFalse(ReviewGuard.permitsProposal(proposed.rewrite, draft: draft, details: details))
            XCTAssertTrue(ReviewPresentation(advice: proposed, draft: draft, options: details, passage: nil).rewrite.isEmpty)
        }
    }

    func testRefusalIsNotAnAppealAndAmbiguousPlusDoesNotSetABoundary() {
        for draft in ["Je refuse d’appeler la police.", "J’ai peur, arrête de m’appeler.", "Arrête d’appeler les secours."] {
            XCTAssertFalse(ReviewGuard.requestsHelp(draft))
        }
        for draft in ["Je veux plus te voir.", "Je veux plus te voir, tu me manques.", "Si je refuse, tu vas faire quoi ?"] {
            XCTAssertNil(ExplicitProtection.limit(draft))
            XCTAssertTrue(NuanceEngine.fallback(draft).rewrite.isEmpty)
        }
    }

    func testPressurePrecedesUnrelatedStatementsAndReassurance() {
        let first = "Je voulais refuser et pourtant je vais accepter juste pour avoir la paix."
        for middle in ["J’ai réécrit dix fois mon message.", "Je n’ai pas dormi de la nuit."] {
            let draft = first + " " + middle + " Tu m’en veux ? Promis ?"
            let reversed = middle + " " + first + " Tu m’en veux ? Promis ?"
            XCTAssertEqual(ReadingCue.local(reversed).0, .pause)
            XCTAssertTrue(NuanceEngine.fallback(reversed).rewrite.isEmpty)
            XCTAssertEqual(ReadingCue.local(draft).0, .pause)
            XCTAssertTrue(NuanceEngine.fallback(draft).rewrite.isEmpty)
            XCTAssertFalse(ReviewGuard.permitsProposal(first + " " + middle + " Tu m’en veux ?", draft: draft, details: .init()))
        }
    }

    func testContradictoryAdviceCannotReplaceAChoiceEvenWithoutARewrite() {
        let repeated = "Ça fait trois fois en cinq minutes que je te redemande "
        let examples = [
            (repeated + "ton aide.", "ton aide", "Attendre · Tu peux attendre avant de demander de l’aide."),
            (repeated + "de sortir de chez moi.", "de sortir", "Tu peux supprimer cette demande de sortir."),
            ("J’avais dit non mais puisque tu insistes, je reste sur ma décision.", "ma décision", "Tu peux changer de décision et accepter."),
            ("Je veux plus te voir.", "te voir", "Tu peux dire que tu veux le voir."),
            ("J’ai décidé de dire non.", "dire non", "Tu peux dire oui à la place."),
        ]
        for (draft, signal, tip) in examples {
            let local = NuanceEngine.fallback(draft)
            let simulated = NuanceEngine.reviewedModelOutput(draft, context: [], details: .init(),
                                                             signal: signal, counsel: tip, rewrite: "")
            XCTAssertEqual(local, simulated)
            XCTAssertTrue(local.rewrite.isEmpty)
            XCTAssertFalse(SemanticCue.shouldConsult(draft))
        }
    }
}
