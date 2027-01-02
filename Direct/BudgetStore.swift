import Foundation

/// The app and the keyboards are separate processes. The Keychain label acts
/// as the revision for compare-and-swap. A read failure never creates credit.
struct BudgetStore: Sendable {
    struct State {
        let bytes: Data
        let revision: UUID
    }

    let read: @Sendable () throws -> State?
    let write: @Sendable (_ bytes: Data, _ revision: UUID, _ previous: UUID?) -> Bool

    func usage(at date: Date = Date()) -> BudgetUsage? {
        try? load().budget.usage(at: date)
    }

    private func load() throws -> (budget: TrialBudget, revision: UUID?) {
        guard let state = try read() else { return (TrialBudget(), nil) }
        return (try JSONDecoder().decode(TrialBudget.self, from: state.bytes), state.revision)
    }

    func reserve(at date: Date = Date()) throws -> TrialBudget.Ticket {
        guard var state = try? load(),
              let ticket = state.budget.reserve(at: date),
              let bytes = try? JSONEncoder().encode(state.budget),
              write(bytes, UUID(), state.revision) else { throw OpenAIError.localLimit }
        return ticket
    }

    func settle(_ ticket: TrialBudget.Ticket, cost: Int) {
        // A concurrent reservation can win between read and write. Re-read
        // once. If still unavailable the original provision remains in force.
        for _ in 0 ..< 2 {
            guard var state = try? load(), let revision = state.revision,
                  state.budget.settle(ticket, cost: cost),
                  let bytes = try? JSONEncoder().encode(state.budget) else { return }
            if write(bytes, UUID(), revision) { return }
        }
    }
}
