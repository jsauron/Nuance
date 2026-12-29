import Foundation

// One ephemeral decision per manual review. No history, document identifier,
// model session or stored draft is needed to explain a withheld suggestion.
struct LocalDecision {
    enum Variant {
        case none, context, rejected, proposed
    }

    let advice: Advice
    let variant: Variant

    init(_ draft: String, context: [Turn] = [], details: ReviewContext = .init()) {
        guard !draft.isEmpty, draft.count <= 2000 else {
            advice = LocalReview.review(draft, [])
            variant = .none
            return
        }
        if ReviewGuard.requestsHelp(draft) {
            advice = Advice(exposure: "Indéterminée", signal: "Demande d’aide",
                            counsel: "Conserver · Garde ta demande d’aide et son urgence si tu l’as précisée.",
                            rewrite: "", source: "Règles locales · sans IA")
            variant = .none
            return
        }

        if let pressure = ExplicitProtection.pressure(draft),
           let question = pressure.family.guidance(passage: pressure.passage, invited: false) {
            advice = question
            variant = .none
            return
        }
        if ExplicitProtection.ambiguousChoice(draft) {
            advice = Advice(exposure: "Indéterminée", signal: "Sens à préciser",
                            counsel: "« Plus » peut se comprendre dans deux sens. Veux-tu dire davantage ou plus du tout ?",
                            rewrite: "", source: "Règles locales · sans IA")
            variant = .none
            return
        }
        let base = ExplicitProtection.limit(draft) ?? LocalReview.review(draft, context)
        let adapted = details.contextualize(base, draft: draft, turns: context)
        let focus = context.isEmpty ? SituationFocus.review(adapted, draft: draft, details: details) : nil
        let local = focus ?? adapted
        if let option = Self.reserveOption(draft, local: local, details: details, context: context) {
            advice = option
            variant = .proposed
        } else if local.rewrite.isEmpty {
            advice = local
            variant = Self.suppressed(base, local, focus: focus)
        } else if !local.counsel.hasPrefix("Conserver · "),
                  ReviewGuard.permitsProposal(local.rewrite, draft: draft, details: details, turns: context) {
            advice = local
            variant = .proposed
        } else {
            advice = Advice(exposure: local.exposure, signal: local.signal, counsel: local.counsel,
                            rewrite: "", source: local.source)
            variant = .rejected
        }
    }

    private static func suppressed(_ base: Advice, _ decision: Advice, focus: Advice?) -> Variant {
        if focus != nil || ConversationEvidence.handles(decision) || !base.rewrite.isEmpty { return .context }
        return .none
    }

    // A self-contained clause can stand alone only in these closed, verified
    // pairs. The boundary itself survives even when the insult is removed.
    private static func reserveOption(_ draft: String, local: Advice, details: ReviewContext, context: [Turn]) -> Advice? {
        guard local.rewrite.isEmpty, context.isEmpty, details.allowsReserve,
              let option = ReserveRewrite.suggestion(draft),
              ReviewGuard.permitsProposal(option.text, draft: draft, details: details, turns: context) else { return nil }
        let preserve = option.family == .d13 && ExplicitProtection.limit(draft) != nil
        return Advice(exposure: local.exposure, signal: "Version plus réservée",
                      counsel: preserve ? "Ta limite reste explicite. Tu peux enlever l’attaque." : option.family.revisionTip,
                      rewrite: option.text, source: local.source)
    }
}

// Keep safety decisions ahead of secondary signals such as a repeated question.
enum ExplicitProtection {
    static func pressure(_ draft: String) -> ReserveSignal? {
        guard draft.utf8.count <= 4800, (8 ... 600).contains(draft.count) else { return nil }
        let lower = draft.lowercased()
        guard ["insist", "pression", "avoir la paix", "que tu", "demander", "dispute"].contains(where: lower.contains),
              let signal = ReserveSignal.detect(draft, pressureOnly: true), signal.family == .d16 else { return nil }
        return signal
    }

    static func ambiguousChoice(_ draft: String) -> Bool {
        guard draft.count <= 2000, draft.lowercased().contains("plus") else { return false }
        let words = " " + LocalReview.words(draft).joined(separator: " ") + " "
        return words.contains(" je veux plus te voir ") && DraftAttribution.authoredParts(draft) == nil
    }

    private static let boundary = try? NSRegularExpression(pattern:
        #"\b(?:je refuse|ne me contacte plus|je (?:(?:ne )?veux pas|ne veux plus) (?:te voir|en parler|continuer|que tu me touches)|"# +
            #"je reste sur ma decision|j[’' ]?ai decide de (?:dire non|refuser)|(?:demande|redemande) de (?:partir|sortir) de chez moi|"# +
            #"j[’' ]?ai besoin de temps|arrete de m[’' ]?appeler|"# +
            #"je prefere arreter la|je ne consens pas|laisse[- ]moi tranquille|de me laisser tranquille|de ne (?:plus|pas) me (?:toucher|contacter))\b"#)

    static func limit(_ draft: String) -> Advice? {
        guard draft.count <= 2000, let boundary else { return nil }
        let text = draft.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "fr_FR"))
        guard boundary.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil,
              !text.contains("si je refuse"), !text.contains("si je ne veux"),
              !ReceivedPrompt.ambiguous(text), !text.contains(":"),
              DraftAttribution.authoredParts(draft) == nil else { return nil }
        return Advice(exposure: "Indéterminée", signal: "Limite explicite",
                      counsel: "Conserver · Garde les mots qui posent ta limite.",
                      rewrite: "", source: "Règles locales · sans IA")
    }
}
