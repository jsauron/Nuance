import Foundation

// Interpret only a single, attributed request. A quoted question or an
// unrelated subject must not make an explanation appear to have been requested.
enum ReceivedPrompt {
    static func direct(_ last: Turn?) -> String? {
        guard let last, last.speaker == .other, last.text.count <= 1000,
              ReviewGuard.eligibleInput(last.text), DraftAttribution.authoredParts(last.text) == nil else { return nil }
        let text = LocalReview.normalized(last.text).trimmingCharacters(in: .whitespacesAndNewlines)
        let body = text.trimmingCharacters(in: CharacterSet(charactersIn: ".?!").union(.whitespaces))
        guard !body.isEmpty, !body.contains(where: { $0.isNewline || ".?!;:<>…“”«»".contains($0) }) else { return nil }
        return body
    }

    static func invites(_ draft: String, from last: Turn?) -> Bool {
        guard let body = direct(last) else { return false }
        let open = ["peux-tu m’expliquer", "tu peux m’expliquer", "pourquoi", "je t’écoute",
                    "tu peux m’en parler", "tu veux en parler", "tu veux m’en parler", "raconte-moi",
                    "qu’est-ce qui s’est passé", "comment tu te sens"]
        if open.contains(body) { return true }
        guard let start = ["peux-tu m’expliquer ", "tu peux m’expliquer ", "pourquoi ", "raconte-moi "]
            .first(where: body.hasPrefix) else { return false }
        let request = String(body.dropFirst(start.count))
        guard request.allSatisfy({ $0.isLetter || $0.isWhitespace || "’‑-".contains($0) }) else { return false }
        var subject = LocalReview.words(request)
        if subject.first == "pourquoi" { subject.removeFirst() }
        let answer = " " + LocalReview.words(draft).joined(separator: " ") + " "
        return replies(to: subject).contains { answer.contains(" " + $0 + " ") }
    }

    private static let ownership = ["ton": "mon", "ta": "ma", "tes": "mes", "mon": "ton", "ma": "ta", "mes": "tes"]

    private static func replies(to subject: [String]) -> [String] {
        guard (2 ... 8).contains(subject.count), let first = subject.first else { return [] }
        let replacements = ["tu as": "j ai", "tu es": "je suis", "tu etais": "j etais",
                            "tu avais": "j avais", "tu veux": "je veux", "tu peux": "je peux"]
        if first == "tu", subject.count > 2, let stem = replacements[subject.prefix(2).joined(separator: " ")] {
            let complement = subject.dropFirst(2).map { ownership[$0] ?? $0 }.joined(separator: " ")
            var variants = [stem + " " + complement]
            if ["tu es", "tu etais"].contains(subject.prefix(2).joined(separator: " ")) {
                if ["absent", "absente"].contains(complement) { variants.append("mon absence") }
                if complement == "en retard" { variants.append("mon retard") }
            }
            return variants
        }
        let forms = ["ce": ["ce", "le", "mon"], "cet": ["cet", "l", "mon"],
                     "cette": ["cette", "la", "ma", "mon"], "ces": ["ces", "les", "mes"]]
        let noun = subject.dropFirst().map { ownership[$0] ?? $0 }.joined(separator: " ")
        if let reply = ownership[first] { return [reply + " " + noun] }
        if let articles = forms[first] { return articles.map { $0 + " " + noun } }
        guard ["le", "la", "les", "l"].contains(first) else { return [] }
        return [first + " " + noun]
    }

    static func asksFeeling(_ last: Turn?) -> Bool {
        guard let body = direct(last) else { return false }
        return ["et toi, tu as ressenti quoi", "qu’est-ce que tu as ressenti", "tu as aimé notre soirée"].contains(body)
    }
}

extension ReviewContext {
    var allowsReserve: Bool {
        situation.isEmpty && [.unspecified, .reserve, .interestAndReserve].contains(intention)
    }

    private func thoughtAdvice(_ advice: Advice, turns: [Turn]) -> Advice {
        if turns.isEmpty && allowsReserve { return advice }
        let tip: String
        switch intention {
        case .feeling: tip = "Tu veux dire ce que tu ressens. Garde les mots qui expriment l’intensité de ta pensée."
        case .boundary: tip = "Quelle limite veux-tu exprimer ? Garde les mots qui la rendent claire."
        default: tip = "Si le temps passé à y penser compte dans cet échange, tu peux le préciser."
        }
        return Advice(exposure: advice.exposure, signal: advice.signal, counsel: "Conserver · " + tip,
                      rewrite: "", source: advice.source)
    }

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

    private func turnInsight(for kind: LocalReview.Kind?, turns: [Turn]) -> String {
        let last = turns.last
        if last?.speaker == .me, turns.suffix(2).count == 2,
           turns.suffix(2).allSatisfy({ $0.speaker == .me }), kind == .checking || kind == .approval {
            return "Les deux derniers extraits sont de toi. Quelle question reste ouverte ?"
        } else if (kind == .waiting || kind == .hesitation), ReceivedPrompt.direct(last) != nil, last?.text.contains("?") == false {
            return "Veux-tu répondre au dernier message ou aussi raconter ce que tu as vécu entre les deux ?"
        }
        return ""
    }

    func contextualize(_ advice: Advice, draft: String, turns: [Turn]) -> Advice {
        if isEmpty && turns.isEmpty { return advice }
        if advice.signal == "Ressenti et incertitude" { return feelingAdvice(advice) }
        if advice.counsel.hasPrefix("Conserver") && intention == .unspecified { return advice }
        let kind = LocalReview.match(draft)?.0
        if kind == .thought && !advice.counsel.hasPrefix("Attendre · ") { return thoughtAdvice(advice, turns: turns) }
        if kind == .directAttack { return advice }
        var insight = turnInsight(for: kind, turns: turns)
        var rewrite = advice.rewrite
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
