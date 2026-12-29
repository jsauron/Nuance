import Foundation

enum ReadingCue: String {
    case neutral = "Nuance"
    case reserve = "Intimité"
    case shorten = "Réserve"
    case clarify = "À clarifier"
    case pause = "Pause"

    static func compute(_ draft: String) async -> (ReadingCue, String?) {
        guard !Task.isCancelled else { return (.neutral, nil) }
        return local(draft)
    }
    static func local(_ draft: String) -> (ReadingCue, String?) {
        guard let finding = LocalFinding(draft),
              let hint = finding.hint(for: draft) else { return (.neutral, nil) }
        if let family = finding.family { return (family.indicator.cue, hint) }
        switch finding.kind {
        case .waiting, .monitoring, .privacy, .hesitation, .thought: return (.reserve, hint)
        case .uncertainty, .unfinished, .checking, .approval, .reciprocity: return (.clarify, hint)
        case .explanation, .repeated, .availability: return (.shorten, hint)
        case .escalation, .directAttack: return (.pause, hint)
        case .boundary: return (.neutral, nil)
        }
    }
}

// The fast path and manual review use the same evidence. The family is present
// only when the second pass found a signal the primary rules did not cover.
struct LocalFinding {
    let kind: LocalReview.Kind
    let passage: String
    let family: ReserveFamily?

    init?(_ draft: String) {
        guard draft.count <= 2000 else { return nil }
        if let priority = ExplicitProtection.pressure(draft) {
            kind = priority.family.indicator.kind
            passage = priority.passage
            family = priority.family
        } else if let primary = LocalReview.primaryMatch(draft) {
            (kind, passage) = primary
            family = nil
        } else if let extra = ReserveSignal.detect(draft) {
            kind = extra.family.indicator.kind
            passage = extra.passage
            family = extra.family
        } else {
            return nil
        }
    }

    func hint(for draft: String) -> String? {
        guard ExplicitProtection.limit(draft) == nil else { return nil }
        return family?.indicator.hint ?? LocalReview.hint(draft, kind: kind)
    }
}

extension ReserveFamily {
    // The legacy kind routes existing context rules. The cue is not a score.
    private typealias Guidance = (kind: LocalReview.Kind, cue: ReadingCue, hint: String, tip: String)
    private static let guidanceByFamily: [Self: Guidance] = [
        .d01: (.hesitation, .reserve, "Jusqu’où veux-tu te confier ?",
               "Tu hésites à dire à quel point ça te touche. Quelle part as-tu envie de partager maintenant ?"),
        .d02: (.privacy, .reserve, "Envie de partager ces détails pratiques ?",
               "Ces précisions concernent un lieu privé ou tes habitudes. Lesquelles sont utiles ici ?"),
        .d03: (.monitoring, .reserve, "Envie de préciser à quel point tu y penses ?",
               "Veux-tu aussi dire à quelle fréquence tu y penses ou ce que tu as vérifié ?"),
        .d04: (.privacy, .reserve, "Veux-tu parler de ton apparence ici ?",
               "Tu peux dire ce qui te met mal à l’aise. À toi de choisir si tu veux préciser ta crainte du regard de l’autre."),
        .d05: (.reciprocity, .shorten, "Quel compliment compte le plus ?",
               "Quel compliment traduit le mieux ce que tu as apprécié dans cette rencontre ?"),
        .d06: (.availability, .shorten, "Tes plans comptent aussi.",
               "Quel créneau t’arrange sans déplacer tes engagements ?"),
        .d07: (.waiting, .reserve, "Envie de raconter toute la préparation ?",
               "Le temps passé à préparer ta réponse fait-il partie de ce que tu veux dire ?"),
        .d08: (.thought, .reserve, "Envie de parler d’avenir dès maintenant ?",
               "Tu te projettes déjà loin. Veux-tu en parler maintenant ou dire ce qui te plaît aujourd’hui ?"),
        .d09: (.checking, .clarify, "Quelle réponse te manque encore ?",
               "Tu demandes une autre confirmation. Quelle question reste ouverte pour toi ?"),
        .d10: (.approval, .clarify, "Quel choix te convient à toi ?",
               "Tu envisages de changer tes projets pour plaire. Qu’est-ce que tu choisirais pour toi ?"),
        .d11: (.explanation, .shorten, "Quelle explication suffit ici ?",
               "Tu proposes des preuves personnelles. Quelle précision suffit pour expliquer la situation ?"),
        .d12: (.escalation, .pause, "Une pause avant d’agir ?",
               "Attendre · Veux-tu prendre un moment avant de partager ces éléments ?"),
        .d13: (.directAttack, .pause, "Quel fait ou quelle limite veux-tu exprimer ?",
               "Attendre · Quelle limite veux-tu poser ou quel fait veux-tu nommer sans attaquer la personne ?"),
        .d14: (.repeated, .pause, "Y a-t-il du neuf à ajouter ?",
               "Attendre · Tu reviens sur une demande. Qu’est-ce qui justifie de la répéter ?"),
        .d15: (.explanation, .shorten, "Tu peux reconnaître l’erreur sans te juger.",
               "Tu peux reconnaître le problème et garder pour toi le jugement que tu portes sur ta valeur."),
        .d16: (.hesitation, .pause, "Est-ce toujours ton choix ?",
               "Attendre · Qu’as-tu envie de choisir aujourd’hui, sans pression ?"),
    ]

    var indicator: (kind: LocalReview.Kind, cue: ReadingCue, hint: String) {
        guard let item = Self.guidanceByFamily[self] else { return (.boundary, .neutral, "") }
        return (item.kind, item.cue, item.hint)
    }

    func guidance(passage: String, invited: Bool) -> Advice? {
        if invited, indicator.cue != .pause, self != .d02 { return nil }
        guard let tip = Self.guidanceByFamily[self]?.tip else { return nil }
        return Advice(exposure: "Indéterminée", signal: "« \(passage.prefix(90)) »",
                      counsel: tip, rewrite: "", source: "Règles locales · sans IA")
    }

    func contextualAdvice(_ advice: Advice, options: ReviewContext) -> Advice {
        let tip: String
        switch (options.intention, self) {
        case (.feeling, .d01), (.feeling, .d03), (.feeling, .d04), (.feeling, .d05), (.feeling, .d08):
            tip = "Conserver · Garde ce que tu as choisi de dire de ton ressenti."
        case (.boundary, .d06), (.boundary, .d10), (.boundary, .d11):
            tip = "Quelle limite veux-tu poser, même si l’autre personne préférerait autre chose ?"
        case (.unspecified, .d06) where options.relationship == .work:
            tip = "Quel créneau peux-tu proposer sans renoncer à un engagement déjà prévu ?"
        case (.unspecified, .d08) where options.relationship == .new:
            tip = "Tu as indiqué un début de relation. Jusqu’où veux-tu te projeter dans ce message ?"
        default: return advice
        }
        return Advice(exposure: advice.exposure, signal: advice.signal, counsel: tip, rewrite: "", source: advice.source)
    }

    var revisionTip: String {
        switch self {
        case .d02: "Tu peux préciser l’horaire et garder le motif médical pour toi."
        case .d03: "Ta question suffit si tu préfères garder pour toi le temps passé à y penser."
        case .d04: "Tu peux dire ce qui te convient sans te dévaloriser."
        case .d05: "Un moment que tu as aimé peut suffire à dire ton enthousiasme."
        case .d06: "Tu peux demander un créneau avant de proposer de déplacer tes plans."
        case .d07: "Tu peux remercier directement et garder la préparation de ce message pour toi."
        case .d08: "Tu peux exprimer ton envie de vous revoir et garder la suite ouverte."
        case .d10: "Tu peux dire ta préférence sans anticiper le jugement de l’autre."
        case .d11: "Tu peux commencer par l’information utile."
        case .d13: "Attendre · Tu peux garder ce qui compte pour toi et enlever l’attaque."
        case .d15: "Tu peux parler de ton travail sans te dévaloriser."
        default: indicator.hint
        }
    }
}

extension LocalReview {
    static func match(_ draft: String) -> (Kind, String)? {
        LocalFinding(draft).map { ($0.kind, $0.passage) }
    }
}
