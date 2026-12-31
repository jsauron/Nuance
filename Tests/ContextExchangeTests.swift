import XCTest
#if canImport(UIKit)
    import UIKit
#endif

final class ContextExchangeTests: XCTestCase {
    func testExplicitOrderCorrectionAndRemoval() throws {
        let input = "Moi · Merci !\nMessage reçu · À 18:00 ?\nMoi : Oui 🇫🇷"
        let original = ContextExchange.confirmedTurns(in: input)
        XCTAssertEqual(original.map(\.speaker), [.me, .other, .me])
        XCTAssertEqual(original.map(\.text), ["Merci !", "À 18:00 ?", "Oui 🇫🇷"])
        let changed = try XCTUnwrap(ContextExchange(input).editing(1, text: "À 18:30 ?"))
        let received = try XCTUnwrap(ContextExchange(changed).changingSpeaker(at: 0))
        let trimmed = try XCTUnwrap(ContextExchange(received).removing(2))
        let result = ContextExchange.confirmedTurns(in: trimmed)
        XCTAssertEqual(result.map(\.speaker), [.other, .other])
        XCTAssertEqual(result.map(\.text), ["Merci !", "À 18:30 ?"])
        XCTAssertNil(ContextExchange(trimmed).editing(5, text: "Intrus"))
    }

    func testNoInferredRolesOrPartialImports() throws {
        for input in ["🎤 Salut", "Autre : Salut\nNon attribué", "Moi : ", "Marie : Salut", "12:30"] {
            XCTAssertTrue(ContextExchange.confirmedTurns(in: input).isEmpty)
        }
        let assigned = try XCTUnwrap(ContextExchange("Encore ?").changingSpeaker(at: 0))
        XCTAssertEqual(ContextExchange.confirmedTurns(in: assigned), [Turn(speaker: .me, text: "Encore ?")])
        let repeated = Array(repeating: "Moi : A", count: 4).joined(separator: "\n")
        XCTAssertEqual(ContextExchange.confirmedTurns(in: repeated), Array(repeating: Turn(speaker: .me, text: "A"), count: 4))
        let block = Array(repeating: "Moi : B", count: 7).joined(separator: "\n")
        XCTAssertTrue(ContextExchange(block).isBlock)
        XCTAssertTrue(ContextExchange.confirmedTurns(in: block).isEmpty)
        XCTAssertTrue(ContextExchange.confirmedTurns(in: "Moi : " + String(repeating: "a", count: 1001)).isEmpty)
        let full = ContextExchange(String(repeating: "a", count: ReviewContext.limit))
        XCTAssertNil(full.changingSpeaker(at: 0))
        XCTAssertNil(full.editing(nil, text: "Encore"))
    }

    func testCorrectionsAreExplicitAndDoNotJoinAuthorsOrQuotes() throws {
        let text = "Moi : À 18 h\nvendredi.\nMessage reçu : « D’accord »"
        let preview = ContextExchange(text)
        XCTAssertNotNil(preview.issue)
        let edited = try XCTUnwrap(preview.settingSpeaker(.me, at: 1))
        let assigned = ContextExchange(edited)
        XCTAssertNil(assigned.issue)
        XCTAssertNil(assigned.mergingWithPrevious(2))
        XCTAssertNil(ContextExchange("Moi : « Oui »\nMoi : Non.").mergingWithPrevious(1))
        XCTAssertNil(ContextExchange("Moi : Oui\nMessage reçu : Non").mergingWithPrevious(1))
        let corrected = try XCTUnwrap(assigned.mergingWithPrevious(1))
        let moved = try XCTUnwrap(ContextExchange(corrected).moving(1, by: -1))
        XCTAssertEqual(ContextExchange.confirmedTurns(in: moved),
                       [Turn(speaker: .other, text: "« D’accord »"), Turn(speaker: .me, text: "À 18 h vendredi.")])
        XCTAssertNil(assigned.moving(0, by: -1))
        XCTAssertNil(assigned.moving(0, by: Int.max))
        for invalid in ["Moi : ", "\n", "Moi : Oui\nNon attribué", String(repeating: "a", count: 2001)] {
            XCTAssertNotNil(ContextExchange(invalid).issue)
            XCTAssertTrue(ContextExchange.reviewInput(.init(situation: invalid)).options.situation.isEmpty)
        }
    }

    func testRedactionBreaksAdjacencyIncludingOnCopyAndReimport() throws {
        let text = "Moi · Tu peux venir ?\nMoi · Tu me confirmes ?\nMessage reçu · Tu peux reformuler ?"
        let value = try XCTUnwrap(ContextExchange(text).masking(1))
        let preview = ContextExchange(value)
        XCTAssertFalse(value.contains("confirmes"))
        XCTAssertNotNil(preview.gapNotice)
        XCTAssertNil(preview.issue)
        XCTAssertNil(preview.mergingWithPrevious(2))
        XCTAssertNil(preview.changingSpeaker(at: 1))
        let input = ContextExchange.reviewInput(.init(situation: value))
        XCTAssertTrue(input.options.situation.isEmpty)
        XCTAssertEqual(input.turns, [Turn(speaker: .other, text: "Tu peux reformuler ?")])
        XCTAssertEqual(input.turns, ContextExchange.confirmedTurns(in: preview.visibleText))
        XCTAssertNotNil(ContextExchange(try XCTUnwrap(preview.masking(2))).issue)
        let note = try XCTUnwrap(ContextExchange("Bonjour\nFictif\nNote 👋").masking(1))
        XCTAssertEqual(ContextExchange.reviewInput(.init(situation: note)).options.situation, "Note 👋")
    }

    func testPreviewCorrectionsInvalidateCapturesAndBlockPartialImports() {
        var session = TrialContextSession()
        let now = ContinuousClock.now
        session.open(at: now)
        let initial = session.revision
        session.edit(.init(situation: "Moi : Oui\nSans auteur"), at: now)
        XCTAssertFalse(session.appendCapture("Ancienne capture", revision: initial, at: now))
        session.close(apply: true, at: now)
        XCTAssertNil(session.takeReview(at: now))
        XCTAssertTrue(session.active.isEmpty)
        session.edit(.init(situation: "Moi : Oui\nAutre : Demain ?"), at: now)
        session.close(apply: true, at: now)
        XCTAssertEqual(session.takeReview(at: now)?.turns.count, 2)
        XCTAssertEqual(session.takeReview(at: now)?.turns.count, 0)
    }

    func testActionPriorityAndContextSource() async {
        var details = ReviewContext(relationship: .friend, intention: .reserve)
        let neutral = await NuanceEngine.initialReview("Salut !", details: details)
        XCTAssertTrue(neutral.counsel.hasPrefix("Conserver · "))
        details.situation = "Moi · Salut !"
        let input = ContextExchange.reviewInput(details)
        XCTAssertEqual(input.options.situation, "")
        XCTAssertEqual(input.options.intention, .reserve)
        let duplicate = await NuanceEngine.initialReview("Salut !", details: input.options, context: input.turns)
        XCTAssertTrue(duplicate.counsel.hasPrefix("Attendre · "))
        XCTAssertTrue(duplicate.rewrite.isEmpty)
        details.situation = "Message sans attribution"
        let note = ContextExchange.reviewInput(details)
        XCTAssertEqual(note.options, details)
        XCTAssertTrue(note.turns.isEmpty)
    }

    #if canImport(UIKit)
        @MainActor
        func testContextVerificationIsBoundToThePreview() throws {
            let parent = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 150))
            let panel = ContextPanel(in: parent)
            func button(_ id: String, _ view: UIView) -> UIButton? {
                if view.accessibilityIdentifier == id { return view as? UIButton }
                for child in view.subviews {
                    if let match = button(id, child) { return match }
                }
                return nil
            }
            func render(_ text: String) {
                panel.render(ReviewContext(relationship: .friend, situation: text),
                             saved: false, textPaste: UIView(), imagePaste: UIView())
                parent.layoutIfNeeded()
            }
            render("Moi : Jeudi ?")
            let apply = try XCTUnwrap(button("NuanceApplyContext", panel))
            let consent = try XCTUnwrap(button("NuanceVerifyContext", panel))
            XCTAssertFalse(apply.isEnabled)
            XCTAssertTrue(parent.bounds.contains(apply.convert(apply.bounds, to: parent)))
            consent.sendActions(for: .touchUpInside)
            XCTAssertTrue(apply.isEnabled)
            XCTAssertTrue(panel.verified)
            XCTAssertTrue(panel.isVerified(for: "Moi : Jeudi ?"))
            XCTAssertFalse(panel.isVerified(for: "Moi : Jeudi !"))
            panel.resetConfirmation()
            render("Message reçu : Vendredi ?")
            consent.sendActions(for: .touchUpInside)
            XCTAssertFalse(panel.verified)
            let revised = try XCTUnwrap(button("NuanceApplyContext", panel))
            XCTAssertFalse(revised.isEnabled)
            render("")
            XCTAssertNil(button("NuanceVerifyContext", panel))
            let preferencesOnly = try XCTUnwrap(button("NuanceApplyContext", panel))
            XCTAssertTrue(preferencesOnly.isEnabled)
        }
    #endif
}
