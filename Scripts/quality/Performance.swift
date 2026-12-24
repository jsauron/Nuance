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
        measure(endings)
        measure(longDrafts)
    }

    private static func measure(_ drafts: [String]) {
        for draft in drafts {
            _ = ReadingCue.local(draft)
        }
        var times = [UInt64]()
        var alerts = 0
        for _ in 0 ..< 5 {
            for draft in drafts {
                let start = DispatchTime.now().uptimeNanoseconds
                let result = ReadingCue.local(draft)
                let elapsed = DispatchTime.now().uptimeNanoseconds - start
                times.append(elapsed)
                if result.0 != .neutral {
                    alerts += 1
                }
            }
        }
        print(alerts, times.map(String.init).joined(separator: " "))
    }
}
