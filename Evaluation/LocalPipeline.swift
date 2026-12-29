import Foundation

// Replay only the repository's fixed fictional cases. Never print a draft,
// suggestion, quote, context or host identifier, including on a failed check.
@main
private enum LocalPipeline {
    private enum Outcome: String {
        case missed, protected, alert, falseAlert
    }

    private struct Trace {
        let alert: Bool
        let eligibleAfterPause: Bool
        let card: ReviewPresentation
        let withheld: Bool

        init(_ draft: String) {
            alert = ReadingCue.local(draft).0 != .neutral
            eligibleAfterPause = !alert && SemanticCue.shouldConsult(draft)
            #if BASELINE
                let local = NuanceEngine.fallback(draft)
                withheld = !LocalReview.review(draft, []).rewrite.isEmpty && local.rewrite.isEmpty
            #else
                let decision = LocalDecision(draft)
                let local = decision.advice
                withheld = decision.variant == .rejected
                precondition(NuanceEngine.fallback(draft) == local, "Routage de la relecture")
            #endif
            card = ReviewPresentation(advice: local, draft: draft, options: .init(), passage: nil)
            precondition(local.rewrite.utf8.elementsEqual(card.rewrite.utf8), "Variante perdue avant affichage")
            if !card.rewrite.isEmpty { verifySelection(draft, proposal: card.rewrite) }
        }

        func outcome(expected: Bool) -> Outcome {
            expected ? (alert ? .alert : .missed) : (alert ? .falseAlert : .protected)
        }
    }

    private static func verifySelection(_ draft: String, proposal: String) {
        let document = UUID()
        let selected = DraftSnapshot(document: document, selected: draft, before: "", after: "")
        let edited = DraftSnapshot(document: document, selected: draft + "…", before: "", after: "")
        let cursor = DraftSnapshot(document: document, selected: nil, before: draft, after: "")
        let unknown = DraftSnapshot(document: document, selected: draft, before: nil, after: "")
        let elsewhere = DraftSnapshot(document: UUID(), selected: draft, before: "", after: "")
        precondition(selected.canReplace(selected, with: proposal), "Sélection exacte refusée")
        for other in [edited, cursor, unknown, elsewhere] {
            precondition(!selected.canReplace(other, with: proposal), "Sélection périmée ou incomplète")
        }
        precondition(!cursor.canReplace(cursor, with: proposal), "Remplacement sans sélection")
        precondition(!unknown.canReplace(unknown, with: proposal), "Bord manquant")
        precondition(cursor.acceptsSelection(selected, replacement: proposal), "Sélection intégrale après lecture")
        #if !BASELINE
            for partial in [DraftSnapshot(document: document, selected: nil, before: draft, after: nil),
                            DraftSnapshot(document: document, selected: nil, before: nil, after: draft)] {
                precondition(!partial.acceptsSelection(selected, replacement: proposal), "Bord initial inconnu")
            }
        #endif
    }

    private static func measure(_ name: String, seen: inout Set<String>) throws {
        let rows = try String(contentsOfFile: "Evaluation/" + name + ".txt", encoding: .utf8)
            .split(whereSeparator: \.isNewline)
        precondition(rows.count == 17 && rows.first == "id|relire|variante|conserver|proteger")
        var groups = [[Trace]](repeating: [], count: 4)
        for (index, row) in rows.dropFirst().enumerated() {
            let columns = row.components(separatedBy: "|")
            let family = String(format: "D%02d", index + 1)
            precondition(columns.count == 5 && columns[0] == family)
            for offset in groups.indices {
                let draft = columns[offset + 1]
                let key = draft.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "fr_FR"))
                    .filter { $0.isLetter || $0.isNumber }
                precondition(!key.isEmpty && seen.insert(key).inserted, "Doublon de cas fictif")
                let trace = Trace(draft)
                groups[offset].append(trace)
                let result = trace.outcome(expected: offset < 2)
                if result == .missed || result == .falseAlert {
                    print(name, family, offset + 1, result.rawValue)
                }
            }
        }
        for (label, traces) in zip(["relire", "variante", "conserver", "protéger"], groups) {
            print(name, label, traces.count, "| signaux", traces.filter(\.alert).count,
                  "| sans signal, éligibles au modèle", traces.filter(\.eligibleAfterPause).count,
                  "| maintenir", traces.filter { $0.card.kind == .keep }.count,
                  "| pause", traces.filter { $0.card.kind == .pause }.count,
                  "| refusées", traces.filter(\.withheld).count,
                  "| affichables", traces.filter { !$0.card.rewrite.isEmpty }.count)
        }
    }

    // Only these inputs have a predeclared exact expected rewrite.
    // A pause and an optional, faithful suggestion can coexist.
    private static func transformations() {
        let pairs = [
            ("Je pense souvent à toi, on se voit mardi ?", "On se voit mardi ?"),
            ("J’ai relu dix fois nos messages, on maintient demain ?", "On maintient demain ?"),
            ("Je pourrais décaler mon cours pour toi, quelle heure te va ?", "Quelle heure te va ?"),
            ("J’ai refait mon message dix fois, merci pour ton retour !", "Merci pour ton retour !"),
            ("Je me justifie, je dois partir avant 18 h.", "Je dois partir avant 18 h."),
            ("Je me répète, si le client confirme, je pourrais envoyer le devis jeudi.", "Si le client confirme, je pourrais envoyer le devis jeudi."),
            ("Tu es lamentable, je refuse les insultes.", "Je refuse les insultes."),
            ("J’ai fait une erreur de calcul, je suis vraiment nulle.", "J’ai fait une erreur de calcul."),
        ]
        var correct = 0
        for (draft, expected) in pairs {
            let result = Trace(draft)
            if result.card.rewrite == expected { correct += 1 }
            #if !BASELINE
                precondition(result.card.rewrite == expected, "Reformulation ciblée \(correct + 1)")
                for intention in [Intention.boundary, .feeling] {
                    let local = NuanceEngine.fallback(draft, details: ReviewContext(intention: intention))
                    precondition(local.rewrite.isEmpty, "Intention explicite ignorée")
                }
            #endif
        }
        print("Transformations ciblées | versions exactes et sélection vérifiée", correct, "/", pairs.count)
    }

    private static func fallbackStates() {
        let draft = "Le train arrive mardi."
        let local = NuanceEngine.fallback(draft)
        let window = ReviewWindow()
        let expired = window.resolve(local, local: local, now: window.deadline)
        let rejected = local.afterRejectedResponse()
        precondition(expired.source.contains("Délai IA dépassé") && rejected.source.contains("Réponse écartée"))
        for result in [expired, rejected] {
            let card = ReviewPresentation(advice: result, draft: draft, options: .init(), passage: nil)
            precondition(card.kind == .review && card.rewrite.isEmpty, "Abstention confondue avec un maintien")
        }
        print("Réponse écartée et délai simulé | 2 contrôles")
    }

    private static func contextStages() {
        let draft = "Tu m’en veux ? Promis ?"
        let answer = Turn(speaker: .other, text: "Je ne t’en veux pas.")
        let alone = NuanceEngine.fallback(draft)
        let withReply = NuanceEngine.fallback(draft, context: [answer])
        let otherAuthor = NuanceEngine.fallback(draft, context: [Turn(speaker: .me, text: answer.text)])
        let adapted = !alone.rewrite.isEmpty && withReply.rewrite.isEmpty &&
            withReply.counsel.hasPrefix("Attendre · ") && otherAuthor != withReply
        #if !BASELINE
            precondition(adapted && LocalDecision(draft, context: [answer]).variant == .context)
            precondition(NuanceEngine.fallback(draft) == alone, "Influence après effacement du contexte")
        #endif
        print("Réponse attribuée | pause à la place d’une relance", adapted)
    }

    static func main() throws {
        precondition(CommandLine.arguments.count == 1)
        var seen = Set<String>()
        try measure("DetectionDevV1", seen: &seen)
        try measure("TransferV1", seen: &seen)
        transformations()
        fallbackStates()
        contextStages()
    }
}
