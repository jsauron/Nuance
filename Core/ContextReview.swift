import Foundation

// Interpret only a single, attributed request. A quoted question or an
// unrelated subject must not make an explanation appear to have been requested.
enum ReceivedPrompt {
    private static let questions = CharacterSet(charactersIn: "?¿՞؟፧⁇⁈⁉‽⸮﹖？❓❔")
    private static let endings = questions.union(.whitespaces).union(CharacterSet(charactersIn: ".!\u{FE0E}\u{FE0F}"))

    // Examine scalars before word folding, including emoji with a variation selector.
    static func isQuestion(_ text: String) -> Bool {
        text.unicodeScalars.contains(where: questions.contains)
    }

    static func ambiguous(_ text: String) -> Bool {
        // Single quotes are acceptable as apostrophes inside words only.
        let pattern = #"[‘‚‛‹›…]|\.{2,}|(?<!\p{L})['’]|['’](?!\p{L})"#
        return text.range(of: pattern, options: .regularExpression) != nil
    }

    static func direct(_ last: Turn?, by author: Speaker = .other) -> String? {
        guard let last, last.speaker == author, last.text.count <= 1000,
              ReviewGuard.eligibleInput(last.text), DraftAttribution.authoredParts(last.text) == nil else { return nil }
        let text = LocalReview.normalized(last.text).trimmingCharacters(in: .whitespacesAndNewlines)
        let body = text.trimmingCharacters(in: endings)
        guard !body.isEmpty, !ambiguous(text), !isQuestion(body),
              !body.contains(where: { $0.isNewline || ".!;:<>“”«»".contains($0) }) else { return nil }
        return body
    }

    static func invites(_ draft: String, from last: Turn?) -> Bool {
        guard let body = direct(last), DraftAttribution.authoredParts(draft) == nil, !ambiguous(draft) else { return false }
        let open = ["peux-tu m’expliquer", "tu peux m’expliquer", "pourquoi", "je t’écoute",
                    "tu peux m’en parler", "tu veux en parler", "tu veux m’en parler", "raconte-moi",
                    "qu’est-ce qui s’est passé"]
        if open.contains(body) { return true }
        if asksFeeling(last) || ["comment tu te sens", "comment te sens-tu", "comment tu vas"].contains(body) {
            return describesFeeling(draft, question: body)
        }
        guard let start = ["peux-tu m’expliquer ", "tu peux m’expliquer ", "pourquoi ", "raconte-moi ",
                           "est-ce que tu peux m’expliquer ", "tu pourrais m’expliquer ", "pourrais-tu m’expliquer ",
                           "pouvez-vous m’expliquer ", "vous pouvez m’expliquer "]
            .first(where: body.hasPrefix) else { return false }
        let request = String(body.dropFirst(start.count))
        guard request.allSatisfy({ $0.isLetter || $0.isWhitespace || "’‑-".contains($0) }) else { return false }
        var subject = LocalReview.words(request)
        if subject.first == "pourquoi" { subject.removeFirst() }
        let uncertain = ["pas", "jamais", "ne", "non", "sans", "aucun", "aucune", "sauf"]
        guard !subject.contains(where: uncertain.contains) else { return false }
        let answer = " " + LocalReview.words(draft).joined(separator: " ") + " "
        return replies(to: subject).contains { answer.contains(" " + $0 + " ") }
    }

    private static func describesFeeling(_ draft: String, question: String) -> Bool {
        let answer = " " + LocalReview.words(draft).joined(separator: " ") + " "
        if question == "tu as aimé notre soirée" { return answer.contains(" notre soiree ") }
        let feelings = ["je me sens", "je ressens", "j ai ressenti", "j ai peur", "je vais mal", "je vais bien",
                        "je ne vais pas bien", "je suis triste", "je suis heureuse", "je suis heureux", "ca me pese",
                        "je suis perdue", "je suis perdu", "je suis en colere", "ca m a blessee", "ca m a blesse",
                        "j ai pleure", "j ai beaucoup pleure", "je pleure", "j ai fondu en larmes",
                        "j ai aime", "j ai trop aime", "j ai beaucoup aime", "j ai adore", "tu me manques"]
        return feelings.contains { answer.contains(" " + $0 + " ") }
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

    private func feelingAdvice(_ advice: Advice) -> Advice {
        let tip: String
        switch intention {
        case .feeling: tip = "Commence par ce que tu ressens. Tu peux le dire même si tu n’arrives pas encore à l’expliquer."
        case .reserve, .interestAndReserve: tip = "Tu peux nommer ton ressenti et garder les raisons pour toi. Rien ne t’oblige à raconter ce qui s’est passé."
        case .boundary: tip = "Quelle limite veux-tu poser en plus de dire ce que tu ressens ?"
        default:
            switch relationship {
            case .work: tip = "Si cela touche ton travail, quelle conséquence concrète veux-tu signaler ? Les raisons personnelles peuvent rester privées."
            case .partner, .friend: tip = "Dire que tu vas mal peut suffire pour ouvrir la discussion. Si tu veux du soutien, tu peux préciser ce qui t’aiderait."
            default: return advice
            }
        }
        let rewrite = intention == .boundary ? "" : advice.rewrite
        return Advice(exposure: advice.exposure, signal: advice.signal, counsel: tip, rewrite: rewrite, source: advice.source)
    }

    private func turnInsight(for kind: LocalReview.Kind?, turns: [Turn]) -> String? {
        if turns.count >= 2, turns.suffix(2).allSatisfy({ $0.speaker == .me }),
           kind == .checking || kind == .approval {
            return "Quelle question reste ouverte après tes deux derniers messages ?"
        }
        return nil
    }

    private func focus(_ kind: LocalReview.Kind?, turns: [Turn]) -> String? {
        switch intention {
        case .boundary:
            return "Quelle limite veux-tu rendre explicite ?"
        case .feeling:
            return "Garde les mots qui disent ce que tu ressens, même si cela prend une phrase de plus."
        case .reserve:
            return "Que veux-tu partager aujourd’hui ? Le reste peut rester privé."
        case .interestAndReserve:
            return "Tu peux montrer ton intérêt et garder pour toi les détails plus personnels."
        case .interest:
            return "Garde les mots qui expriment ton intérêt."
        case .clarify:
            return "Quel point précis veux-tu éclaircir ?"
        case .unspecified: return relationshipFocus(kind) ?? turnInsight(for: kind, turns: turns)
        }
    }

    private func relationshipFocus(_ kind: LocalReview.Kind?) -> String? {
        switch (relationship, kind) {
        case (.work, .privacy), (.work, .hesitation):
            return "Au travail, quelle information suffit pour expliquer ce qui change concrètement ?"
        case (.new, .waiting):
            return "Veux-tu dire ton envie de vous revoir ou aussi raconter l’attente ?"
        case (.former, .waiting):
            return "Que veux-tu dire aujourd’hui de cette attente ?"
        default: return nil
        }
    }

    private func pause(_ advice: Advice, kind: LocalReview.Kind?) -> Advice {
        guard kind == .privacy, intention == .unspecified, let tip = relationshipFocus(kind) else { return advice }
        return Advice(exposure: advice.exposure, signal: advice.signal, counsel: "Attendre · " + tip,
                      rewrite: "", source: advice.source)
    }

    func contextualize(_ advice: Advice, draft: String, turns: [Turn]) -> Advice {
        if isEmpty && turns.isEmpty { return advice }
        guard DraftAttribution.authoredParts(draft) == nil else { return advice }
        let finding = LocalFinding(draft)
        let kind = finding?.kind
        if kind == .directAttack || kind == .escalation { return advice }
        if let decision = ConversationEvidence.review(advice, draft: draft, turns: turns, intention: intention) {
            return decision
        }
        if advice.counsel.hasPrefix("Conserver · ") { return advice }
        if advice.signal == "Ressenti et incertitude" { return feelingAdvice(advice) }
        if advice.counsel.hasPrefix("Attendre · ") { return pause(advice, kind: kind) }
        if let family = finding?.family { return family.contextualAdvice(advice, options: self) }
        if kind == .thought { return thoughtAdvice(advice, turns: turns) }
        guard let tip = focus(kind, turns: turns) else { return advice }
        let rewrite = intention == .boundary || intention == .feeling ? "" : advice.rewrite
        let prefix = !rewrite.isEmpty && advice.counsel.hasPrefix("Reformuler · ") ? "Reformuler · " : ""
        return Advice(exposure: advice.exposure, signal: advice.signal, counsel: prefix + tip,
                      rewrite: rewrite, source: advice.source)
    }
}

extension ContextBuffer {
    func isDuplicate(_ text: String, as speaker: Speaker) -> Bool {
        let clean = LocalReview.normalized(text.trimmingCharacters(in: .whitespacesAndNewlines))
        return turns.contains { $0.speaker == speaker && LocalReview.normalized($0.text) == clean }
    }
}
