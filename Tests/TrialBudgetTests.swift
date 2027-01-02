import XCTest
import os

final class TrialBudgetTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1704067200)

    func testMonthlyAttemptLimitIndependentOfPrice() throws {
        var ledger = TrialBudget()
        for i in 0 ..< 10_000 {
            let ticket = try XCTUnwrap(ledger.reserve(at: start.addingTimeInterval(Double(i * 5))))
            XCTAssertTrue(ledger.settle(ticket, cost: 800_000))
        }
        let later = start.addingTimeInterval(50_100)
        let usage = try XCTUnwrap(ledger.usage(at: later))
        XCTAssertEqual(usage.calls, 10_000)
        XCTAssertEqual(usage.estimatedUSD, 8)
        XCTAssertEqual(usage.reservedUSD, 0)
        XCTAssertTrue(usage.blocked)
        XCTAssertNil(ledger.reserve(at: later))
    }

    func testUnknownUsageBlocksBeforeTenDollarsAndResetsNextMonth() throws {
        var ledger = TrialBudget()
        for i in 0 ..< 1165 {
            XCTAssertNotNil(ledger.reserve(at: start.addingTimeInterval(Double(i * 60))))
        }
        let later = start.addingTimeInterval(70_000)
        ledger = try JSONDecoder().decode(TrialBudget.self, from: JSONEncoder().encode(ledger))
        let snapshot = try XCTUnwrap(ledger.usage(at: later))
        XCTAssertTrue(snapshot.blocked)
        XCTAssertEqual(snapshot.reservedUSD, 9.9957, accuracy: 0.000001)
        XCTAssertNil(ledger.reserve(at: later))
        let next = start.addingTimeInterval(31 * 86400)
        XCTAssertEqual(ledger.usage(at: next), BudgetUsage(calls: 0, estimatedUSD: 0, reservedUSD: 0, blocked: false))
        XCTAssertNotNil(ledger.reserve(at: next))
    }

    func testOutOfOrderAndDuplicateSettlementsAndInvalidPrices() throws {
        var ledger = TrialBudget()
        let a = try XCTUnwrap(ledger.reserve(at: start))
        let b = try XCTUnwrap(ledger.reserve(at: start))
        XCTAssertFalse(ledger.settle(a, cost: Int.max))
        XCTAssertFalse(ledger.settle(a, cost: -1))
        XCTAssertTrue(ledger.settle(b, cost: 700_000))
        XCTAssertFalse(ledger.settle(b, cost: 0))
        XCTAssertEqual(ledger.usage(at: start)?.reservedUSD, 0.00858)
        XCTAssertTrue(ledger.settle(a, cost: 800_000))
        XCTAssertEqual(ledger.usage(at: start)?.estimatedUSD, 0.0015)
        XCTAssertEqual(ledger.usage(at: start)?.reservedUSD, 0)
    }

    func testRollingMinuteCrossesMonthWithoutOldRefund() throws {
        var ledger = TrialBudget()
        let before = start.addingTimeInterval(-10)
        let old = try XCTUnwrap(ledger.reserve(at: before))
        for _ in 1 ..< 15 { XCTAssertNotNil(ledger.reserve(at: before)) }
        XCTAssertFalse(old.current(at: start))
        XCTAssertNil(ledger.reserve(at: start))
        XCTAssertEqual(ledger.usage(at: start)?.calls, 0)
        let after = start.addingTimeInterval(50)
        let current = try XCTUnwrap(ledger.reserve(at: after))
        XCTAssertFalse(ledger.settle(old, cost: 1))
        XCTAssertEqual(ledger.usage(at: after)?.reservedUSD, 0.00858)
        XCTAssertTrue(ledger.settle(current, cost: 1))
    }

    func testLegacyBudgetPreservesAttemptsAndCannotBeOverwrittenByOldBuild() throws {
        struct Legacy: Codable {
            let month: Int
            let count: Int
            let slots: [Date]
        }
        let legacy = Legacy(month: 2024 * 12 + 1, count: 100, slots: [start.addingTimeInterval(30)])
        let encoded = try JSONEncoder().encode(legacy)
        var upgraded = try JSONDecoder().decode(TrialBudget.self, from: encoded)
        XCTAssertEqual(upgraded.usage(at: start)?.calls, 100)
        XCTAssertEqual(upgraded.usage(at: start)?.reservedUSD, 0.858)
        for _ in 0 ..< 14 { XCTAssertNotNil(upgraded.reserve(at: start)) }
        XCTAssertNil(upgraded.reserve(at: start))
        let newFormat = try JSONEncoder().encode(upgraded)
        XCTAssertThrowsError(try JSONDecoder().decode(Legacy.self, from: newFormat))
        let invalid = Data(#"{"month":24289,"count":-1,"slots":[]}"#.utf8)
        XCTAssertThrowsError(try JSONDecoder().decode(TrialBudget.self, from: invalid))
    }

    func testNoCreditOnFailedReadOrConflictingReservation() throws {
        let failedRead = BudgetStore(read: { throw OpenAIError.unavailable }, write: { _, _, _ in true })
        XCTAssertNil(failedRead.usage())
        XCTAssertThrowsError(try failedRead.reserve())
        let lostRace = BudgetStore(read: { nil }, write: { _, _, _ in false })
        XCTAssertEqual(lostRace.usage()?.calls, 0)
        XCTAssertThrowsError(try lostRace.reserve())
        let invalid = BudgetStore(read: { .init(bytes: Data(), revision: UUID()) }, write: { _, _, _ in true })
        XCTAssertNil(invalid.usage())
        XCTAssertThrowsError(try invalid.reserve())
    }

    func testConflictingSettlementReadsNewReservationAndNeverRefundsTwice() throws {
        var ledger = TrialBudget()
        let ticket = try XCTUnwrap(ledger.reserve(at: start))
        let initial = BudgetStore.State(bytes: try JSONEncoder().encode(ledger), revision: UUID())
        XCTAssertNotNil(ledger.reserve(at: start))
        let concurrent = BudgetStore.State(bytes: try JSONEncoder().encode(ledger), revision: UUID())
        let item = OSAllocatedUnfairLock(initialState: initial)
        let store = BudgetStore(read: { item.withLock { $0 } }, write: { bytes, revision, previous in
            item.withLock { saved in
                if saved.revision == initial.revision { saved = concurrent }
                guard previous == saved.revision else { return false }
                saved = .init(bytes: bytes, revision: revision)
                return true
            }
        })
        store.settle(ticket, cost: 975_000)
        store.settle(ticket, cost: 0)
        let snapshot = try XCTUnwrap(store.usage(at: start))
        XCTAssertEqual(snapshot.calls, 2)
        XCTAssertEqual(snapshot.estimatedUSD, 0.000975)
        XCTAssertEqual(snapshot.reservedUSD, 0.00858)
    }

    func testConservativePricingVerifiesProviderReceipt() {
        func amount(_ fields: String, tier: String = "default") -> Int? {
            let json = """
            {"model":"\(OpenAIContract.model)","status":"completed","service_tier":"\(tier)","usage":{\(fields)}}
            """
            return ResponseCost.amount(for: Data(json.utf8))
        }
        let usage = #""input_tokens":1000,"output_tokens":50,"total_tokens":1050"#
        XCTAssertEqual(amount(usage), 975_000)
        XCTAssertEqual(amount(usage + #","input_tokens_details":{"cached_tokens":100}"#), 907_500)
        XCTAssertEqual(amount(#""input_tokens":10000,"output_tokens":240,"total_tokens":10240"#), 8_580_000)
        XCTAssertNil(amount(usage, tier: "priority"))
        XCTAssertNil(amount(usage + #","input_tokens_details":{"cached_tokens":1001}"#))
        XCTAssertNil(amount(#""input_tokens":1,"output_tokens":241,"total_tokens":242"#))
        XCTAssertNil(amount(#""input_tokens":1,"output_tokens":1,"total_tokens":3"#))
        XCTAssertNil(amount(#""input_tokens":true,"output_tokens":1,"total_tokens":2"#))
        XCTAssertNil(amount(#""input_tokens":9223372036854775807,"output_tokens":1,"total_tokens":2"#))
        XCTAssertNil(amount(""))
    }
}
