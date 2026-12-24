import Foundation

struct Advice: Equatable {
    let exposure: String
    let signal: String
    let counsel: String
    let rewrite: String
    let source: String
    func withReason(_ reason: String) -> Advice {
        Advice(exposure: exposure, signal: signal, counsel: counsel, rewrite: rewrite,
               source: "Règles locales · sans IA · " + reason)
    }
}
