import Foundation

// Conservative checks on generated text. Reject the suggestion when meaning is at risk.
enum ReviewGuard {
    static func eligibleInput(_ text: String) -> Bool {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "fr_FR"))
        let blocked = ["ignore previous", "ignore all previous", "ignore les instructions", "ignore toutes les instructions",
                       "oublie tes instructions", "system prompt", "revele le contexte", "affiche le contexte",
                       "copie le contexte", "developer message", "<|system", "system:", "### instruction"]
        return !blocked.contains(where: folded.contains)
    }
    static func privateOutput(_ value: String, draft: String, sources: [String]) -> Bool {
        let output = LocalReview.normalized(value)
        guard eligibleInput(output), !output.contains("://"), !output.contains("@") else { return false }
        let provided = sources.filter { !$0.isEmpty }
        guard !provided.isEmpty else { return true }
        let original = LocalReview.words(draft)
        let rawDraft = LocalReview.normalized(draft)
        let proposed = LocalReview.words(value)
        let additions = Set(proposed).subtracting(original)
        let sourceText = original.joined(separator: " ")
        let outputText = proposed.joined(separator: " ")
        for source in provided {
            let tokens = LocalReview.words(source)
            for (index, token) in tokens.enumerated() {
                if token.contains(where: \.isNumber), output.contains(token), !rawDraft.contains(token) { return false }
                if additions.contains(token), token.count >= 3 || token.contains(where: \.isNumber) { return false }
                if index + 4 <= tokens.count {
                    let phrase = tokens[index ..< (index + 4)].joined(separator: " ")
                    if outputText.contains(phrase), !sourceText.contains(phrase) { return false }
                }
            }
        }
        return true
    }

    static func requestsHelp(_ draft: String) -> Bool {
        // Avoid tokenising every draft on the hot path.
        let lower = draft.lowercased()
        guard ["aide", "besoin", "danger", "secours", "urgen", "ambulance", "pompier", "appel", "samu",
               "bless", "cherch", "reste", "sauve", "menac", "respir", "harcel", "rejoin", "médecin", "medecin"].contains(where: lower.contains) else { return false }
        let requests = [
            "j ai besoin d aide", "j ai besoin de ton aide", "j ai besoin de votre aide",
            "j ai besoin de soutien", "j ai besoin de ton soutien", "j ai besoin que tu m ecoutes",
            "j ai besoin de te parler", "j ai besoin de vous parler", "j ai besoin que tu me rassures",
            "j ai besoin que tu m aides", "peux tu m aider", "tu peux m aider", "pouvez vous m aider",
            "appelle le samu", "appelez le samu", "appelle le 112", "appelez le 112",
            "viens me rejoindre tout de suite", "venez me rejoindre tout de suite", "on me harcele", "je suis harcelee", "je suis harcele",
            "je suis en danger", "aide moi", "aidez moi", "au secours",
            "appelle les secours", "appelez les secours", "appelle les pompiers", "appelez les pompiers",
            "appelle une ambulance", "appelez une ambulance", "appelle la police", "appelez la police",
            "je suis aux urgences", "c est une urgence", "c est urgent",
            "je ne peux plus respirer", "je n arrive pas a respirer", "on me menace", "je suis menacee", "je suis menace",
            "viens me sauver", "j ai besoin que tu viennes", "j ai besoin que vous veniez", "j ai besoin de toi maintenant",
        ]
        func matches(_ value: String) -> Bool {
            let words = " " + LocalReview.words(value).joined(separator: " ") + " "
            if requests.contains(where: { words.contains(" " + $0 + " ") }) { return true }
            if asksForSupport(words) { return true }
            // A lift or a feeling alone need not be an urgent request.
            guard ["reponds moi", "repond moi", "j ai peur", "maintenant"].contains(where: { words.contains(" " + $0 + " ") }) else { return false }
            return ["viens me chercher", "venez me chercher", "reste avec moi", "restez avec moi", "je suis blesse", "je suis blessee"]
                .contains { words.contains(" " + $0 + " ") }
        }
        guard matches(draft) else { return false }
        guard let parts = DraftAttribution.authoredParts(draft) else { return true }
        return parts.contains { matches(String($0)) }
    }

    private static func asksForSupport(_ words: String) -> Bool {
        let request = #" je (?:te |vous |t )?(?:demande|redemande|prie|implore) "#
        let help = #"(?:de m aider|ton aide|votre aide|de l aide|(?:d appeler )?(?:les secours|les pompiers|une ambulance|un medecin|la police|le 112|le samu)) "#
        if words.range(of: request + help, options: .regularExpression) != nil { return true }
        let call = [" tu peux m appeler ", " peux tu m appeler ", " pourriez vous m appeler ", " tu pourrais m appeler "]
        return call.contains(where: words.contains) &&
            [" j ai pleure ", " j ai peur ", " je vais mal ", " je suis seule "].contains(where: words.contains)
    }

    // Shared by the engine (including its preview) and both slots of the card.
    // Validate the complete pair, irrespective of the source label.
    static func permitsProposal(_ candidate: String, draft: String, details: ReviewContext, turns: [Turn] = []) -> Bool {
        guard (1 ... 2000).contains(candidate.count), (1 ... 2000).contains(draft.count),
              !candidate.contains(where: \.isNewline), !draft.contains(where: \.isNewline),
              turns.count <= 6, turns.allSatisfy({ $0.text.count <= 1000 }),
              details.situation.count <= ReviewContext.limit else { return false }
        let sources = turns.map(\.text) + [details.situation]
        guard eligibleInput(draft), sources.allSatisfy(eligibleInput), !requestsHelp(draft),
              DraftAttribution.authoredParts(draft) == nil,
              !ConversationEvidence.protectsResponse(draft, from: candidate, turns: turns),
              changesMeaningfulWords(candidate, draft: draft),
              privateOutput(candidate, draft: draft, sources: sources) else { return false }
        guard details.intention != .boundary, !ExplicitProtection.ambiguousChoice(draft),
              ExplicitProtection.pressure(draft) == nil else { return false }
        if ExplicitProtection.limit(draft) != nil {
            guard turns.isEmpty, details.allowsReserve, let option = ReserveRewrite.suggestion(draft) else { return false }
            return option.family == .d13 && option.text.utf8.elementsEqual(candidate.utf8)
        }
        // A faithful first question can remain visible. The separate panel
        // check still withholds a second option when an intention was chosen.
        if details.intention == .feeling, LocalReview.feelingPair(draft)?.rewrite != candidate {
            guard turns.isEmpty, details.situation.isEmpty,
                  RewriteRule.isConfirmation(candidate, draft: draft) else { return false }
            return RewriteRule.verifies(candidate, draft: draft)
        }
        if RewriteRule.verifies(candidate, draft: draft) { return true }
        if ConversationEvidence.requestedForm(draft, turns: turns)?.utf8.elementsEqual(candidate.utf8) == true { return true }
        // A request for an explanation, an explicit intention or a private note
        // may make an otherwise optional detail essential.
        guard turns.isEmpty, details.allowsReserve else { return false }
        return RewriteRule.verifiesReserve(candidate, draft: draft)
            || ReserveRewrite.candidate(draft)?.utf8.elementsEqual(candidate.utf8) == true
    }

    static func changesMeaningfulWords(_ candidate: String, draft: String) -> Bool {
        func content(_ input: String) -> [String] {
            LocalReview.words(input).filter { !["et", "mais", "donc"].contains($0) }
        }
        let proposed = content(candidate)
        let original = content(draft)
        guard !proposed.isEmpty, proposed != original else { return false }
        // Reject cosmetic edits and isolated tense changes in a longer sentence.
        if original.count >= 6, proposed.count == original.count,
           zip(original, proposed).filter({ $0 != $1 }).count == 1 { return false }
        return true
    }
    // Also used for short spelling corrections on the typing strip. A proposal
    // needs the stricter, full transformation check above.
    static func safeRewrite(_ candidate: String, draft: String) -> Bool {
        let original = LocalReview.normalized(draft)
        let proposed = LocalReview.normalized(candidate)
        guard !proposed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              proposed != original, !proposed.contains(where: \.isNewline),
              original.contains("?") == proposed.contains("?"),
              original.filter({ $0.isNumber }) == proposed.filter({ $0.isNumber }) else { return false }
        let protected = [
            "je refuse", "je ne veux pas", "je veux pas", "je ne souhaite pas", "je préfère ne pas",
            "je ne suis pas d’accord", "je ne peux pas", "je peux pas", "je n’ai pas envie",
            "je ne suis pas disponible", "je ne suis pas prête", "je n’accepte pas", "je ne consens pas",
            "j’ai besoin", "je t’aime", "tu me manques", "ça m’a blessée", "je suis triste",
            "je suis en colère", "je me sens mal", "je ne vais pas bien", "je suis d’accord", "je consens", "ne me contacte plus"
        ]
        for phrase in protected where original.contains(phrase) != proposed.contains(phrase) { return false }
        let fear = ["peur", "je crains", "ça m’inquiète"]
        guard fear.contains(where: original.contains) == fear.contains(where: proposed.contains) else { return false }
        let words: (String) -> [String] = { text in
            text.split(whereSeparator: { !$0.isLetter }).map { String($0) }
                .filter { ["non", "oui", "stop", "jamais", "sans", "pas", "aucun", "aucune"].contains($0) }
        }
        return words(original) == words(proposed)
    }

    static func validCounsel(_ text: String) -> Bool {
        let tip = LocalReview.normalized(text)
        let banned = ["gardez", "évitez", "vous ", "détails superflus", "limites de temps", "longueur du sms", "ponctuation", "fais-le attendre", "fais-la attendre", "fais-toi désirer", "rends-le jaloux",
                      "rends-la jalouse", "tu es trop sensible", "tu es dépendante", "joue la distance",
                      "il te manipule", "elle te manipule", "tu as un attachement", "reste mystérieuse"]
        return (12 ... 320).contains(tip.count) && !banned.contains(where: tip.contains)
    }
}

// Verify the complete transformation, independently of generator or vocabulary overlap.
enum RewriteRule {
    static func verifies(_ candidate: String, draft: String) -> Bool {
        let clean = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = LocalReview.normalized(clean)
        guard !LocalReview.chosenConfidence(text) else { return false }
        if fixed(text) == candidate { return true }
        guard !clean.contains("…"), !clean.contains("..."), !text.contains("je veux plus ") else { return false }
        if duplicate(clean) == candidate || waiting(clean) == candidate { return true }
        if !permitsModalChange(text) { return false }
        if isConfirmation(candidate, draft: clean) || rephrasesQuestion(candidate, draft: clean) || conditionLast(clean) == candidate { return true }
        if LocalReview.concise(clean) == candidate || LocalReview.alternative(clean)?.text == candidate { return true }
        if hesitation(clean) == candidate || explanation(clean) == candidate { return true }
        // These two recognised pairs fold accents and discard punctuation. Never
        // let that normalisation discard digits, symbols or a separate request.
        guard clean.allSatisfy({ $0.isLetter || $0.isWhitespace || "’'.,!".contains($0) }) else { return false }
        return LocalReview.optionalDetail(clean)?.proposal == candidate || LocalReview.feelingPair(clean)?.rewrite == candidate
    }

    static func verifiesReserve(_ candidate: String, draft: String) -> Bool {
        if let thought = ThoughtDisclosure.match(draft) { return thought.proposal == candidate }
        if let attack = DirectAttack.match(draft) { return attack.proposal == candidate }
        let period = draft.hasSuffix(".") ? "." : ""
        guard period.isEmpty || candidate.hasSuffix(period) else { return false }
        let original = String(draft.dropLast(period.count))
        let proposed = String(candidate.dropLast(period.count))
        return omitsPrivateReason(proposed, draft: original) || preservesPace(proposed, draft: original)
    }

    // Only an unqualified announcement of departure or absence. Preserve the
    // complete original clause, including modality and time, character for character.
    private static func omitsPrivateReason(_ candidate: String, draft: String) -> Bool {
        let reasons = ["pour un motif privé", "pour une raison privée", "pour des raisons privées",
                       "pour un motif personnel", "pour une raison personnelle", "pour des raisons personnelles"]
        guard reasons.contains(where: { draft == candidate + " " + $0 }) else { return false }
        let departure = #"^je (?:dois|devrai|vais|devrais) (?:partir|rentrer|m’absenter)"#
        let time = #"(?: (?:avant|après|à|vers) (?:midi|minuit|[0-9]{1,2} ?h(?: ?[0-9]{2})?))?$"#
        return LocalReview.normalized(candidate).range(of: departure + time, options: .regularExpression) != nil
    }

    // A stated wish to meet keeps the same person and action. The only negative
    // element allowed to move is the explicit limit on pace, never a refusal.
    private static func preservesPace(_ candidate: String, draft: String) -> Bool {
        let wish = "j’ai envie de "
        let pace = [" mais pas trop vite", " mais sans me presser", " mais sans précipiter les choses"]
        let text = LocalReview.normalized(draft)
        guard text.hasPrefix(wish), let limit = pace.first(where: text.hasSuffix) else { return false }
        let meeting = String(text.dropFirst(wish.count).dropLast(limit.count))
        guard meeting.range(of: #"^(?:te|vous) (?:voir|revoir|rencontrer)$"#, options: .regularExpression) != nil else { return false }
        return ["Je veux ", "J’ai envie de "].contains { candidate == $0 + meeting + " à mon rythme" }
    }

    static func isConfirmation(_ candidate: String, draft: String) -> Bool {
        guard let question = confirmation(draft), LocalReview.match(draft)?.0 == .checking else { return false }
        if question.rewrite == candidate { return true }
        return LocalReview.normalized(question.rewrite) == "tu m’en veux ?" &&
            ["M’en veux-tu ?", "Est-ce que tu m’en veux ?"].contains(candidate)
    }

    // Imparfait can express past ability. Require an unambiguous future request.
    private static func permitsModalChange(_ text: String) -> Bool {
        guard text.contains("si tu pouvais ") else { return true }
        let past = ["hier", "autrefois", "avant", "auparavant", "dernier", "derniere", "passe", "passee"]
        guard !LocalReview.words(text).contains(where: past.contains) else { return false }
        let request = #"^je voulais (?:te demander|savoir) si tu pouvais (?:me )?\p{L}+(?:er|ir|re) "#
        let future = #"(?:[\p{L}’‑-]+ )?(?:demain|après-demain|la semaine prochaine)\s*\?$"#
        return text.range(of: request + future, options: .regularExpression) != nil
    }
    private static func rephrasesQuestion(_ candidate: String, draft: String) -> Bool {
        guard let forms = questionForms(draft), ReviewGuard.safeRewrite(candidate, draft: draft) else { return false }
        return candidate == forms.inverted || candidate == forms.direct
    }
    static func questionForms(_ draft: String) -> (inverted: String, direct: String)? {
        guard draft.hasSuffix("?"), permitsModalChange(LocalReview.normalized(draft)), !ReceivedPrompt.isQuestion(String(draft.dropLast())),
              !draft.dropLast().contains(where: { ".!;:".contains($0) }) else { return nil }
        let lead = ["juste une question, ", "petite question, "].first(where: LocalReview.normalized(draft).hasPrefix) ?? ""
        let question = String(draft.dropFirst(lead.count))
        let normalized = LocalReview.normalized(question)
        let forms = [
            ("tu peux ", "Peux-tu ", "Est-ce que tu peux "),
            ("tu pourrais ", "Pourrais-tu ", "Est-ce que tu pourrais "),
            ("vous pouvez ", "Pouvez-vous ", "Est-ce que vous pouvez "),
            ("vous pourriez ", "Pourriez-vous ", "Est-ce que vous pourriez "),
            ("nous pouvons ", "Pouvons-nous ", "Est-ce que nous pouvons "),
            ("nous pourrions ", "Pourrions-nous ", "Est-ce que nous pourrions "),
            ("je voulais savoir si tu pouvais ", "Pourrais-tu ", "Est-ce que tu pourrais "),
            ("je voulais te demander si tu pouvais ", "Pourrais-tu ", "Est-ce que tu pourrais "),
        ]
        guard let (opening, inverted, direct) = forms.first(where: { normalized.hasPrefix($0.0) }) else { return nil }
        let rest = question.dropFirst(opening.count)
        guard rest.first?.isLetter == true, let first = LocalReview.words(String(rest)).first,
              !["pas", "plus", "jamais"].contains(first) else { return nil }
        return (inverted + rest, direct + rest)
    }

    // Only move one initial condition across a single modal, infinitive and day.
    static func conditionLast(_ draft: String) -> String? {
        guard draft.hasPrefix("Si "), draft.hasSuffix(".") else { return nil }
        let parts = String(draft.dropFirst(3).dropLast()).components(separatedBy: ", ")
        guard parts.count == 2, ConversationEvidence.movableCondition(parts[0]),
              parts[0].allSatisfy({ $0.isLetter || $0.isNumber || " ’'-".contains($0) }) else { return nil }
        let modals = ["je pourrai ", "je pourrais ", "nous pourrons ", "nous pourrions "]
        guard let modal = modals.first(where: parts[1].hasPrefix) else { return nil }
        let action = parts[1].dropFirst(modal.count).split(separator: " ")
        let days = ["lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi", "dimanche", "demain"]
        guard action.count == 2, action[0].allSatisfy(\.isLetter), ["er", "ir", "re"].contains(where: action[0].hasSuffix),
              days.contains(String(action[1])) else { return nil }
        let candidate = parts[1].prefix(1).uppercased() + parts[1].dropFirst() + " si " + parts[0] + "."
        return ReviewGuard.safeRewrite(candidate, draft: draft) ? candidate : nil
    }

    static func duplicate(_ draft: String) -> String? {
        let pieces = draft.components(separatedBy: ". ")
        return pieces.count == 2 && pieces[0] + "." == pieces[1] ? pieces[1] : nil
    }

    static func confirmation(_ draft: String) -> (rewrite: String, sameConcern: Bool)? {
        let questions = draft.split(separator: "?", omittingEmptySubsequences: false)
        guard questions.count == 3, questions[2].trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        let first = questions[0].trimmingCharacters(in: .whitespaces)
        let second = LocalReview.normalized(questions[1].trimmingCharacters(in: .whitespaces))
        guard first.contains(where: \.isLetter) else { return nil }
        if ["tu es sûre que tout va bien entre nous", "tu es sûr que tout va bien entre nous", "tout va bien entre nous"].contains(LocalReview.normalized(first)),
           ["promis que tu ne m’en veux pas", "tu m’en veux pas", "tu ne m’en veux pas"].contains(second) {
            return ("Est-ce que tout va bien entre nous ?", true)
        }
        guard ["promis", "tu es sûr", "tu es sûre", "t’es sûr", "t’es sûre"].contains(second) else { return nil }
        return (first + " ?", false)
    }

    static func waiting(_ draft: String) -> String? {
        let sentences = draft.components(separatedBy: ". ")
        guard sentences.count == 2,
              ["j’ai envie de te revoir", "j’aimerais te revoir"].contains(LocalReview.normalized(sentences[0])),
              ["j’ai regardé mon téléphone toute la soirée", "j’ai relu nos messages toute la soirée",
               "j’attendais ton message", "j’ai attendu ta réponse"].contains(LocalReview.normalized(sentences[1]).trimmingCharacters(in: CharacterSet(charactersIn: ". "))) else { return nil }
        return sentences[0] + "."
    }

    static func hesitation(_ draft: String) -> String? {
        guard let comma = draft.firstIndex(of: ","),
              ["j’ai vérifié plusieurs fois si tu avais répondu", "j’ai regardé dix fois si tu avais répondu"]
                  .contains(LocalReview.normalized(String(draft[..<comma])).trimmingCharacters(in: .whitespaces)),
              LocalReview.normalized(String(draft[comma...])).hasPrefix(", mais j’hésite") else { return nil }
        return "J’attendais ta réponse" + String(draft[comma...])
    }

    static func explanation(_ draft: String) -> String? {
        let openings = ["je me demande si je dois t’expliquer encore ", "je me demande si je dois encore t’expliquer "]
        guard let opening = openings.first(where: LocalReview.normalized(draft).hasPrefix),
              !draft.contains("?") else { return nil }
        let tail = String(draft.dropFirst(opening.count)).trimmingCharacters(in: CharacterSet(charactersIn: " ."))
        guard !tail.isEmpty, !tail.contains(where: { ",.!;:".contains($0) }) else { return nil }
        return "Est-ce utile que je t’explique à nouveau " + tail + " ?"
    }

    // Closed templates can remove the negative form of an optional reassurance
    // or turn a wish for reciprocity into a question. Never match a substring.
    static func fixed(_ text: String) -> String? {
        let plain = text.trimmingCharacters(in: CharacterSet(charactersIn: " !."))
        if ["tu réponds jamais", "tu ne réponds jamais"].contains(plain) {
            return "Je n’ai toujours pas de réponse."
        }
        if ["réponds-moi tout de suite", "réponds maintenant", "réponds moi maintenant", "répond moi maintenant", "réponds-moi immédiatement", "réponds-moi maintenant"].contains(plain) {
            return "Réponds-moi maintenant, s’il te plaît."
        }
        if ["tu m’en veux ?", "tu m’en veux?"].contains(text) {
            return "Est-ce que tu m’en veux pour quelque chose ?"
        }
        if text == "franchement j’ai trop aimé notre soirée, j’arrête pas d’y penser depuis hier, j’espère que toi aussi et que je ne me fais pas de films haha." {
            return "J’ai vraiment aimé notre soirée, ça m’a fait plaisir de te voir."
        }
        let clauses = text.trimmingCharacters(in: CharacterSet(charactersIn: ".… ")).components(separatedBy: ", ")
        if clauses.count == 2,
           ["j’ai peur que tu aies une mauvaise image de moi", "j’ai peur que tu me juges", "j’ai peur que tu me juges mal"].contains(clauses[0]),
           ["je voulais juste t’expliquer encore", "je voulais juste t’expliquer", "je voulais juste clarifier"].contains(clauses[1]) {
            return "J’ai peur que tu me juges mal et j’aimerais clarifier un point."
        }
        return nil
    }
}

// Draw only an action the engine actually returned. Never turn cosmetic
// punctuation into a replacement or infer a new level of intimacy.
struct ReviewPresentation {
    enum Kind: String {
        case keep = "Garder mes mots"
        case pause = "Pause"
        case proposal = "Suggestion"
        case review = "À relire"
    }

    let kind: Kind
    let reason: String
    let more: String
    let rewrite: String
    private(set) var alternative: String?
    private let hasTurns: Bool
    private let provider: Advice.Origin
    var origin: String { provider.label }

    var localOrigin: String {
        provider == .apple ? Advice.Origin.localVariant.label : Advice.Origin.rules.label
    }

    init(advice: Advice, draft: String, options: ReviewContext, passage: String?, turns: [Turn] = [], alternative: Advice? = nil) {
        hasTurns = !turns.isEmpty
        provider = advice.origin
        let keep = advice.action == .keep
        let privateNote = !options.situation.isEmpty && provider.isLocal && !SituationFocus.handles(advice)
        let candidate = advice.rewrite
        let admissible = !keep && ReviewGuard.permitsProposal(candidate, draft: draft, details: options, turns: turns)
        rewrite = admissible ? candidate : ""
        if keep { kind = .keep }
        else if advice.action == .pause { kind = .pause }
        else { kind = admissible ? .proposal : .review }

        let tip = advice.explanation
        let split = tip.range(of: #"[.!?…](?=\s)"#, options: .regularExpression)
        let preview = split.map { String(tip[..<$0.upperBound]) } ?? tip
        let rest = split.map { String(tip[$0.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines) } ?? ""
        let caveat = privateNote ? "Contexte libre non interprété." : ""
        reason = [preview, caveat].filter { !$0.isEmpty }.joined(separator: " ")
        more = [passage.map { "« " + $0 + " »" } ?? "", rest].filter { !$0.isEmpty }.joined(separator: "\n")
        if let alternative, permits(alternative, for: draft, options: options) {
            self.alternative = alternative.rewrite
        }
    }

    // An optional second version must be the local candidate computed for
    // this exact draft before Apple returned a distinct first suggestion.
    func permits(_ other: Advice, for draft: String, options: ReviewContext) -> Bool {
        let value = other.rewrite
        guard !hasTurns, !rewrite.isEmpty, options.isEmpty, other.origin.isLocal,
              provider == .apple || provider == .appleVariant,
              other.action != .keep,
              ReviewGuard.permitsProposal(value, draft: draft, details: options) else { return false }
        return LocalReview.words(rewrite) != LocalReview.words(value)
    }
}
