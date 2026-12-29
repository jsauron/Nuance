import Foundation

// Manual review benchmark. Never compiled into the host or the extensions.
// Only numeric IDs, decisions, durations and validity flags leave the replay.
@main
private enum Replay {
    struct Item: Decodable {
        let id: Int
        let draft: String
        let received: String
        var context: [Turn] { received.isEmpty ? [] : [Turn(speaker: .other, text: received)] }
    }

    struct Answer: Decodable {
        let id: Int
        let status: String
        let ms: Double
        let action: String
        let evidence: String
        let advice: String
        let rewrite: String
    }

    struct Result: Encodable {
        let id: Int
        let automatic: Bool
        let local: String
        let localMs: Double
        let localRewrite: Bool
        let consult: Bool
        var status = "unavailable"
        var raw = "abstain"
        var ms = 0.0
        var offered = false
        var isolatedRewrite = false
        var verifiedRewrite = false
        var grounded = false
        var check = "unavailable"
        var hybrid = "abstain"
        var hybridMs = 0.0
        var hybridRewrite = false
        var route = "unavailable"
    }

    static func elapsed(_ start: UInt64) -> Double {
        Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6
    }

    // A neutral card is silent. An ordinary question in an alert is not
    // necessarily a request to clarify a choice.
    static func localAction(_ local: Advice, draft: String) -> String {
        if local.counsel.hasPrefix("Conserver · ") { return "keep" }
        if ExplicitProtection.pressure(draft) != nil || ExplicitProtection.ambiguousChoice(draft) { return "clarify" }
        if let signal = ConversationEvidence(rawValue: local.signal),
           [.choice, .pace, .discretion, .personal].contains(signal) { return "clarify" }
        return "alert"
    }

    static func inspect(_ item: Item, _ answer: Answer) -> Result {
        let start = DispatchTime.now().uptimeNanoseconds
        let draft = item.draft
        let turns = item.context
        let local = NuanceEngine.fallback(draft, context: turns)
        let card = ReviewPresentation(advice: local, draft: draft, options: .init(), passage: nil)
        let action = localAction(local, draft: draft)
        // The proposed policy reserves generation for drafts without a decision.
        // It cannot infer intent when the local detector missed a protection.
        let consult = local.signal == "Aucun indice évident" &&
            ReviewGuard.eligibleInput(draft) && turns.allSatisfy { ReviewGuard.eligibleInput($0.text) } &&
            !LocalReview.chosenConfidence(LocalReview.normalized(draft)) && DraftAttribution.authoredParts(draft) == nil
        let cost = elapsed(start)
        var result = Result(id: item.id, automatic: ReadingCue.local(draft).0 != .neutral,
                            local: action, localMs: cost, localRewrite: !card.rewrite.isEmpty, consult: consult)
        result.status = answer.status
        result.ms = answer.ms
        let validation = DispatchTime.now().uptimeNanoseconds
        if answer.status == "ok" {
            result.raw = answer.action
            result.offered = !answer.rewrite.isEmpty
            result.check = check(answer, item)
            result.grounded = result.check == "ok"
            result.verifiedRewrite = answer.action == "alert" && result.offered && result.grounded &&
                ReviewGuard.permitsProposal(answer.rewrite, draft: draft, details: .init(), turns: turns)
        }
        let validationMs = elapsed(validation)
        applyPolicy(answer, validationMs: validationMs, result: &result)
        // Diagnostic outside the timed path. Never promotes a rejected answer.
        if result.offered {
            result.isolatedRewrite = ReviewGuard.permitsProposal(answer.rewrite, draft: draft, details: .init(), turns: turns)
        }
        return result
    }

    static func check(_ answer: Answer, _ item: Item) -> String {
        if answer.action == "keep" {
            return answer.advice.isEmpty && answer.evidence.isEmpty && answer.rewrite.isEmpty ? "ok" : "extra"
        }
        if answer.action == "clarify", !answer.rewrite.isEmpty || !answer.advice.contains("?") { return "question" }
        guard (4 ... 100).contains(answer.evidence.count) else { return "length" }
        guard item.draft.range(of: answer.evidence, options: .literal) != nil else { return "quote" }
        guard ReviewGuard.validCounsel(answer.advice) else { return "advice" }
        return ReviewGuard.privateOutput(answer.advice, draft: item.draft, sources: [item.received]) ? "ok" : "context"
    }

    // Offline replay only. Model time includes the request, not user typing.
    static func applyPolicy(_ answer: Answer, validationMs: Double, result: inout Result) {
        result.hybridMs = result.localMs
        if !result.consult {
            result.route = "local"
            result.hybrid = result.local
            result.hybridRewrite = result.localRewrite
            return
        }
        result.hybridMs += answer.ms + validationMs
        if answer.status != "ok" {
            result.route = answer.status
        } else if result.hybridMs >= 2500 {
            result.route = "late"
        } else if !result.grounded {
            result.route = "rejected"
        } else {
            result.route = "model"
            result.hybrid = result.raw
            result.hybridRewrite = result.verifiedRewrite
        }
        result.hybridMs = min(result.hybridMs, 2500)
    }

    static func main() throws {
        guard CommandLine.arguments.count == 1 else { exit(2) }
        let cases = try Data(contentsOf: URL(fileURLWithPath: "Evaluation/ModelBench/inputs.json"))
        let inputs = try JSONDecoder().decode([Item].self, from: cases)
        let raw = FileHandle.standardInput.readDataToEndOfFile()
        let answers = try JSONDecoder().decode([Answer].self, from: raw)
        guard inputs.count == 48, inputs.map(\.id) == answers.map(\.id) else { exit(2) }
        let results = zip(inputs, answers).map(inspect)
        FileHandle.standardOutput.write(try JSONEncoder().encode(results))
    }
}
