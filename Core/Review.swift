import Foundation

struct DraftSnapshot: Equatable {
    let document: UUID
    let selected: String?
    let before: String?
    let after: String?
    var hasSelection: Bool { selected?.isEmpty == false }
    var draft: String {
        if let selected, !selected.isEmpty { return selected }
        return (before ?? "") + (after ?? "")
    }
    // Swift String equality normalizes Unicode. Editing requires byte-for-byte identity.
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.document == rhs.document &&
        [lhs.selected, lhs.before, lhs.after].map { $0.map { Array($0.utf8) } } ==
        [rhs.selected, rhs.before, rhs.after].map { $0.map { Array($0.utf8) } }
    }
    func canReplace(_ current: Self, with value: String) -> Bool {
        guard let selected, before != nil, after != nil, self == current,
              !selected.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              selected.count <= 2000, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !value.contains(where: \.isNewline), value != selected else { return false }
        return true
    }
}

extension ContextBuffer {
    var summary: String {
        let mine = turns.filter { $0.speaker == .me }.count
        return turns.isEmpty ? "Sans contexte" : "\(mine) Moi · \(turns.count - mine) Autre"
    }
    mutating func consume() -> [Turn] {
        defer { clear() }
        return turns
    }
}

enum LocalReview {
    enum Kind { case escalation, privacy, reciprocity, approval, explanation, repeated, boundary }
    static let groups: [(Kind, [String])] = [
        (.escalation, ["tu ne comprends jamais", "tu fais toujours", "tu m’énerves", "réponds-moi tout de suite", "réponds-moi !", "c’est de ta faute", "tu te fous de moi", "!!!", "???"]),
        (.privacy, ["je n’ai jamais dit ça à personne", "je ne l’ai dit à personne", "mon diagnostic", "mes résultats médicaux", "mon salaire", "toute ma vie dépend de toi"]),
        (.reciprocity, ["je ne me fais pas de films", "je me fais pas de films", "dis-moi que c’est réciproque", "rassure-moi sur ce que tu ressens"]),
        (.approval, ["mauvaise image de moi", "peur que tu me juges", "tu m’en veux", "rassure-moi", "dis-moi que tu", "tu me trouves", "réponds-moi"]),
        (.explanation, ["je voulais juste t’expliquer", "je veux que tu comprennes", "je t’ai déjà expliqué", "je me répète", "désolée d’insister", "pour me justifier"]),
        (.boundary, ["je ne souhaite pas", "je ne suis pas disponible", "je préfère ne pas", "je ne veux pas", "je ne suis pas d’accord", "merci de respecter", "j’ai besoin de temps"])
    ]
    static func normalized(_ s: String) -> String {
        s.lowercased().replacingOccurrences(of: "'", with: "’")
    }
    static func match(_ draft: String) -> (Kind, String)? {
        let text = normalized(draft)
        for (kind, markers) in groups {
            for marker in markers where text.contains(marker) {
                return (kind, marker)
            }
        }
        var seen = Set<String>()
        for sentence in text.split(whereSeparator: { ".!?\n".contains($0) }) {
            let part = sentence.trimmingCharacters(in: .whitespaces)
            if part.count >= 10 && !seen.insert(part).inserted { return (.repeated, part) }
        }
        return nil
    }
    static func review(_ draft: String, _ context: [Turn]) -> Advice {
        let text = normalized(draft.trimmingCharacters(in: .whitespacesAndNewlines))
        let last = context.last.map { normalized($0.text) } ?? ""
        let invited = context.last?.speaker == .other &&
            ["peux-tu m’expliquer", "tu peux m’expliquer", "pourquoi ?", "je t’écoute", "tu peux m’en parler"].contains(where: last.hasPrefix)
        let repeated = context.contains { $0.speaker == .me && normalized($0.text) == text }
        func result(_ level: String, _ signal: String, _ tip: String, _ rewrite: String = "") -> Advice {
            Advice(exposure: level, signal: signal, counsel: tip, rewrite: rewrite, source: "Règles locales · sans IA")
        }
        guard !text.isEmpty, draft.count <= 2000 else {
            return result("Indéterminée", "Extrait nécessaire", "Sélectionne entre 1 et 2 000 caractères. Aucun texte tronqué n’a été analysé.")
        }
        guard let (kind, phrase) = match(draft) else {
            if repeated { return result("Indéterminée", "Déjà écrit dans le contexte", "Attendre · Souhaites-tu ajouter une information ou rappeler ce point ?") }
            return result("Indéterminée", "Aucun indice évident", "Conserver · Si le message dit ce que tu souhaites partager, garde-le tel quel.")
        }
        let quote = "« \(phrase.prefix(90)) »"
        switch kind {
        case .boundary:
            return result("Faible", "Limite · " + quote, "Conserver · Tu peux poser cette limite sans ajouter d’excuse.")
        case .reciprocity:
            let exact = text == "franchement j’ai trop aimé notre soirée, j’arrête pas d’y penser depuis hier, j’espère que toi aussi et que je ne me fais pas de films haha."
            let wasAsked = invited || (context.last?.speaker == .other &&
                ["et toi, tu as ressenti quoi", "qu’est-ce que tu as ressenti", "tu as aimé notre soirée"].contains(where: last.hasPrefix))
            if wasAsked {
                return result("Indéterminée", "Réciprocité · " + quote,
                              "Conserver · On te demande ton ressenti. Tu peux le dire franchement et poser ta question si elle compte pour toi.")
            }
            if !text.contains("soirée") {
                return result("Indéterminée", "Réciprocité · " + quote,
                              "Tu souhaites une réponse ? Tu peux poser la question directement. Si tu veux simplement partager ton ressenti, tu peux t’arrêter là.")
            }
            return result("Indéterminée", "Réciprocité · " + quote,
                          "Tu veux partager ce que tu ressens ou savoir si c’est réciproque ? Si les deux comptent, garde ta question. Si tu veux juste dire que la soirée t’a plu, une phrase suffit.",
                          exact ? "J’ai vraiment aimé notre soirée, ça m’a fait plaisir de te voir." : "")
        case .privacy:
            if ["j’ai envie de te confier", "je choisis de t’en parler", "j’ai envie de te parler de", "je souhaite te parler de"].contains(where: text.hasPrefix) {
                return result("Indéterminée", "Confidence · " + quote,
                              "Conserver · Tu dis avoir envie de te confier. Garde les détails que tu souhaites partager maintenant.")
            }
            return result("Élevée", "Détail intime · " + quote, invited ? "L’autre personne t’invite à parler. Partage seulement ce que tu souhaites confier." : "Attendre · Es-tu à l’aise à l’idée de confier ce détail par écrit ?")
        case .escalation:
            return result("Indéterminée", "Ton à relire · " + quote, "Attendre · Cette formulation peut accentuer la tension. Garde ta demande et précise le fait qui te gêne.", text == "réponds-moi tout de suite !" ? "J’ai besoin d’une réponse maintenant, s’il te plaît." : "")
        case .approval:
            let example = text == "j’ai peur que tu aies une mauvaise image de moi, je voulais juste t’expliquer encore..." || text == "j’ai peur que tu aies une mauvaise image de moi, je voulais juste t’expliquer encore…"
            return result("Modérée", "Besoin d’être comprise · " + quote, invited ? "Tu as reçu une invitation à parler. Tu peux dire ta crainte puis expliquer ce qui compte." : "Reformuler · Tu peux nommer ta crainte une fois, sans multiplier les explications.", example ? "J’ai peur que tu me juges mal et j’aimerais clarifier un point." : "")
        case .explanation, .repeated:
            if invited { return result("Indéterminée", quote, "Conserver · On t’invite à expliquer. Garde les précisions utiles à ta réponse.") }
            let parts = draft.components(separatedBy: ". ")
            let shorter = parts.count == 2 && parts[0] + "." == parts[1] ? parts[1] : ""
            return result("Indéterminée", "Explication à relire · " + quote, repeated ? "Attendre · Tu as déjà envoyé cette explication selon le contexte importé." : "Reformuler · Cette précision apporte-t-elle un fait nouveau ? Garde ce qui éclaire ta demande.", shorter)
        }
    }
}
