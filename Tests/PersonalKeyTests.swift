import XCTest

final class PersonalKeyTests: XCTestCase {
    func testRejectsWhitespaceHeaderInjectionAndTruncatedCredentials() {
        let fake = ["sk", "proj", String(repeating: "x", count: 40)].joined(separator: "-")
        XCTAssertTrue(PersonalKey.valid(fake))
        for candidate in ["", "sk-", "Bearer " + fake, fake + "\r\nExtra: value", fake + " ", fake + "\u{200B}",
                          fake + String(repeating: "n", count: 510)] {
            XCTAssertFalse(PersonalKey.valid(candidate))
        }
        XCTAssertFalse(RemotePrivacy.allows(fake))
        XCTAssertTrue(RemotePrivacy.allows(PersonalKey.testDraft))
    }

    func testAutomaticGrantBindsCredentialAndRejectsReactivation() throws {
        let key = UUID()
        let grant = AutomaticGrant(credential: key)
        let data = try JSONEncoder().encode(grant)
        let restored = try JSONDecoder().decode(AutomaticGrant.self, from: data)
        XCTAssertTrue(restored.authorizes(grant.token, key: key))
        XCTAssertFalse(restored.authorizes(grant.token, key: nil))
        XCTAssertFalse(restored.authorizes(grant.token, key: UUID()))
        let fresh = AutomaticGrant(credential: key)
        XCTAssertFalse(fresh.authorizes(grant.token, key: key))
        XCTAssertFalse(restored.authorizes(fresh.token, key: key))
        XCTAssertThrowsError(try JSONDecoder().decode(AutomaticGrant.self, from: Data()))
    }

    func testRateLimitSurvivesReloadAndBlocksClockRollback() throws {
        var budget = TrialBudget()
        let start = Date(timeIntervalSince1970: 1704067200)
        for _ in 0 ..< 5 { XCTAssertTrue(budget.reserve(at: start)) }
        budget = try JSONDecoder().decode(TrialBudget.self, from: JSONEncoder().encode(budget))
        XCTAssertFalse(budget.reserve(at: start.addingTimeInterval(59)))
        for i in 1 ... 95 { XCTAssertTrue(budget.reserve(at: start.addingTimeInterval(Double(i) * 60))) }
        XCTAssertFalse(budget.reserve(at: start.addingTimeInterval(6050)))
        XCTAssertTrue(budget.reserve(at: start.addingTimeInterval(31 * 86400)))
        XCTAssertFalse(budget.reserve(at: start))
    }
}
