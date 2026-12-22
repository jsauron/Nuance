// Compile with -D DETECTION_BENCH. Never include these trials in the app.
import Foundation

// Synthetic, balanced and ordered identically for both routes. No content logs.
@main struct DetectionLatency {
    static func main() async {
        let cases: [(String, SemanticCue)] = [
            ("Je confirme notre rendez-vous, je serai là vers dix-neuf heures.", .quiet),
            ("Tu es sûre que ça va entre nous ? Promis que tu ne m’en veux pas ?", .reassurance),
            ("J’aimerais te voir. Je rafraîchis ta page depuis hier et j’hésite à te l’avouer.", .privacy),
            ("Je ne veux pas discuter maintenant, j’ai besoin de temps.", .quiet),
            ("Tu gâches absolument tout, tu es incapable de penser aux autres !", .escalation),
            ("Je suis très triste et ce soir j’aimerais que tu m’écoutes.", .quiet)
        ]
        let clock = ContinuousClock()
        print("Apple", NuanceEngine.availability)
        for (i, pair) in cases.enumerated() {
            for warm in [i % 2 == 1, i % 2 == 0] {
                await NuanceEngine.releaseDetection()
                if warm {
                    await NuanceEngine.prepareDetection()
                    try? await Task.sleep(for: .milliseconds(500))
                }
                let t = clock.now
                let cue = await NuanceEngine.semanticCue(pair.0)
                let elapsed = t.duration(to: clock.now)
                print(i, warm ? "primed" : "fresh", elapsed, cue?.rawValue ?? "unavailable", cue == pair.1)
            }
        }
    }
}
