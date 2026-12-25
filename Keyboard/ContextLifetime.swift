import Foundation

// Sleeping or reapplying choices cannot extend a session past its absolute limit.
struct ContextLifetime {
    typealias Instant = ContinuousClock.Instant
    private let limit: Instant
    private(set) var deadline: Instant

    init(at start: Instant) {
        limit = start.advanced(by: .seconds(600))
        deadline = start.advanced(by: .seconds(120))
    }

    mutating func allows(_ now: Instant, interaction: Bool = false) -> Bool {
        guard now < deadline else { return false }
        if interaction { deadline = min(limit, now.advanced(by: .seconds(120))) }
        return true
    }

    static func canCarryPrivateText(from earlier: DraftSnapshot?, to current: DraftSnapshot) -> Bool {
        guard let earlier, earlier.before != nil, earlier.after != nil,
              current.before != nil, current.after != nil else { return false }
        return earlier.sameComposition(as: current)
    }
}
