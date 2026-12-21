import Foundation

// Only synthetic inputs. Report elapsed time and routing, never draft or generated content.
@main struct Latency {
    static func main() async {
        let cases = [
            "Je voudrais que tu me dises quand on pourra discuter.",
            "Je me demande si je dois t’expliquer encore ce qui s’est passé.",
            "Ça me pèse, je suis dans le flou.",
            "Je voulais juste te dire que je ne pourrai pas venir ce soir.",
            "Tu es sûre que ça va entre nous ? Promis ?",
            "Je tourne en rond depuis notre discussion, je ne trouve plus mes mots.",
            "Je me demande parfois si mes messages prennent trop de place.",
            "Je pensais que ça irait mais je me pose encore des questions."
        ]
        let clock = ContinuousClock()
        for (i, message) in cases.enumerated() {
            let cue = clock.now
            let local = await ReadingCue.compute(message)
            let review = clock.now
            let fallback = NuanceEngine.fallback(message)
            print(i, "cue", cue.duration(to: review), local.0.rawValue, "local", review.duration(to: clock.now), !fallback.rewrite.isEmpty)
            if SemanticCue.shouldConsult(message) {
                let t = clock.now
                let result = await NuanceEngine.semanticCue(message)
                print(i, "semantic", t.duration(to: clock.now), result?.rawValue ?? "unavailable")
            }
            let t = clock.now
            let final = await NuanceEngine.analyze(message, context: [])
            print(i, "review", t.duration(to: clock.now), final.source, !final.rewrite.isEmpty)
        }
    }
}
