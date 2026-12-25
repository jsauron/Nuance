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
        XCTAssertTrue(ContextExchange.confirmedTurns(in: repeated).isEmpty)
        let block = Array(repeating: "Moi : B", count: 7).joined(separator: "\n")
        XCTAssertTrue(ContextExchange(block).isBlock)
        XCTAssertTrue(ContextExchange.confirmedTurns(in: block).isEmpty)
        XCTAssertTrue(ContextExchange.confirmedTurns(in: "Moi : " + String(repeating: "a", count: 1001)).isEmpty)
        let full = ContextExchange(String(repeating: "a", count: ReviewContext.limit))
        XCTAssertNil(full.changingSpeaker(at: 0))
        XCTAssertNil(full.editing(nil, text: "Encore"))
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
