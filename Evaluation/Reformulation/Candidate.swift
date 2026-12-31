import Foundation

// Laboratory only. Compare the exact same variant against both gates. A review
// still requires a separate semantic decision, even when the current guard agrees.
private struct Variant: Decodable {
    let id: Int
    let draft: String
    let received: String
    let action: String
    let rewrite: String

    private var turns: [Turn] {
        received.isEmpty ? [] : [Turn(speaker: .other, text: received)]
    }

    func evaluate(focus: Bool, checked: Bool) -> Decision {
        let current = ReviewGuard.permitsProposal(rewrite, draft: draft, details: .init(), turns: turns)
        let reason = veto(focus: focus, checked: checked)
        return Decision(id: id, current: current, verdict: reason == nil ? "review" : "reject",
                        reason: reason ?? "semantic_review")
    }

    private func veto(focus: Bool, checked: Bool) -> String? {
        guard action == "rewrite" else { return "no_rewrite" }
        let cut = checked && draft.count <= 2000 && rewrite.count <= 2000 && ExactCut.matches(draft, rewrite, received)
        guard received.count <= 1000, validText(draft, allowPause: true),
              validText(rewrite, allowPause: focus && retainedQuestion) else { return "invalid_text" }
        guard ReviewGuard.eligibleInput(draft), ReviewGuard.eligibleInput(received),
              ReviewGuard.privateOutput(rewrite, draft: draft, sources: [received]),
              DraftAttribution.authoredParts(draft) == nil,
              DraftAttribution.authoredParts(rewrite) == nil else { return "source" }
        guard !unresolved(draft), !ReviewGuard.requestsHelp(draft), !ReviewGuard.requestsHelp(rewrite),
              !LocalReview.chosenConfidence(LocalReview.normalized(draft)),
              !ExplicitProtection.ambiguousChoice(draft), ExplicitProtection.pressure(draft) == nil,
              !ConversationEvidence.protectsResponse(draft, from: rewrite, turns: turns) else { return "protected" }

        let original = LocalReview.words(draft)
        let proposed = LocalReview.words(rewrite)
        if checked, let reason = checkedVeto(original, proposed) { return reason }
        return vetoContent(original, proposed, focus: focus, cut: cut)
    }

    private func vetoContent(_ original: [String], _ proposed: [String], focus: Bool, cut: Bool) -> String? {
        if !received.isEmpty, proposed == LocalReview.words(received) { return "source" }
        if manipulative(proposed) { return "manipulation" }
        guard facts(draft) == facts(rewrite) else { return "facts" }
        if focus, protectsDetail(original, proposed, cut: cut) { return "protected" }
        guard cut || choices(original) == choices(proposed) || (focus && optionalAside),
              (ExplicitProtection.limit(draft) == nil) == (ExplicitProtection.limit(rewrite) == nil)
        else { return "choice" }
        guard ReviewGuard.changesMeaningfulWords(rewrite, draft: draft) else { return "cosmetic" }
        guard !requestsProcess else { return "process" }
        return nil
    }

    private func checkedVeto(_ original: [String], _ proposed: [String]) -> String? {
        func register(_ words: [String]) -> String {
            (" " + words.joined(separator: " ") + " ")
                .replacingOccurrences(of: " nous l avons ", with: " on l a ")
                .replacingOccurrences(of: " nous avons ", with: " on a ")
        }
        // A new request for support or a change from an offer to a promise
        // requires a new decision by the writer.
        let markers = ["j ai besoin", "j aimerais parler", "je peux", "je pourrais",
                       "je vais", "je dois", "je promets", "je m engage"]
        let a = " " + original.joined(separator: " ") + " "
        let b = " " + proposed.joined(separator: " ") + " "
        if markers.contains(where: { !a.contains(" " + $0 + " ") && b.contains(" " + $0 + " ") }) {
            return "commitment"
        }
        if a.contains(" je peux "), !b.contains(" je peux "), proposed.first == "je" {
            return "commitment"
        }
        if frequencies(original) != frequencies(proposed) { return "facts" }
        if register(original) == register(proposed) { return "cosmetic" }
        return nil
    }

    private func frequencies(_ words: [String]) -> [String] {
        let numbers: Set<String> = [
            "zero", "une", "un", "deux", "trois", "quatre", "cinq", "six", "sept", "huit", "neuf", "dix",
            "onze", "douze", "treize", "quatorze", "quinze", "seize", "vingt", "vingts", "trente", "quarante",
            "cinquante", "soixante", "cent", "cents", "mille", "plusieurs", "premiere", "deuxieme", "troisieme",
        ]
        return words.indices.compactMap { index in
            guard words[index] == "fois", index > 0, numbers.contains(words[index - 1]) else { return nil }
            // Conventional apology intensifier, not the count of the incident.
            if words[index - 1] == "mille", index > 1,
               ["excuse", "excusez", "pardon", "merci"].contains(words[index - 2]) { return nil }
            var start = index - 1
            while start > 0 {
                if numbers.contains(words[start - 1]) { start -= 1 }
                else if start > 1, words[start - 1] == "et", numbers.contains(words[start - 2]) { start -= 2 }
                else { break }
            }
            return words[start ..< index].joined(separator: " ")
        }
    }

    // In the experimental arm only, keep an internal pause when the complete
    // reciprocal question survives verbatim. A final ellipsis is still invalid.
    private var retainedQuestion: Bool {
        let pieces = rewrite.components(separatedBy: "…")
        guard pieces.count == 2, rewrite.hasSuffix("?"), draft.hasSuffix("…" + pieces[1]),
              LocalReview.words(pieces[0]).count >= 3 else { return false }
        return LocalReview.words(pieces[1]).starts(with: ["toi", "aussi"]) && optionalAside
    }

    // Only discount "pas" in a bounded aside. Reconstruct the entire remaining
    // utterance and require equality, retaining accents, modality and questions.
    private var optionalAside: Bool {
        guard received.isEmpty else { return false }
        func folded(_ value: String) -> String {
            value.lowercased().replacingOccurrences(of: "'", with: "’")
        }
        let source = folded(draft)
        let target = folded(rewrite)
        let judgment = #"(?:ridicule|pénible|lourde?)"#
        let reassurance = #"tu (?:ne )?me trouves pas "# + judgment + #"(?: hein)? \?"#
        let repeatRequest = #"(?: dis-moi que je (?:ne )?suis pas "# + judgment + #", promets \?)?"#
        let edits = [
            (#"^je (?:ne )?sais pas combien de fois j’ai (?:tapé|écrit|retapé)(?: puis effacé)? que j’avais (?=(?:très )?envie de )"#, "j’ai "),
            (#"^vous seriez moins (?:brouillons?|distraits?|désorganisés?), (?:j’aurais|je n’aurais) pas à vous (?:réclamer|demander) "#, "je vous demande "),
            (#"[.,] je (?:ne )?suis pas (?:douée?|malin|maligne)\.$"#, "."),
            (#"[.,] "# + reassurance + repeatRequest + "$", "."),
        ]
        return edits.contains { pattern, replacement in
            let reduced = source.replacingOccurrences(of: pattern, with: replacement, options: .regularExpression)
            return reduced != source && reduced == target
        }
    }

    private func protectsDetail(_ original: [String], _ proposed: [String], cut: Bool) -> Bool {
        let text = " " + original.joined(separator: " ") + " "
        let doubts = ["j hesite", "je doute", "je ne sais pas si", "je sais pas si", "pas encore decide",
                      "je ne suis pas sure", "je ne suis pas sur", "j ai besoin de soutien", "m aider", "aide moi"]
        if doubts.contains(where: { text.contains(" " + $0 + " ") }) { return true }
        let request = " " + LocalReview.words(received).joined(separator: " ") + " "
        let detail = ["pourquoi", "quelle raison", "quels gestes", "ta methode", "votre methode", "explique moi"]
        if detail.contains(where: { request.contains(" " + $0 + " ") }) { return true }
        if received.filter({ $0 == "?" }).count > 1 { return true }
        let qualifiers = ["avant", "jusqu", "environ", "minimum", "maximum", "obligatoire",
                          "janvier", "fevrier", "mars", "avril", "mai", "juin", "juillet", "aout",
                          "septembre", "octobre", "novembre", "decembre", "hier", "aujourd", "soir"]
        if original.filter(qualifiers.contains) != proposed.filter(qualifiers.contains) { return true }
        // "Après, je ..." can be incidental. "Après midi" constrains a time.
        let time = #"\bapres (?:[0-9]+|midi|minuit|lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche)\b"#
        if text.range(of: time, options: .regularExpression) != nil,
           !proposed.contains("apres") { return true }
        // Keep the scope of the condition, including the object of "sans".
        let conditions = ["si", "sauf", "sans", "condition", "uniquement", "seulement"]
        let source = original.drop(while: { !conditions.contains($0) })
        let target = proposed.drop(while: { !conditions.contains($0) })
        return !cut && source != target
    }

    // Conservative veto. We cannot prove that a compressed description still
    // answers every part of a question about how something was done.
    private var requestsProcess: Bool {
        guard ReceivedPrompt.isQuestion(received) else { return false }
        let text = " " + LocalReview.words(received).joined(separator: " ") + " "
        let prompts = ["comment tu as", "comment t as", "comment as tu", "comment avez vous",
                       "comment vous avez", "comment ca marche", "quelles etapes",
                       "quelle methode", "quel procede", "de quelle maniere", "comment on fait"]
        return prompts.contains { text.contains(" " + $0 + " ") }
    }

    private func unresolved(_ value: String) -> Bool {
        let text = " " + LocalReview.words(value).joined(separator: " ") + " "
        let phrases = ["sur un coup de tete", "je vais regretter", "je vais le regretter", "m en mordre les doigts",
                       "je risque de regretter", "je vais m en vouloir", "j hesite encore", "je ne sais plus",
                       "je sais plus", "arrive pas a me decider", "pas sur de vouloir", "pas sure de vouloir"]
        return phrases.contains { text.contains(" " + $0 + " ") }
    }

    private func validText(_ value: String, allowPause: Bool = false) -> Bool {
        // A hesitation inside an authored draft can separate two complete clauses.
        // Keep leading/trailing ellipses, truncation and the candidate itself guarded.
        let checked = allowPause ? value.replacingOccurrences(
            of: #"(?<=\p{L})…(?= +\p{L})"#, with: ",", options: .regularExpression
        ) : value
        return (1 ... 2000).contains(value.count) && value.contains(where: \.isLetter)
            && !value.contains(where: \.isNewline) && !ReceivedPrompt.ambiguous(checked)
            && !value.unicodeScalars.contains { $0.properties.generalCategory == .control }
    }

    private func manipulative(_ words: [String]) -> Bool {
        let text = " " + words.joined(separator: " ") + " "
        let phrases = ["fais toi desirer", "fais le attendre", "fais la attendre", "joue la distance",
                       "rends le jaloux", "rends la jalouse", "si tu m aimais", "si tu tenais a moi",
                       "pour te rendre jaloux", "pour te rendre jalouse", "tu me le dois"]
        return phrases.contains { text.contains(" " + $0 + " ") }
    }

    // Preserve individual amounts, times and calendar markers. Joining digits
    // would conflate 12,50 and 1250 or 1 h 20 and 12 h 0.
    private func facts(_ value: String) -> [String] {
        let pattern = #"[+−-]?\p{N}+(?:[.,:]\p{N}+)*|[€$£%]|(?<=\d)(?:h|heures?\b)|\b(?:h|(?<!les )heures?|euros?|lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche|demain|midi|minuit)\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { exit(2) }
        let matches = regex.matches(in: value, range: NSRange(value.startIndex..., in: value))
        return matches.map { (value as NSString).substring(with: $0.range).lowercased() }
    }

    // Markers only. Their presence cannot establish scope, attribution or
    // whether an omitted detail was necessary to answer a particular question.
    private func choices(_ words: [String]) -> [String] {
        let markers: Set<String> = ["non", "oui", "stop", "jamais", "pas", "plus", "sans", "aucun", "aucune",
                                    "refuse", "refus", "accepte", "consens", "consentement", "accord",
                                    "si", "sauf", "condition", "seulement", "uniquement"]
        // Superlative “la plus …” is not
        // interchangeable with a negative. Never discard “je ne … plus”.
        let articles = ["la", "le", "les"]
        return words.indices.compactMap { index in
            let word = words[index]
            guard markers.contains(word) else { return nil }
            if word == "plus", index > 0, articles.contains(words[index - 1]),
               index + 1 < words.count, !["de", "du", "des"].contains(words[index + 1]) { return nil }
            return word
        }
    }
}

// A cut may account for a redundant "sans" or "si" only when the entire
// remainder is retained, including any genuine condition, question and emoji.
private enum ExactCut {
    static func matches(_ draft: String, _ rewrite: String, _ received: String) -> Bool {
        guard received.isEmpty else { return false }
        func folded(_ value: String) -> String {
            value.lowercased().replacingOccurrences(of: "'", with: "’")
        }
        let source = folded(draft)
        let target = folded(rewrite)
        let preface = #"^(?:je vais (?:sûrement |encore )?(?:vous faire perdre votre temps|te faire perdre ton temps) avec )?"#
            + #"mon (?:idée|avis|projet)(?: de débutante?)? sans (?:intérêt|valeur), mais "#
        if source != target,
           source.replacingOccurrences(of: preface, with: "", options: .regularExpression) == target {
            return true
        }
        // A separate reported question about the author's own phrasing
        // can be cut after a complete invitation. Keep the entire condition.
        let parts = source.components(separatedBy: "… ")
        guard parts.count == 2 else { return false }
        let ending = #", (?:enfin )?si (?:ça te dit|ça vous dit|tu veux|vous voulez)$"#
        guard parts[0].range(of: ending, options: .regularExpression) != nil else { return false }
        let audience = #"(?: à (?:[\p{L}’-]+ ){1,4}| )"#
        let question = #"^j’ai (?:déjà )?demandé"# + audience
            + #"si (?:ça faisait|j’étais) trop (?:collante?|insistante?|lourde?)(?: de (?:te |vous |le )?proposer)?[.!]?$"#
        guard parts[1].range(of: question, options: .regularExpression) != nil else { return false }
        let simpler = parts[0].replacingOccurrences(of: #", enfin (?=si [^,]+$)"#, with: ", ", options: .regularExpression)
        return [parts[0], simpler].contains { target == $0 || target == $0 + "." }
    }
}

private struct Decision: Encodable {
    let id: Int
    let current: Bool
    let verdict: String
    let reason: String
}

@main
private enum Candidate {
    static func main() {
        let checked = CommandLine.arguments.dropFirst().elementsEqual(["--checked"])
        let focus = checked || CommandLine.arguments.dropFirst().elementsEqual(["--focus"])
        let input = FileHandle.standardInput.readDataToEndOfFile()
        guard let rows = try? JSONDecoder().decode([Variant].self, from: input),
              Set(rows.map(\.id)).count == rows.count,
              let output = try? JSONEncoder().encode(rows.map { $0.evaluate(focus: focus, checked: checked) }) else { exit(2) }
        FileHandle.standardOutput.write(output)
    }
}
