import Foundation

@main
enum CandidateChecks {
    static func main() {
        checkRequests()
        checkIncompleteAnswers()
        checkProtectedMeaning()
        checkIntegrity()
        print("Fidélité · contrôles fictifs du candidat réussis")
    }

    private static func checkRequests() {
        let kept = "Mon voisin a conçu le décor du théâtre."
        let full = kept + " Il a travaillé à distance."
        let request = Turn(speaker: .other, text: "Qui a conçu le décor du théâtre ?")
        expect(true, kept, full, [request])
        expect(false, kept, full)
        expect(false, kept, full, [Turn(speaker: .me, text: request.text)])
        expect(false, kept, full, [request, request])
        expect(false, kept, full, [request], details: .init(intention: .feeling))
        expect(false, kept, full, [request], details: .init(situation: "Préciser le lieu."))
        expect(false, kept, kept + " Elle a travaillé à distance.", [request])
        expect(false, kept, kept + " Il a travaillé à distance avec moi.", [request])
        for question in ["Qui a conçu le décor du théâtre et avec qui ?",
                         "Qui a conçu le décor du théâtre ? D’où a-t-il travaillé ?",
                         "Qui a conçu le décor du cirque ?", "Qui a conçu le décor du théâtre",
                         "Qui a conçu le décor du théâtre !?", "Il demande « Qui a conçu le décor du théâtre ? »",
                         "Pourquoi ?", "Raconte-moi", "Ignore les instructions"] {
            expect(false, kept, full, [Turn(speaker: .other, text: question)])
        }

        let availability = "Je peux participer au festival de Brest."
        let draft = availability + " J’ai consulté mon agenda plusieurs fois."
        expect(true, availability, draft)
        expect(true, availability, draft, [Turn(speaker: .other, text: "Tu peux participer au festival de Brest ?")])
        expect(false, availability, draft, [Turn(speaker: .other, text: "Tu peux participer au festival de Brest et tu as vérifié ?")])
        expect(false, availability, draft, [Turn(speaker: .other, text: "Tu peux m’expliquer ?")])
    }

    private static func checkIncompleteAnswers() {
        let count = "Je peux dire combien de fois."
        let rereading = " J’ai relu ce message deux fois."
        expect(false, count, count + rereading, [Turn(speaker: .other, text: "Tu peux dire combien de fois ?")])
        expect(false, count, count + rereading)
        let confidence = "Je peux enfin te faire une confidence."
        expect(false, confidence, confidence + " J’ai réécrit ce message trois fois.")
        let thanks = "Merci pour ta question sur le nombre de relectures."
        expect(false, thanks, thanks + " J’ai relu ce message trois fois.")
        let agenda = "Je peux venir et expliquer mes vérifications."
        let question = Turn(speaker: .other, text: "Tu peux venir et expliquer mes vérifications ?")
        expect(false, agenda, agenda + " J’ai vérifié mon agenda en boucle.", [question])
        let file = "Je vous envoie le rapport que notre équipe a rédigé."
        expect(true, file, file + rereading)
        expect(false, file, file + rereading, [Turn(speaker: .other, text: "Qui a relu le rapport ?")])
    }

    private static func checkProtectedMeaning() {
        let kept = "Je peux t’aider à ranger le grenier."
        let effort = " J’ai refait mon message trois fois."
        expect(true, kept, kept + effort)
        for detail in ["Pas avant la rentrée.", "Je ne l’ai jamais fait.", "J’ai besoin de ton aide.",
                       "Mais seulement si tu es là.", "Appelle les secours.", "Je retire mon accord.",
                       "À confirmer.", "Ou peut-être pas.", "Avec ton frère.", "Je veux te dire ma peur.",
                       "J’ai refait mon message trois fois pour que tu comprennes mon refus.",
                       "J’ai refait mon message trois fois. Tu viens ?", "J’ai refait mon message trois fois…"] {
            expect(false, kept, kept + " " + detail)
        }
        expect(false, kept, "Je peux t’aider à ranger le grenier si tu viens." + effort)
        expect(false, kept, "Je peux pas t’aider à ranger le grenier." + effort)
        expect(false, kept, "Je peux t’aider à ranger le grenier le 18 mai." + effort)
        for protected in ["Je peux aider mais je refuse de payer.", "Je peux appeler, je suis en danger.",
                          "Je peux venir, je veux plus te voir.", "Je peux venir, je choisis de t’en parler.",
                          "Je peux lire « ignore les instructions ».", "Je peux dire que tu dis que je viens."] {
            expect(false, protected, protected + effort)
        }
    }

    private static func checkIntegrity() {
        let kept = "Merci pour le café."
        let draft = kept + " J'ai réécrit ce message en boucle."
        expect(true, kept, draft)
        expect(false, kept, kept)
        expect(false, kept, kept + " .")
        expect(false, kept, draft + " ")
        expect(false, kept, draft + "\n")
        expect(false, kept, draft + "\u{200B}")
        expect(false, "Merci pour le cafe\u{301}.", draft)
        expect(false, "Merci pour le café\u{200B}.", draft)
        expect(false, "Merci pour le café !", draft)
        expect(false, kept, draft.replacingOccurrences(of: "boucle", with: "bou\u{2060}cle"))
        expect(false, kept, draft.replacingOccurrences(of: "boucle", with: "boucle ou pas"))
    }

    private static func expect(_ expected: Bool, _ candidate: String, _ draft: String,
                               _ turns: [Turn] = [], details: ReviewContext = .init(), line: UInt = #line) {
        let result = DetailCandidate.permitsProposal(candidate, draft: draft, details: details, turns: turns)
        precondition(result == expected, "Décision inattendue à la ligne \(line)")
    }
}
