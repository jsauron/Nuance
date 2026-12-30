import Foundation

// This target deliberately has no dependency on the keyboard, engine or persistence.
@main
enum CheckContracts {
    static func main() {
        let field = UUID()
        let original = DraftSnapshot(document: field, selected: "café", before: "👋 ", after: " !")
        for document in [field, UUID()] {
            for selected: String? in ["café", "cafe\u{301}", nil, ""] {
                for before: String? in ["👋 ", "👋", nil] {
                    for after: String? in [" !", "!", nil] {
                        let current = DraftSnapshot(document: document, selected: selected, before: before, after: after)
                        let expected = document == field && selected?.utf8.count == 5 && before == "👋 " && after == " !"
                        precondition(original.canReplace(current, with: "thé") == expected)
                    }
                }
            }
        }
        var context = ContextBuffer()
        for n in 1...4 {
            context.add("A\(n)", as: .me)
            context.add("B\(n)", as: .other)
        }
        let turns = context.consume()
        precondition(turns.map(\.text) == ["A2", "B2", "A3", "B3", "A4", "B4"])
        precondition(turns.map(\.speaker) == [.me, .other, .me, .other, .me, .other])
        precondition(context.turns.isEmpty && context.consume().isEmpty)
        let advice = Advice(exposure: "", signal: "", explanation: "", rewrite: "Merci", origin: .apple)
        let fallback = advice.withReason("Essai")
        precondition(fallback.rewrite == advice.rewrite && fallback.source.hasPrefix("Règles locales"))
        precondition(fallback.action == .review && fallback.origin == .fallback("Essai"))
        let keep = Advice(exposure: "", signal: "Texte libre", explanation: "Autre libellé", rewrite: "", action: .keep)
        precondition(keep.afterRejectedResponse().action == .keep)
        let neutral = Advice(exposure: "", signal: "Sans alerte", explanation: "Autre libellé",
                             rewrite: "", action: .keep, topic: .noSignal)
        precondition(neutral.afterRejectedResponse().action == .review)
        precondition(neutral.withReason("IA locale · Apple").origin.isLocal)
        print("Contrats isolés · 72 états de sélection, ordre et effacement du contexte, source locale")
    }
}
