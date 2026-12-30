import Foundation

// Labels are presentation only. A translated explanation or an excerpt that
// happens to match a label must never change the decision or unlock a rewrite.
struct Advice: Equatable {
    enum Action: String {
        case review = ""
        case keep = "Conserver · "
        case pause = "Attendre · "
        case rephrase = "Reformuler · "
    }

    enum Topic {
        case general, introduction, noSignal, uncertainFeeling, repeatedTurn, alternative, conversation, clarification, situation
    }

    enum Origin: Equatable {
        case rules, fallback(String), apple, appleVariant, localVariant

        var isLocal: Bool {
            switch self {
            case .rules, .fallback: return true
            case .apple, .appleVariant, .localVariant: return false
            }
        }

        var label: String {
            switch self {
            case .rules: return "Règles locales · sans IA"
            case let .fallback(reason): return Self.rules.label + " · " + reason
            case .apple: return "IA locale · Apple"
            case .appleVariant: return "Conseil local · Variante IA Apple"
            case .localVariant: return "Conseil IA Apple · Variante locale"
            }
        }
    }

    let exposure: String
    let signal: String
    let explanation: String
    let rewrite: String
    var action: Action = .review
    var topic: Topic = .general
    var origin: Origin = .rules
    var counsel: String { action.rawValue + explanation }
    var source: String { origin.label }

    // A rejected generation is not evidence that the draft needs no review.
    func afterRejectedResponse(_ reason: String = "Réponse écartée") -> Advice {
        guard topic == .noSignal, rewrite.isEmpty else { return withReason(reason) }
        return Advice(exposure: exposure, signal: "Relecture incertaine",
                      explanation: "Je n’ai pas de conseil assez fiable pour ce passage.",
                      rewrite: "", origin: .fallback(reason))
    }

    func withReason(_ reason: String) -> Advice {
        var copy = self
        copy.origin = .fallback(reason)
        return copy
    }

    func adapting(_ tip: String, _ action: Action, rewrite: String = "") -> Advice {
        Advice(exposure: exposure, signal: signal, explanation: tip, rewrite: rewrite,
               action: action, topic: topic, origin: origin)
    }
}

extension Advice {
    // An explanation label is not a quotation. Show only a span the host supplied.
    static func passage(_ signal: String, in draft: String) -> String? {
        let candidate: String
        if let start = signal.firstIndex(of: "«"), let end = signal.lastIndex(of: "»"), start < end {
            candidate = String(signal[signal.index(after: start) ..< end]).trimmingCharacters(in: .whitespacesAndNewlines)
        } else { candidate = signal }
        guard (2 ... 100).contains(candidate.count),
              let span = draft.range(of: candidate, options: [.caseInsensitive]) ??
              draft.range(of: candidate.replacingOccurrences(of: "’", with: "'"), options: [.caseInsensitive]),
              draft[span].count < draft.count else { return nil }
        return String(draft[span])
    }
}
