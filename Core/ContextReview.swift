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
              body.allSatisfy({ $0.isLetter || $0.isNumber || "’‑-,".contains($0) || ($0.isWhitespace && !$0.isNewline) })
        else { return nil }
        return body
    }

    static func invites(_ draft: String, from last: Turn?) -> Bool {
        guard let body = direct(last), DraftAttribution.authoredParts(draft) == nil, !ambiguous(draft) else { return false }
        let open = ["peux-tu m’expliquer", "tu peux m’expliquer", "pourquoi", "je t’écoute",
                    "tu peux m’en parler", "tu veux en parler", "tu veux m’en parler", "raconte-moi",
                    "qu’est-ce qui s’est passé"]
        if open.contains(body) { return true }
        if isQuestion(last?.text ?? ""), asksAboutDetail(body, draft: draft) { return true }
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

    // A direct question can make the detail *itself* the answer. Match the
    // whole object, including whose message it was, before preserving it.
    private static func asksAboutDetail(_ body: String, draft: String) -> Bool {
        guard !isQuestion(draft),
              body.allSatisfy({ $0.isLetter || $0.isWhitespace || "’‑-".contains($0) }) else { return false }
        var subject = LocalReview.words(body)
        if subject.starts(with: ["est", "ce", "que"]) { subject.removeFirst(3) }
        if subject.starts(with: ["as", "tu"]) { subject.swapAt(0, 1) }
        let answer = " " + LocalReview.words(draft).joined(separator: " ") + " "
        let prompt = subject.joined(separator: " ")
        if ["tu attendais mon message", "attendais tu mon message"].contains(prompt) {
            return answer.contains(" j attendais ton message ")
        }
        let details = ["tu as attendu ma reponse", "tu as regarde ton telephone toute la soiree",
                       "tu as relu nos messages toute la soiree", "tu as attendu mon message"]
        guard details.contains(prompt) else { return false }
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
        situation.isEmpty && [.unspecified, .reserve, .mystery, .interestAndReserve].contains(intention)
    }

    private func thoughtAdvice(_ advice: Advice, turns: [Turn]) -> Advice {
        if turns.isEmpty && allowsReserve { return advice }
        let tip: String
        switch intention {
        case .feeling: tip = "Tu veux dire ce que tu ressens. Garde les mots qui expriment l’intensité de ta pensée."
        case .boundary: tip = "Quelle limite veux-tu exprimer ? Garde les mots qui la rendent claire."
        default: tip = "Si le temps passé à y penser compte dans cet échange, tu peux le préciser."
        }
        return advice.adapting(tip, .keep)
    }

    private func feelingAdvice(_ advice: Advice) -> Advice {
        let tip: String
        switch intention {
        case .feeling: tip = "Commence par ce que tu ressens. Tu peux le dire même si tu n’arrives pas encore à l’expliquer."
        case .reserve, .mystery, .interestAndReserve: tip = "Tu peux nommer ton ressenti et garder les raisons pour toi. Rien ne t’oblige à raconter ce qui s’est passé."
        case .distance: tip = "Tu peux dire comment tu vas sans t’engager à en parler davantage."
        case .calm: tip = "Tu peux dire ce que tu ressens, même si la cause reste floue."
        case .boundary: tip = "Quelle limite veux-tu poser en plus de dire ce que tu ressens ?"
        default: tip = feelingFocus ?? advice.explanation
        }
        let rewrite = intention == .boundary ? "" : advice.rewrite
        return advice.adapting(tip, .review, rewrite: rewrite)
    }

    private var feelingFocus: String? {
        switch relationship {
        case .work: return "Si cela touche ton travail, quelle conséquence concrète veux-tu signaler ? Les raisons personnelles peuvent rester privées."
        case .group: return "Qu’as-tu envie de dire à tout le groupe ? Tu peux garder certains détails pour une personne en particulier."
        case .unknown, .acquaintance: return "Que souhaites-tu faire savoir à cette personne, même sans raconter ce qui s’est passé ?"
        case .partner, .friend, .closeFriend, .family: return "Dire que tu vas mal peut suffire pour ouvrir la discussion. Si tu veux du soutien, tu peux préciser ce qui t’aiderait."
        default: return nil
        }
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
        case .mystery:
            return "Quel détail as-tu envie de garder pour toi sans cacher ce que tu veux dire ?"
        case .calm:
            return "Que veux-tu faire comprendre, même si le désaccord reste entier ?"
        case .distance:
            return "Quel rythme de contact te conviendrait maintenant ?"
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
        case (.group, .privacy), (.group, .hesitation):
            return "As-tu envie de partager ce détail avec tout le groupe ?"
        case (.unknown, .privacy), (.acquaintance, .privacy):
            return "Quelle information veux-tu donner à cette personne maintenant ?"
        case (.ambiguous, .waiting), (.ambiguous, .reciprocity):
            return "Veux-tu exprimer ton envie ou demander ce que l’autre souhaite ?"
        case (.new, .waiting), (.recent, .waiting), (.crush, .waiting):
            return "Veux-tu dire ton envie de vous revoir ou aussi raconter l’attente ?"
        case (.former, .waiting):
            return "Que veux-tu dire aujourd’hui de cette attente ?"
        default: return nil
        }
    }

    private func pause(_ advice: Advice, kind: LocalReview.Kind?) -> Advice {
        guard kind == .privacy, intention == .unspecified, let tip = relationshipFocus(kind) else { return advice }
        return advice.adapting(tip, .pause)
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
        if advice.action == .keep {
            guard advice.topic == .noSignal, intention == .clarify, turns.isEmpty, situation.isEmpty,
                  !ReceivedPrompt.ambiguous(draft) else { return advice }
            return clarified(advice, draft: draft)
        }
        if advice.topic == .uncertainFeeling { return feelingAdvice(advice) }
        if advice.action == .pause { return pause(advice, kind: kind) }
        if let family = finding?.family { return family.contextualAdvice(advice, options: self) }
        if kind == .thought { return thoughtAdvice(advice, turns: turns) }
        return focusedAdvice(advice, kind: kind, turns: turns)
    }

    private func clarified(_ advice: Advice, draft: String) -> Advice {
        let question = RewriteRule.questionForms(draft)?.inverted
        guard let text = question ?? RewriteRule.conditionLast(draft),
              ReviewGuard.permitsProposal(text, draft: draft, details: self) else { return advice }
        let tip = question == nil ? "Tu peux annoncer la date en premier et préciser de quoi elle dépend."
            : "Tu peux commencer par la demande et garder toutes tes précisions."
        return Advice(exposure: advice.exposure, signal: question == nil ? "Date sous condition" : "Question directe",
                      explanation: tip, rewrite: text, action: .rephrase, topic: .clarification, origin: advice.origin)
    }

    private func focusedAdvice(_ advice: Advice, kind: LocalReview.Kind?, turns: [Turn]) -> Advice {
        // Keep the precise advice when it remains true even without a proposal.
        if [.reserve, .mystery, .interestAndReserve].contains(intention) {
            if advice.topic == .introduction { return advice }
            if let kind, [.checking, .monitoring, .explanation, .repeated].contains(kind) { return advice }
        }
        guard let tip = focus(kind, turns: turns) else { return advice }
        let rewrite = intention == .boundary || intention == .feeling ? "" : advice.rewrite
        return advice.adapting(tip, rewrite.isEmpty ? .review : advice.action, rewrite: rewrite)
    }
}

extension ContextBuffer {
    func isDuplicate(_ text: String, as speaker: Speaker) -> Bool {
        let clean = LocalReview.normalized(text.trimmingCharacters(in: .whitespacesAndNewlines))
        return turns.contains { $0.speaker == speaker && LocalReview.normalized($0.text) == clean }
    }
}

// Interpret the request separately from the subject it refers to. An adverb
// can change a request to repeat into a request to reword. Unknown complements
// must still match the previous turn before permission to edit is granted.
extension ReceivedPrompt {
    enum Edit { case repeatText, reword, shorten }

    static func permitsInversion(_ tail: Substring) -> Bool {
        // "ou" links two choices. "où" asks for a place. Do not fold accents here.
        let words = tail.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber })
        let open: Set<Substring> = ["qui", "quoi", "où", "quand", "comment", "pourquoi", "combien", "quel", "quels",
                                    "quelle", "quelles", "lequel", "laquelle", "lesquels", "lesquelles"]
        let ambiguous: Set<Substring> = ["pas", "jamais", "plus", "rien", "personne", "guère", "aucune", "aucun"]
        return !words.isEmpty && words.first != "ou" && words.last != "ou" &&
            open.isDisjoint(with: words) && ambiguous.isDisjoint(with: words)
    }

    static func edit(_ question: String) -> (operation: Edit, object: String)? {
        let leads = ["tu peux", "peux tu", "tu pourrais", "pourrais tu", "vous pouvez", "pouvez vous",
                     "vous pourriez", "pourriez vous", "est ce que tu peux", "est ce que vous pouvez",
                     "tu veux bien", "vous voulez bien", "tu me", "vous me"]
        guard let lead = leads.first(where: { question.hasPrefix($0 + " ") }) else { return nil }
        var task = String(question.dropFirst(lead.count + 1))
        if let suffix = [" s il te plait", " s il vous plait", " stp", " svp"].first(where: task.hasSuffix) {
            task.removeLast(suffix.count)
        }
        if lead.hasSuffix(" me") {
            return conjugatedEdit(task)
        }
        if task.hasPrefix("me ") { task.removeFirst(3) }
        return infinitiveEdit(task)
    }

    private static func conjugatedEdit(_ text: String) -> (Edit, String)? {
        let imperative = ["renvoies": "renvoyer", "renvoyez": "renvoyer", "repetes": "repeter",
                          "repetez": "repeter", "redis": "redire", "redites": "redire",
                          "reformules": "reformuler", "reformulez": "reformuler"]
        let parts = text.split(separator: " ", maxSplits: 1)
        guard let first = parts.first, let verb = imperative[String(first)] else { return nil }
        return infinitiveEdit(verb + text.dropFirst(first.count))
    }

    private static func infinitiveEdit(_ text: String) -> (Edit, String)? {
        let verbs = ["repeter", "redire", "renvoyer", "recopier", "reformuler", "le dire autrement",
                     "faire plus court", "poser", "formuler"]
        guard let verb = verbs.first(where: { text == $0 || text.hasPrefix($0 + " ") }) else { return nil }
        let repeats = ["repeter", "redire", "renvoyer", "recopier"].contains(verb)
        let phrase = String(text.dropFirst(verb.count)).trimmingCharacters(in: .whitespaces)
        if verb == "faire plus court" { return (.shorten, phrase) }
        if ["renvoyer", "recopier", "redire"].contains(verb), phrase.isEmpty { return nil }
        let same = ["mot pour mot", "a l identique", "tel quel", "telle quelle", "sans changer un mot",
                    "sans rien changer", "exactement", "en gardant les memes mots", "en gardant exactement les memes mots"]
        let rephrase = ["autrement", "differemment", "avec d autres mots", "en d autres termes",
                        "pour que je comprenne mieux"]
        if let object = stripModifier(phrase, same) { return repeats ? (.repeatText, object) : nil }
        if let object = stripModifier(phrase, rephrase) {
            guard !["renvoyer", "recopier"].contains(verb) else { return nil }
            return (.reword, object)
        }
        if ["poser", "formuler"].contains(verb) { return nil }
        return (repeats ? .repeatText : .reword, phrase)
    }

    private static func stripModifier(_ phrase: String, _ choices: [String]) -> String? {
        for modifier in choices {
            if phrase == modifier { return "" }
            if phrase.hasPrefix(modifier + " ") { return String(phrase.dropFirst(modifier.count + 1)) }
            if phrase.hasSuffix(" " + modifier) { return String(phrase.dropLast(modifier.count + 1)) }
        }
        return nil
    }
}
