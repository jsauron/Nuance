import XCTest

final class ContextLifetimeTests: XCTestCase {
    func testLateEventsAndRepeatedActivation() {
        let start = ContinuousClock.now
        var idle = ContextLifetime(at: start)
        XCTAssertTrue(idle.allows(start.advanced(by: .seconds(119))))
        XCTAssertFalse(idle.allows(start.advanced(by: .seconds(120)), interaction: true))
        var active = ContextLifetime(at: start)
        for time in [110, 220, 330, 440, 550, 599] {
            XCTAssertTrue(active.allows(start.advanced(by: .seconds(time)), interaction: true))
        }
        XCTAssertEqual(active.deadline, start.advanced(by: .seconds(600)))
        XCTAssertFalse(active.allows(start.advanced(by: .seconds(600)), interaction: true))
        XCTAssertFalse(active.allows(start.advanced(by: .seconds(610))))
    }

    func testPrivateTextRequiresVisibleContinuity() {
        let id = UUID()
        let before = DraftSnapshot(document: id, selected: nil, before: "Merci", after: "")
        let selected = DraftSnapshot(document: id, selected: "Merci", before: "", after: "")
        let missing = DraftSnapshot(document: id, selected: "Merci", before: nil, after: nil)
        XCTAssertTrue(ContextLifetime.canCarryPrivateText(from: before, to: selected))
        XCTAssertFalse(ContextLifetime.canCarryPrivateText(from: missing, to: missing))
        XCTAssertFalse(ContextLifetime.canCarryPrivateText(from: selected, to: missing))
    }
}
