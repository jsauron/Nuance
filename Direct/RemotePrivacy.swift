import Foundation

/// A conservative blocklist for the opt-in preview, not an anonymizer.
/// Check bounded input before display and check the exact payload again before transport.
enum RemotePrivacy {
    private static let patterns = [
        // Credentials, verification codes, long tokens and payment information.
        #"\b(password|passcode|passphrase|mdp|pwd|mot\W*de\W*passe|code|pin|digicode|otp|2fa|cvv|cvc|token|bearer|jeton|clef?\W*(api|privee|secrete)|api\W*key|identifiants?)\b"#,
        #"nuance[\W_]*mac|\b(sk[-_]|gh[pousr]_|github_pat_|xox[baprs]-)|[a-z0-9_+/=-]{24,}"#,
        #"\b(iban|bic|swift|rib|virement|carte\W*(bancaire|bleue|de\W*credit)|compte\W*bancaire|bank\W*account|credit\W*card|salaire|securite\W*sociale)\b"#,
        #"\d(?:[\s.()\p{Pd}/]*\d){3,}"#,
        // Addresses, contact information and external identifiers.
        #"@|://|\bwww\.|\b[\w-]+\.(fr|com|org|net|io|co|me|app|dev|ch|be|uk)\b"#,
        #"\b(adresse|address|passeport|passport|localisation|j\W*habite|rue|avenue|boulevard|impasse|street|road|my\W*location)\b"#,
        // Health, intimate content, minors and confidential work.
        #"\b(hopital|hospital|medecin|docteur|doctor|ordonnance|sante|diagnosti\w*|medical\w*|maladie|traitement|therapie|enceinte|grossesse|pregnan\w*|cancer|vih|suicid\w*)\b"#,
        #"\b(intime\w*|sex\w*|nudes?|mineur\w*|enfants?|mon fils|ma fille|mon bebe|[1-9] ans|1[0-7] ans|minors?|children|my (child|son|daughter)|kids?)\b"#,
        #"\b(confidentiel\w*|confidential|secret\w*|nda|interne uniquement|internal only|donnees sensibles|prive\w*|private)\b"#
    ]

    static func allows(_ text: String) -> Bool {
        guard !text.isEmpty, text.utf8.count <= 2048, text.count <= 1000,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !text.unicodeScalars.contains(where: obscuresPreview) else { return false }
        let normalized = text.precomposedStringWithCompatibilityMapping
            .replacingOccurrences(of: #"\p{Cf}|\p{Mn}"#, with: "", options: .regularExpression)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "fr_FR"))
        return !patterns.contains { normalized.range(of: $0, options: .regularExpression) != nil }
    }

    static func allows(draft: String, received: String) -> Bool {
        allows(draft) && (received.isEmpty || (allows(received) && draft.utf8.count + received.utf8.count <= 3200))
    }

    private static func obscuresPreview(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.properties.generalCategory {
        case .control: return scalar != "\n"
        case .format: return scalar != "\u{200D}" // Emoji sequences
        case .privateUse, .unassigned: return true
        default: return false
        }
    }
}
