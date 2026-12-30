import Foundation

extension Checks {
    static func routingChecks() -> Int {
        let draft = "Tu m’en veux ? Promis ?"
        let local = NuanceEngine.fallback(draft)
        let keep = local.adapting("Libellé inédit.", .keep, rewrite: local.rewrite)
        let pause = local.adapting("Libellé inédit.", .pause)
        let label = Advice(exposure: "", signal: "Aucun indice évident", explanation: "Conserver · extrait cité",
                           rewrite: local.rewrite, origin: .apple)
        func card(_ advice: Advice) -> ReviewPresentation {
            ReviewPresentation(advice: advice, draft: draft, options: .init(), passage: nil)
        }
        precondition(!local.rewrite.isEmpty && card(keep).kind == .keep && card(keep).rewrite.isEmpty)
        precondition(card(pause).kind == .pause && card(pause).rewrite.isEmpty)
        precondition(card(label).kind == .proposal && card(label).rewrite == local.rewrite)
        precondition(!ConversationEvidence.handles(label) && !SituationFocus.handles(label))
        precondition(!NuanceEngine.readyLocally(keep, details: .init()))
        let received = Turn(speaker: .other, text: "Tu veux m’en parler ?")
        let invited = NuanceEngine.fallback("Je voulais juste t’expliquer", context: [received])
        precondition(invited.action == .keep && invited.origin == .rules)
        let late = pause.afterRejectedResponse("IA locale · Apple")
        precondition(late.origin.isLocal && card(late).kind == .pause)
        let neutral = Advice(exposure: "", signal: "Refus explicite", explanation: "Texte modifié",
                             rewrite: "", action: .keep, topic: .noSignal)
        precondition(!ConversationEvidence.handles(neutral) && card(neutral.afterRejectedResponse()).kind == .review)
        return 8
    }
}
