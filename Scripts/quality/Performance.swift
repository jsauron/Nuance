import Foundation

// Identical synthetic inputs for both revisions. No host, model or keystroke data.
@main
enum Performance {
    static func main() {
        let endings = [
            "Le départ est prévu à seize heures. 🚉",
            "Tu m’en veux ? Promis ?",
            "Je refuse « tu m’en veux ? ». Mais tu abuses vraiment !",
            "J’ai besoin de ton soutien et je préfère attendre demain.",
            "Tu ne comprends jamais et j’en ai assez.",
        ]
        let prefix = (1 ... 27).map {
            "La salle \($0) est ouverte et les dossiers sont disponibles à l’accueil. "
        }.joined()
        let longDrafts = endings.map { prefix + $0 }
        precondition(endings.allSatisfy { $0.count <= 80 })
        precondition(longDrafts.allSatisfy { (1900 ... 2000).contains($0.count) })
        for drafts in [endings, longDrafts] {
            measure(drafts) { ReadingCue.local($0).0 != .neutral }
            measure(drafts) { draft in
                let local = NuanceEngine.fallback(draft)
                let card = ReviewPresentation(advice: local, draft: draft, options: .init(), passage: nil)
                return !card.rewrite.isEmpty
            }
        }
    }

    private static func measure(_ drafts: [String], operation: (String) -> Bool) {
        for draft in drafts {
            _ = operation(draft)
        }
        var times = [UInt64]()
        var count = 0
        for _ in 0 ..< 5 {
            for draft in drafts {
                let start = DispatchTime.now().uptimeNanoseconds
                let result = operation(draft)
                let elapsed = DispatchTime.now().uptimeNanoseconds - start
                times.append(elapsed)
                if result {
                    count += 1
                }
            }
        }
        print(count, times.map(String.init).joined(separator: " "))
    }
}
