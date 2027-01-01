import Foundation

/// Extra exclusions for automatic submissions. Manual reviews keep their own preview policy.
/// This is a conservative screen for French and English, never a guarantee of anonymity.
enum AutomaticPrivacy {
    // MacInput projects the context down to the relationship and intention enums.
    // Its existing policy checks those enums, size, sensitive content and control characters.
    static func allows(_ input: MacInput) -> Bool {
        guard input.received.isEmpty, input.allowed, let sensitive else { return false }
        let text = input.draft.precomposedStringWithCompatibilityMapping
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "fr_FR"))
        let range = NSRange(text.startIndex..., in: text)
        guard sensitive.firstMatch(in: text, range: range) == nil else { return false }
        // Keep accents here so that a complete « je suis là » survives the article check.
        let words = input.draft.lowercased().split { !$0.isLetter }
        guard words.count >= 2, let last = words.last, !unfinished.contains(last),
              words.reduce(0, { $0 + $1.count }) >= 7 else { return false }
        return true
    }

    private static let unfinished: Set<Substring> = [
        "le", "la", "les", "du", "de", "des", "que", "et", "ou", "parce", "mais", "qu", "d", "l", "j",
        "the", "and", "but", "because"
    ]

    private static let sensitive = try? NSRegularExpression(pattern: [
        // Mixed scripts, unexpected joiners and invisible separators. Keep joined emoji.
        #"[\p{L}&&[^\p{Latin}]]|[\p{Zl}\p{Zp}]|[\p{L}\p{N}]\x{200D}|\x{200D}[\p{L}\p{N}]"#,
        // Domains (any suffix), contact details and location.
        #"[#@_]|\w[.。]\p{L}{2}|\b(?:https?|ftp|mailto|www|telephone|phone|portable|email|courriel|numero)\b"#,
        #"\b(?:point|dot)\s+(?:fr|com|net|org|io)\b|\d+\s+(?:place|cours|route|voie)\b|\b(?:chemin|allee|quai|lotissement|residence|appartement|etage|postcode|zip\s+code)\b"#,
        #"\b(?:je m['’ ]?appelle|mon nom|my name|nom de famille|prenom|date de naissance|birthdate)\b"#,
        // Numeric codes, identifiers and payment information. Ordinary times like 19h30 remain eligible.
        #"\p{N}(?:[\W_]*\p{N}){2}|\p{L}\p{N}+\p{L}|\p{L}{3}\p{N}|\p{N}\p{L}{3}|\p{Sc}"#,
        #"\b(?:login|username|pseudo|clef?|key|authentification|verification|banque|bank|bancaire|paypal|titulaire|euros?|dollars?)\b"#,
        // Additional health, medical and identity indicators beyond the manual filter.
        #"\b(?:psy|psycholog\w*|psychiatr\w*|consultation|clinique|malade|medical|hospital|illness|health|symptome\w*|medicament\w*|antibioti\w*|medication\w*|prescription|pharmaci\w*|diabet\w*|depressi\w*|carte d['’ ]identite|identity card)\b"#,
        #"[’'/:=\-]\s*$"#
    ].joined(separator: "|"))
}
