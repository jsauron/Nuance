import Foundation

@main struct Checks {
    static func main() async {
        var count = 0
        func check(_ condition: Bool, _ label: String) {
            precondition(condition, label)
            count += 1
        }
        var c = ContextBuffer()
        c.importLabeled("Moi: a\nAutre: b\nMoi: c\nAutre: d\nMoi: e\nAutre: f\nMoi: g\nAutre: tu peux m’expliquer ?\ninconnu: non")
        check(c.turns.map(\.text) == ["c","d","e","f","g","tu peux m’expliquer ?"], "ordre")
        check(c.summary == "3 Moi · 3 Autre", "compteur")
        let turns = c.consume()
        check(c.turns.isEmpty, "usage unique")
        c.add("bonjour", as: .me)
        c.clear()
        check(c.turns.isEmpty, "reset")
        c.add(String(repeating:"a", count:1001), as:.me)
        check(c.turns.isEmpty, "pas de coupure")
        let example = "J'ai peur que tu aies une mauvaise image de moi, je voulais juste t'expliquer encore..."
        check(AuraEngine.cue(example) != nil, "alerte")
        check(!AuraEngine.fallback(example).rewrite.isEmpty, "reformulation")
        for text in ["À demain à 10 h", "Tu me manques ❤️", "Je préfère ne pas venir", "J’ai besoin de temps", "Merci, à demain !"] {
            check(AuraEngine.cue(text) == nil && AuraEngine.fallback(text).rewrite.isEmpty, "conserver")
        }
        check(AuraEngine.fallback("Je voulais juste t’expliquer", context: turns).counsel.hasPrefix("Conserver"), "invitation")
        check(AuraEngine.fallback("Je voulais juste t’expliquer").counsel.hasPrefix("Reformuler"), "justification")
        check(AuraEngine.fallback("Réponds-moi tout de suite !").counsel.hasPrefix("Attendre"), "impulsion")
        check(AuraEngine.fallback("Voici mon diagnostic").exposure == "Élevée", "intimité")
        check(AuraEngine.fallback("Je suis en route. Je suis en route.").rewrite == "Je suis en route.", "répétition")
        check(AuraEngine.fallback("Je ne veux pas venir").signal.contains("Limite"), "limite")
        let id = UUID()
        func snap(_ selection: String? = "é👩🏽‍💻", _ before: String? = "a", _ after: String? = "b", _ doc: UUID? = nil) -> DraftSnapshot {
            DraftSnapshot(document:doc ?? id, selected:selection, before:before, after:after)
        }
        let original = snap()
        check(original.canReplace(snap(), with:"ok"), "accord")
        for changed in [snap(nil), snap("e\u{301}👩🏽‍💻"), snap("x"), snap("é👩🏽‍💻", "c"), snap("é👩🏽‍💻","a","c"), snap("é👩🏽‍💻","a","b",UUID())] {
            check(!original.canReplace(changed, with:"ok"), "obsolète")
        }
        let long = String(repeating:"💬", count:2001)
        for invalid in [snap(long), snap(nil), snap(" "), snap("a",nil), snap("a","",nil)] {
            check(!invalid.canReplace(invalid, with:"ok"), "incomplet")
        }
        check(!original.canReplace(original, with:"ok\n"), "retour")
        check(snap(nil).draft == "ab", "curseur")
        check(AuraEngine.fallback(long).signal == "Extrait nécessaire", "longueur")
        #if RULES_ONLY
        let result = await AuraEngine.analyze(example, context: [])
        check(result == AuraEngine.fallback(example), "hors ligne")
        #endif
        print("\(count) contrôles réussis")
    }
}
