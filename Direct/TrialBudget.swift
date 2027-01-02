import Foundation

struct BudgetUsage: Equatable, Sendable {
    let calls: Int
    let estimatedUSD: Double
    let reservedUSD: Double
    let blocked: Bool
}

/// Local spending authorization. Monetary arithmetic is in integer billionths
/// of a US dollar. Only presentation converts to floating point.
struct TrialBudget: Codable {
    static let monthlyCalls = 10_000
    static let minuteCalls = 15
    static let monthlyUSD = 10
    private static let ceiling = monthlyUSD * 1_000_000_000

    struct Ticket: Equatable, Sendable {
        let month: Int
        let number: Int
        let expires: Date

        func current(at date: Date) -> Bool {
            TrialBudget.period(date) == month && date < expires && date >= expires.addingTimeInterval(-60)
        }
    }

    private struct Slot: Codable {
        let expires: Date
        var pending: Int?
    }

    // Distinct field names make older binaries fail closed on the new format.
    private var periodUTC = 0
    private var attempts = 0
    private var window: [Slot] = []
    private var unknown = 0
    private var estimated = 0

    init() {}

    private enum CodingKeys: String, CodingKey {
        case periodUTC, attempts, window, unknown, estimated
    }

    private enum Legacy: String, CodingKey { case month, count, slots }

    init(from decoder: Decoder) throws {
        let data = try decoder.container(keyedBy: CodingKeys.self)
        if data.allKeys.isEmpty {
            let old = try decoder.container(keyedBy: Legacy.self)
            periodUTC = try old.decode(Int.self, forKey: .month)
            attempts = try old.decode(Int.self, forKey: .count)
            let slots = try old.decode([Date].self, forKey: .slots)
            guard (0 ... 100).contains(attempts), slots.count <= 5 else { throw OpenAIError.localLimit }
            window = slots.map { Slot(expires: $0, pending: nil) }
            unknown = attempts
        } else {
            periodUTC = try data.decode(Int.self, forKey: .periodUTC)
            attempts = try data.decode(Int.self, forKey: .attempts)
            window = try data.decode([Slot].self, forKey: .window)
            unknown = try data.decode(Int.self, forKey: .unknown)
            estimated = try data.decode(Int.self, forKey: .estimated)
        }
        guard valid else { throw OpenAIError.localLimit }
    }

    private var valid: Bool {
        guard periodUTC >= 0, periodUTC > 0 || attempts == 0,
              (0 ... Self.monthlyCalls).contains(attempts), (0 ... attempts).contains(unknown),
              (0 ... Self.ceiling).contains(estimated), window.count <= Self.minuteCalls else { return false }
        let pending = window.compactMap(\.pending)
        return pending.count <= unknown && Set(pending).count == pending.count &&
            pending.allSatisfy { $0 > 0 && $0 <= attempts } && estimated + reserved <= Self.ceiling
    }

    private var reserved: Int { unknown * ResponseCost.maximum }
    private var blocked: Bool {
        attempts >= Self.monthlyCalls || estimated + reserved + ResponseCost.maximum > Self.ceiling
    }

    private static func period(_ date: Date) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return 12 * calendar.component(.year, from: date) + calendar.component(.month, from: date)
    }

    private mutating func advance(to now: Date) -> Bool {
        let month = Self.period(now)
        guard month >= periodUTC, !window.contains(where: { $0.expires > now.addingTimeInterval(60) }) else {
            return false
        }
        window.removeAll { $0.expires <= now }
        if month > periodUTC {
            periodUTC = month
            attempts = 0
            unknown = 0
            estimated = 0
            // Keep the rolling minute limit even across midnight on the first.
            window = window.map { Slot(expires: $0.expires, pending: nil) }
        }
        return true
    }

    func usage(at date: Date) -> BudgetUsage? {
        var snapshot = self
        guard snapshot.advance(to: date) else { return nil }
        return BudgetUsage(calls: snapshot.attempts, estimatedUSD: Double(snapshot.estimated) / 1e9,
                           reservedUSD: Double(snapshot.reserved) / 1e9, blocked: snapshot.blocked)
    }

    mutating func reserve(at now: Date) -> Ticket? {
        guard advance(to: now), !blocked, window.count < Self.minuteCalls else { return nil }
        attempts += 1
        unknown += 1
        let expires = now.addingTimeInterval(60)
        window.append(Slot(expires: expires, pending: attempts))
        return Ticket(month: periodUTC, number: attempts, expires: expires)
    }

    // Unknown costs stay charged at the full allowance. No message, credential,
    // response identifier or per-request history is needed after the rolling minute.
    mutating func settle(_ ticket: Ticket, cost: Int) -> Bool {
        guard (0 ... ResponseCost.maximum).contains(cost), periodUTC == ticket.month, unknown > 0,
              let index = window.firstIndex(where: { $0.pending == ticket.number && $0.expires == ticket.expires }) else {
            return false
        }
        window[index].pending = nil
        unknown -= 1
        estimated += cost
        return true
    }
}
