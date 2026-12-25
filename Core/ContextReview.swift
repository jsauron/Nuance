import Foundation

extension ReviewContext {
    // The action drives both the card badge and the permission to show a rewrite.
    private static func combined(_ counsel: String, insight: String) -> String {
        guard !insight.isEmpty else { return counsel }
        if ["Conserver · ", "Attendre · ", "Reformuler · "].contains(where: counsel.hasPrefix) {
            return counsel + " " + insight
        }
        return insight + " " + counsel
    }

    private func feelingAdvice(_ advice: Advice) -> Advice {
        let tip: String
        switch intention {
        case .feeling: tip = "Commence par ce que tu ressens. Tu peux le dire même si tu n’arrives pas encore à l’expliquer."
        case .reserve, .interestAndReserve: tip = "Tu peux nommer ton ressenti et garder les raisons pour toi. Rien ne t’oblige à raconter ce qui s’est passé."
        case .boundary: tip = "Tu évoques ton ressenti. Y a-t-il aussi une limite que tu souhaites poser ?"
        default:
            switch relationship {
            case .work: tip = "Si cela touche ton travail, quelle conséquence concrète veux-tu signaler ? Les raisons personnelles peuvent rester privées."
            case .partner, .friend: tip = "Dire que tu vas mal peut suffire pour ouvrir la discussion. Si tu veux du soutien, tu peux préciser ce qui t’aiderait."
            default: return advice
            }
        }
        return Advice(exposure: advice.exposure, signal: advice.signal, counsel: tip, rewrite: advice.rewrite, source: advice.source)
    }

    func contextualize(_ advice: Advice, draft: String, turns: [Turn]) -> Advice {
        if advice.signal == "Ressenti et incertitude" { return feelingAdvice(advice) }
        if advice.counsel.hasPrefix("Conserver") && intention == .unspecified { return advice }
        let last = turns.last
        let incoming = last?.speaker == .other ? LocalReview.normalized(last?.text ?? "") : ""
        let question = incoming.contains("?")
        let kind = LocalReview.match(draft)?.0
        var insight = ""
        var rewrite = advice.rewrite
        if last?.speaker == .me, turns.suffix(2).count == 2,
           turns.suffix(2).allSatisfy({ $0.speaker == .me }), kind == .checking || kind == .approval {
            insight = "Les deux derniers extraits sont de toi. Quelle question reste ouverte ?"
        } else if question && (kind == .explanation || kind == .repeated) {
            insight = "Le dernier message reçu contient une question. Garde les détails qui y répondent."
        } else if !incoming.isEmpty && !question && (kind == .waiting || kind == .hesitation) {
            insight = "Veux-tu répondre au dernier message ou aussi raconter ce que tu as vécu entre les deux ?"
        }
        switch intention {
        case .boundary:
            if kind != .boundary { insight = "Quelle limite veux-tu rendre explicite ? Dis ce que tu acceptes et ce que tu refuses." }
            rewrite = ""
        case .feeling:
            insight = "Garde les mots qui disent ce que tu ressens, même si cela prend une phrase de plus."
            rewrite = ""
        case .reserve:
            if insight.isEmpty { insight = "Que veux-tu que l’autre sache aujourd’hui ? Le reste peut rester privé." }
        case .interestAndReserve:
            if insight.isEmpty { insight = "Garde ce qui t’a plu sans avoir à détailler l’attente ou les projets." }
        case .interest:
            if insight.isEmpty { insight = "Garde la phrase qui dit ce qui t’a plu ou ton envie de vous revoir." }
        case .clarify:
            if insight.isEmpty { insight = "Quel point précis veux-tu éclaircir ? Formule-le en une question." }
        case .unspecified: break
        }
        if relationship == .work && (kind == .privacy || kind == .hesitation) {
            insight = "Au travail, quelle information suffit à expliquer la conséquence concrète pour l’autre ?"
        } else if relationship == .new && kind == .waiting && intention != .feeling {
            insight = "Vous faites connaissance. Veux-tu dire ton envie de vous revoir ou aussi raconter l’attente ?"
        }
        guard !insight.isEmpty || rewrite != advice.rewrite else { return advice }
        return Advice(exposure: advice.exposure, signal: advice.signal,
                      counsel: Self.combined(advice.counsel, insight: insight),
                      rewrite: rewrite, source: advice.source)
    }
}

extension ContextBuffer {
    func isDuplicate(_ text: String, as speaker: Speaker) -> Bool {
        let clean = LocalReview.normalized(text.trimmingCharacters(in: .whitespacesAndNewlines))
        return turns.contains { $0.speaker == speaker && LocalReview.normalized($0.text) == clean }
    }
}
