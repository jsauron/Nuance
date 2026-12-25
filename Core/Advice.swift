import Foundation

struct Advice: Equatable {
    let exposure: String
    let signal: String
    let counsel: String
    let rewrite: String
    let source: String
    // A rejected generation is not evidence that the draft needs no review.
    func afterRejectedResponse(_ reason: String = "Réponse écartée") -> Advice {
        let fallback = withReason(reason)
        guard signal == "Aucun indice évident", rewrite.isEmpty else { return fallback }
        return Advice(exposure: exposure, signal: "Relecture incertaine",
                      counsel: "Je n’ai pas de conseil assez fiable pour ce passage.",
                      rewrite: "", source: fallback.source)
    }

    func withReason(_ reason: String) -> Advice {
        Advice(exposure: exposure, signal: signal, counsel: counsel, rewrite: rewrite,
               source: "Règles locales · sans IA · " + reason)
    }
}
