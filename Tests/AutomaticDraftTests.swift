import Foundation
import XCTest

final class AutomaticDraftTests: XCTestCase {
    private let document = UUID()
    private let consent = UUID()
    private let message = "Tu es ridicule. Je refuse de diffuser cette image."
    private let proposal = "Je refuse de diffuser cette image."

    private func field(_ value: String, selected: Bool = false) -> DraftSnapshot {
        DraftSnapshot(document: document, selected: selected ? value : nil,
                      before: selected ? "" : value, after: "")
    }

    func testAutomaticScopeAndFullSelection() throws {
        let context = ReviewContext(relationship: .friend, intention: .boundary, situation: "Note fictive")
        let draft = try XCTUnwrap(AutomaticDraft(field(message), options: context, grant: consent))
        XCTAssertEqual(AutomaticAnalysis.delay, 500)
        XCTAssertEqual(draft.input.received, "")
        XCTAssertEqual(draft.input.relation, Relationship.friend.rawValue)
        XCTAssertEqual(draft.input.intention, Intention.boundary.rawValue)
        XCTAssertFalse(String(decoding: try JSONEncoder().encode(draft.input), as: UTF8.self).contains(context.situation))
        XCTAssertNil(AutomaticDraft(field(message), options: context, grant: nil))
        XCTAssertNil(AutomaticDraft(field(message, selected: true), options: context, grant: consent))
        XCTAssertNil(AutomaticDraft(.init(document: document, selected: nil, before: nil, after: ""), options: context, grant: consent))
        XCTAssertNil(AutomaticDraft(.init(document: document, selected: nil, before: message, after: "suite"), options: context, grant: consent))
        let selection = field(message, selected: true)
        XCTAssertTrue(draft.canApply(proposal, to: selection, authorization: consent))
        XCTAssertFalse(draft.canApply(proposal, to: selection, authorization: UUID()))
        XCTAssertFalse(draft.canApply(proposal, to: selection, authorization: nil))
        XCTAssertFalse(draft.canApply(proposal, to: field(message), authorization: consent))
        XCTAssertFalse(draft.canApply(proposal, to: field(message + " ", selected: true), authorization: consent))
        XCTAssertFalse(draft.canApply(proposal, to: .init(document: UUID(), selected: message, before: "", after: ""), authorization: consent))
        XCTAssertFalse(draft.canApply(proposal, to: .init(document: document, selected: message, before: "", after: nil), authorization: consent))
        XCTAssertFalse(draft.canApply("Je vais diffuser cette image.", to: selection, authorization: consent))
    }

    @MainActor
    func testBlockedStaleAndRepeatedRequests() async throws {
        var calls = 0
        let analysis = AutomaticAnalysis { [consent, proposal] input, grant, valid in
            XCTAssertTrue(valid())
            XCTAssertEqual(grant, consent)
            XCTAssertTrue(input.received.isEmpty)
            calls += 1
            return MacReply(id: "fixture", action: "rewrite", rewrite: proposal, question: "", error: nil)
        }
        let draft = try XCTUnwrap(AutomaticDraft(field(message), options: .init(), grant: consent))
        let secret = try XCTUnwrap(AutomaticDraft(field("Mon mot de passe est ici"), options: .init(), grant: consent))
        _ = try await analysis.review(secret) { true }
        _ = try await analysis.review(draft) { false }
        XCTAssertEqual(calls, 0)
        let first = try await analysis.review(draft) { true }
        XCTAssertEqual(first, .suggestion(proposal))
        analysis.reset()
        _ = try await analysis.review(draft) { true }
        XCTAssertEqual(calls, 1)
        analysis.reset(session: true)
        _ = try await analysis.review(draft) { true }
        XCTAssertEqual(calls, 2)
    }

    @MainActor
    func testOldResponseCannotEraseOrReplaceNewDraft() async throws {
        let first = try XCTUnwrap(AutomaticDraft(field(message), options: .init(), grant: consent))
        let next = try XCTUnwrap(AutomaticDraft(field(message), options: .init(intention: .boundary), grant: consent))
        var continuation: CheckedContinuation<MacReply, Never>?
        var requestCount = 0
        let analysis = AutomaticAnalysis { _, _, _ in
            requestCount += 1
            if requestCount == 1 {
                return await withCheckedContinuation { continuation = $0 }
            }
            return MacReply(id: "second", action: "keep", rewrite: "", question: "", error: nil)
        }
        let old = Task { try await analysis.review(first) { true } }
        for _ in 0 ..< 100 where continuation == nil { await Task.yield() }
        let paused = try XCTUnwrap(continuation)
        analysis.reset()
        let latest = try await analysis.review(next) { true }
        paused.resume(returning: .init(id: "first", action: "pause", rewrite: "", question: "", error: nil))
        do {
            _ = try await old.value
            XCTFail("La première réponse ne doit pas être présentée")
        } catch is CancellationError {}
        XCTAssertEqual(latest, .keep)
        XCTAssertEqual(analysis.active, next)
        XCTAssertEqual(analysis.result, .keep)
    }
}
