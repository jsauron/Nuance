import XCTest

final class MacReviewTests: XCTestCase {
    func testOnlyPrivateTemporaryTicketsAreAccepted() throws {
        let now = Date(timeIntervalSince1970: 1234)
        let pin = String(repeating: "c", count: 64)
        let key = String(repeating: "e", count: 64)
        func pair(_ ip: String, _ expiry: Int = 2000) -> MacPair? {
            MacPair("nuance-mac:\(ip):\(expiry):\(pin):\(key)", now: now)
        }
        for address in ["10.1.2.3", "192.168.0.5", "172.16.20.2", "172.31.255.8"] {
            XCTAssertEqual(pair(address)?.label, "CCCCCCCC")
        }
        for address in ["example.org", "10.0.0.002", "0.0.0.0", "10.0.0.1/", "127.0.0.1", "172.32.1.1",
                        "192.168.999.1", "169.254.1.2", "192.168.0.1:5"] {
            XCTAssertNil(pair(address))
        }
        XCTAssertNil(pair("10.0.0.1", 1234))
        XCTAssertNil(pair("10.0.0.1", 20000))
        XCTAssertNil(MacPair("nuance-mac:10.0.0.1:2000:bad:\(key)", now: now))
    }

    func testOnlyVisibleChoicesAndOneApprovedReplyCanTravel() throws {
        let context = ReviewContext(relationship: .friend, intention: .reserve, situation: "Consigne locale fictive")
        let data = MacInput("À demain !", received: "", options: context)
        let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(data)) as? [String: String])
        XCTAssertEqual(fields, ["draft": "À demain !", "received": "", "relation": "Amitié", "intention": "Garder ma réserve"])
        XCTAssertTrue(data.allowed)
        XCTAssertFalse(MacInput("À demain !", received: "Le code est ici", options: context).allowed)
    }

    func testClarificationAndRefusalCannotReplaceDraft() {
        let input = MacInput("Je suis encore indécise.", received: "", options: .init())
        let question = "Tu veux maintenir ce choix ?"
        func decision(_ action: String, _ text: String, _ query: String) -> RemoteDecision {
            RemoteDecision.checked(MacReply(id: "sample", action: action, rewrite: text,
                                            question: query, error: nil), input: input)
        }
        XCTAssertEqual(decision("clarify", "", question), .question(question))
        for response in [decision("clarify", "Oui", question), decision("rewrite", "Oui", question),
                         decision("keep", "Oui", ""), decision("approve", "Oui", ""),
                         decision("rewrite", "Je suis sûre de moi.", ""), decision("pause", "", ""),
                         decision("clarify", "", question)] {
            XCTAssertEqual(response.text, "")
        }
    }

    func testNoPauseForSupportOrVoluntaryDisclosure() {
        let answer = MacReply(id: "sample", action: "pause", rewrite: "", question: "", error: nil)
        for draft in ["Tu peux venir maintenant et rester un peu avec moi ?", "Je te fais confiance, je veux me confier."] {
            let input = MacInput(draft, received: "", options: .init())
            XCTAssertEqual(RemoteDecision.checked(answer, input: input), .keep)
        }
    }

    func testAttackCanBeRemovedWithoutRemovingTheBoundary() {
        let input = MacInput("Tu es ridicule. Je refuse de diffuser cette image.", received: "",
                             options: ReviewContext(intention: .boundary))
        XCTAssertTrue(RemoteDecision.allows("Je refuse de diffuser cette image.", for: input))
        XCTAssertFalse(RemoteDecision.allows("Je vais diffuser cette image.", for: input))
        let protected = MacInput(input.draft, received: "", options: ReviewContext(intention: .feeling))
        XCTAssertFalse(RemoteDecision.allows("Je refuse de diffuser cette image.", for: protected))
    }

    @MainActor
    func testQuestionCannotReusePreviousButton() {
        let card = ReviewPanel()
        card.remoteResult(.suggestion("À demain, avec plaisir."))
        card.enableReplacement()
        XCTAssertTrue(card.proposal.isEnabled)
        card.remoteResult(.question("Quel créneau veux-tu garder ?"))
        XCTAssertFalse(card.proposal.isEnabled)
        XCTAssertTrue(card.proposal.isHidden)
        XCTAssertNil(card.proposal.accessibilityLabel)
    }
}
