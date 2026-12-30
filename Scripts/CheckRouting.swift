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
        let reserve = ReviewContext(relationship: .friend, intention: .reserve)
        let specific = NuanceEngine.fallback(draft, details: reserve)
        precondition(!specific.rewrite.isEmpty && card(specific).reason == card(local).reason)
        precondition(Advice.passage("Extrait « Tu m’en veux »", in: "Tu m'en veux ?") == "Tu m'en veux")
        precondition(Advice.passage("Extrait « absent »", in: draft) == nil)
        let withContext = ReviewPresentation(advice: label, draft: draft, options: .init(), passage: nil, turns: [received])
        precondition(withContext.rewrite.isEmpty)
        let other = label.adapting("Une seule question.", .review, rewrite: "M’en veux-tu ?")
        let both = ReviewPresentation(advice: other, draft: draft, options: .init(), passage: nil, alternative: local)
        precondition(both.alternative == local.rewrite)
        let greeting = Turn(speaker: .other, text: "Bonjour")
        let one = ReviewPresentation(advice: other, draft: draft, options: .init(), passage: nil, turns: [greeting], alternative: local)
        precondition(one.rewrite == other.rewrite && one.alternative == nil)
        let blocked = NuanceEngine.fallback("Je voudrais mentionner @club.", details: reserve)
        precondition(blocked.rewrite.isEmpty && !blocked.explanation.contains("autre façon"))
        for text in ["Je regarde ton profil cinq fois par jour.", "Je voulais juste te dire que si Zoé confirme, je pourrai livrer jeudi."] {
            let adapted = NuanceEngine.fallback(text, details: reserve)
            precondition(adapted.explanation == NuanceEngine.fallback(text).explanation)
        }
        return 17
    }
}
