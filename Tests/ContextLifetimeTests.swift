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

    func testPrivateTrialRequiresConfirmationAndConsumesOnlyOnce() throws {
        let start = ContinuousClock.now
        var session = TrialContextSession()
        session.open(at: start)
        let preview = ReviewContext(relationship: .friend, intention: .reserve,
                                    situation: "Moi · Jeudi ?\nMessage reçu · Oui")
        session.edit(preview, at: start)
        XCTAssertNil(session.takeReview(at: start))
        XCTAssertTrue(session.active.isEmpty)
        session.close(apply: true, at: start)
        XCTAssertEqual(session.active, preview)
        session.open(at: start)
        session.edit(ReviewContext(situation: "Marqueur fictif"), at: start)
        session.close(apply: false, at: start)
        let first = try XCTUnwrap(session.takeReview(at: start))
        XCTAssertEqual(first.options, ReviewContext(relationship: .friend, intention: .reserve))
        XCTAssertEqual(first.turns, ContextExchange.confirmedTurns(in: preview.situation))
        let next = try XCTUnwrap(session.takeReview(at: start))
        XCTAssertTrue(next.turns.isEmpty)
        XCTAssertEqual(next.options, first.options)
    }

    func testCaptureCannotRestoreAnOldPreviewOrExtendLifetime() throws {
        let start = ContinuousClock.now
        var session = TrialContextSession()
        session.open(at: start)
        let first = session.revision
        session.edit(ReviewContext(situation: "Édition"), at: start)
        session.edit(ReviewContext(), at: start)
        XCTAssertFalse(session.appendCapture("A", revision: first, at: start))
        let beforeDraftEdit = session.revision
        session.invalidateCapture()
        XCTAssertFalse(session.appendCapture("A", revision: beforeDraftEdit, at: start))
        let second = session.revision
        XCTAssertTrue(session.appendCapture("B", revision: second, at: start.advanced(by: .seconds(119))))
        XCTAssertFalse(session.appendCapture("A", revision: second, at: start.advanced(by: .seconds(119))))
        XCTAssertEqual(session.preview?.situation, "B")
        let pending = session.revision
        session.close(apply: true, at: start.advanced(by: .seconds(120)))
        XCTAssertNil(session.preview)
        XCTAssertTrue(session.active.isEmpty)
        session.open(at: start.advanced(by: .seconds(121)))
        XCTAssertFalse(session.appendCapture("A", revision: pending, at: start.advanced(by: .seconds(122))))
        XCTAssertTrue(try XCTUnwrap(session.preview).isEmpty)
    }

    func testPrivateTrialPreservesFreeTextAndRejectsExpiredReview() throws {
        let start = ContinuousClock.now
        var session = TrialContextSession()
        session.open(at: start)
        session.edit(ReviewContext(situation: "Situation fictive"), at: start)
        session.close(apply: true, at: start)
        let input = try XCTUnwrap(session.takeReview(at: start))
        XCTAssertTrue(input.turns.isEmpty)
        XCTAssertEqual(input.options.situation, "Situation fictive")
        XCTAssertTrue(session.active.isEmpty)
        for seconds in [110, 220, 330, 440, 550, 599] {
            let time = start.advanced(by: .seconds(seconds))
            session.open(at: time)
            session.edit(ReviewContext(intention: .reserve, situation: "Note fictive"), at: time)
            session.close(apply: true, at: time)
        }
        XCTAssertNil(session.takeReview(at: start.advanced(by: .seconds(600))))
        XCTAssertNil(session.deadline)
        XCTAssertTrue(session.active.isEmpty)
        XCTAssertNil(session.preview)
    }

    func testPrivateTrialRejectsOversizedNoteAndLateCaptureAfterReset() {
        let start = ContinuousClock.now
        var session = TrialContextSession()
        session.open(at: start)
        session.edit(ReviewContext(situation: String(repeating: "é", count: ReviewContext.limit + 1)), at: start)
        session.close(apply: true, at: start)
        XCTAssertNil(session.takeReview(at: start))
        let previous = session.revision
        session = TrialContextSession()
        session.open(at: start)
        XCTAssertFalse(session.appendCapture("Ancienne note", revision: previous, at: start))
        XCTAssertEqual(session.preview?.situation, "")
    }

    func testClearingTheDraftAlsoClearsTheActiveAndPendingExcerpt() throws {
        let now = ContinuousClock.now
        for next in ["", "  ", "Un autre sujet", "Demain ?", "Voici A", "Demain A", "D"] {
            var session = TrialContextSession()
            session.open(at: now)
            session.edit(ReviewContext(situation: "A"), at: now)
            session.close(apply: true, at: now)
            session.draftEdited(from: "", to: "Dossier")
            session.draftEdited(from: "Dossier", to: "Dossie")
            session.draftEdited(from: "Dossie", to: "Dossier A")
            XCTAssertEqual(session.active.situation, "A")
            session.open(at: now)
            session.edit(ReviewContext(situation: "B"), at: now)
            let old = session.revision
            session.draftEdited(from: "Dossier A", to: next)
            session.draftEdited(from: next, to: "Dossier A")
            XCTAssertNil(session.preview)
            XCTAssertNil(session.deadline)
            XCTAssertFalse(session.appendCapture("A", revision: old, at: now))
            let input = try XCTUnwrap(session.takeReview(at: now))
            XCTAssertTrue(input.options.isEmpty && input.turns.isEmpty)
        }
    }
}
