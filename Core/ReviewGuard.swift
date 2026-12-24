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
        let original = LocalReview.normalized(draft)
        guard eligibleInput(output), !output.contains("://"), !output.contains("@") else { return false }
        for source in sources {
            let tokens = LocalReview.normalized(source).split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            for (index, token) in tokens.enumerated() {
                if token.contains(where: { $0.isNumber }) && !original.contains(token) && output.contains(token) { return false }
                if index + 4 <= tokens.count {
                    let phrase = tokens[index..<(index + 4)].joined(separator: " ")
                    if output.contains(phrase) && !original.contains(phrase) { return false }
                }
            }
        }
        return true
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
        return (12...320).contains(tip.count) && !banned.contains(where: tip.contains)
    }
}
