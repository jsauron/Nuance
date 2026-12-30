import Foundation

@main struct Checks {
    static func main() async {
        var count = await proposalChecks() + routingChecks()
        func check(_ condition: Bool, _ label: String) {
            precondition(condition, label)
            count += 1
        }
        let indirect = [
            "Il m’a dit « Tu m’énerves ».",
            "C’était “tu m’en veux ?” dans le texte.",
            "La réponse est \"tu ne comprends jamais\".",
            "Elle cite « la phrase “tu abuses vraiment” ».",
            "Je ne dis pas que tu m’énerves.",
            "Ne me dis pas que c’est de ta faute.",
            "Arrête de dire que tu ne comprends jamais.",
            "Elle m’a dit que tu abuses vraiment.",
            "> Tu fais toujours pareil\nNon, je refuse.",
            "Je refuse qu’on me dise « tu m’énerves",
            "Tu m’en veux ? » Le début manque.",
            "👋 Je ne veux pas dire que tu m’en veux."
        ]
        for (i, example) in indirect.enumerated() {
            check(ReadingCue.local(example).0 == .neutral, "attribution locale \(i)")
            check(!SemanticCue.shouldConsult(example), "attribution automatique \(i)")
            let advice = await NuanceEngine.analyze(example, context: [])
            check(advice.rewrite.isEmpty && advice.source.contains("sans IA"), "conservation \(i)")
        }
        let mixed = "Je refuse « tu m’en veux ? ». Mais tu abuses vraiment !"
        check(ReadingCue.local(mixed).0 == .pause, "attaque hors citation")
        check(NuanceEngine.fallback(mixed).signal == "« tu abuses vraiment »", "citation ciblée")
        check(NuanceEngine.fallback(mixed).rewrite.isEmpty, "préserver la partie non ciblée")
        check(!SemanticCue.eligible(mixed), "ne pas attribuer une citation au modèle")
        check(SemanticCue.verified("reassurance", evidence: "tu m’en veux", draft: mixed) == nil, "preuve citée rejetée")
        check(ReadingCue.local("Je ne dis pas que tu abuses mais tu m’énerves.").0 == .pause, "contraste après négation")
        check(ReadingCue.local("Tu m’énerves, malgré ton « désolé ».").0 == .pause, "attaque avant citation")
        check(ReadingCue.local("Tu m’énerves !").0 == .pause, "attaque directe")
        check(ReadingCue.local("Tu « peut-être » m’énerves").0 == .neutral, "ne pas joindre des fragments")
        check(ReadingCue.local("Je ne veux pas te voir.").0 == .neutral, "refus autonome")
        check(DraftAttribution.authoredParts("J'ai dit que j’étais d’accord.") == nil, "apostrophes")
        check(DraftAttribution.authoredParts(String(repeating: "a«b»", count: 300))?.isEmpty == true, "fragmentation bornée")
        let evening = "Franchement j’ai trop aimé notre soirée, j’arrête pas d’y penser depuis hier, j’espère que toi aussi et que je ne me fais pas de films haha."
        check(NuanceEngine.cue(evening) != nil, "réciprocité")
        check(NuanceEngine.fallback(evening).rewrite == "J’ai vraiment aimé notre soirée, ça m’a fait plaisir de te voir.", "version brève")
        check(NuanceEngine.fallback(evening + " Tu veux qu’on se revoie ?").rewrite.isEmpty, "question préservée")
        let invitation = Turn(speaker: .other, text: "Tu as aimé notre soirée ?")
        check(NuanceEngine.fallback(evening, context: [invitation]).rewrite.isEmpty, "ressenti sollicité")
        check(NuanceEngine.cue("J’ai adoré notre soirée, j’ai envie de te revoir !") == nil, "enthousiasme")
        check(NuanceEngine.fallback("J’ai envie de te parler de mon diagnostic.").counsel.hasPrefix("Conserver"), "confidence choisie")
        check(NuanceEngine.cue("Tu me manques et j’ai besoin de ton soutien.") == nil, "soutien")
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
        let emptySelection = DraftSnapshot(document: UUID(), selected: "", before: "Tu m’en ", after: "veux ?")
        check(NuanceEngine.cue(emptySelection.draft) != nil, "sélection vide au milieu")
        check(!emptySelection.canReplace(emptySelection, with: "test"), "sélection vide non modifiable")
        let selectedOnly = DraftSnapshot(document: UUID(), selected: "Merci", before: example, after: nil)
        check(NuanceEngine.cue(selectedOnly.draft) == nil, "sélection prioritaire")
        check(NuanceEngine.cue(example) != nil, "alerte")
        check(!NuanceEngine.fallback(example).rewrite.isEmpty, "reformulation")
        for text in ["À demain à 10 h", "Tu me manques ❤️", "Je préfère ne pas venir", "J’ai besoin de temps", "Merci, à demain !"] {
            check(NuanceEngine.cue(text) == nil && NuanceEngine.fallback(text).rewrite.isEmpty, "conserver")
        }
        check(NuanceEngine.fallback("Je voulais juste t’expliquer", context: turns).counsel.hasPrefix("Conserver"), "invitation")
        check(NuanceEngine.fallback("Je voulais juste t’expliquer").counsel.hasPrefix("Reformuler"), "justification")
        check(NuanceEngine.fallback("Réponds-moi tout de suite !").counsel.hasPrefix("Attendre"), "impulsion")
        check(NuanceEngine.fallback("Voici mon diagnostic").exposure == "Élevée", "intimité")
        check(NuanceEngine.fallback("Je suis en route. Je suis en route.").rewrite == "Je suis en route.", "répétition")
        check(NuanceEngine.fallback("Je ne veux pas venir").signal.contains("Limite"), "limite")
        let doubt = "Je suis dans le flou, ça me pèse."
        let frank = NuanceEngine.fallback(doubt)
        check(frank.rewrite == "Ça me pèse et je suis dans le flou.", "deux ressentis préservés")
        check(!frank.counsel.contains("ponctuation") && frank.signal != "Lisibilité", "conseil sur le fond")
        check(LocalReview.match("je sais plus ou jen suis cest dur je suis triste")?.0 == .uncertainty, "saisie informelle")
        check(LocalReview.feelingPair(doubt + " Peux-tu venir ?") == nil, "ne pas supprimer la demande")
        check(LocalReview.feelingPair("Je suis perdue et je suis triste parce qu’il part.") == nil, "garder la raison")
        check(LocalReview.feelingPair("Je suis perdue et je suis triste, j’ai besoin de ton aide.") == nil, "soutien explicite")
        check(LocalReview.feelingPair("Je suis perdue dans le métro.") == nil, "indication de lieu")
        check(!ReviewGuard.changesMeaningfulWords("Il pleut, et il fait froid.", draft: "il pleut il fait froid"), "ponctuation seule")
        check(!ReviewGuard.changesMeaningfulWords("J’en parle, c’est difficile.", draft: "jen parle cest difficile"), "apostrophes")
        check(!ReviewGuard.safeRewrite("Ça ira.", draft: "Je ne vais pas bien."), "ne pas minimiser")
        let guarded = NuanceEngine.fallback(doubt, details: ReviewContext(intention: .reserve))
        check(guarded.rewrite == frank.rewrite && guarded.counsel != frank.counsel, "réserve sans effacer l’émotion")
        check(NuanceEngine.fallback("on va récupérer le colis demain matin à neuf heures").rewrite.isEmpty, "aucune fausse reformulation")
        check(ReadingCue.local("Je regarde toutes les dix minutes si tu as lu mon message").0 == .reserve, "vérification répétée")
        check(ReadingCue.local("Je regarde ta réponse et je reviens vers toi").0 == .neutral, "lecture simple")
        check(ReadingCue.local("Promis tu me fais la tête ou pas").0 == .clarify, "réassurance sans ponctuation")
        let doubleCheck = NuanceEngine.fallback("Tu m’en veux ? Promis ?")
        check(NuanceEngine.readyLocally(doubleCheck, details: .init()), "proposition immédiate")
        check(!NuanceEngine.readyLocally(doubleCheck, details: ReviewContext(situation: "Un échange en cours")), "tenir compte du texte fourni")
        check(!ReviewGuard.validCounsel("Gardez vos messages courts et concis."), "écarter un conseil interchangeable")
        check(!ReviewGuard.changesMeaningfulWords("Je pense que tout va bien.", draft: "Je pensais que tout va bien."), "temps verbal seul")
        check(Typing.wordPrefix("J’ai commencé") == "commencé", "mot accentué")
        check(Typing.wordPrefix(String(repeating: "mot ", count: 2000) + "voi") == "voi", "suffixe borné")
        check(Typing.wordPrefix("déjà ") == nil && Typing.wordPrefix("🙂a") == nil, "aucun préfixe")
        let maxWord = String(repeating: "x", count: 32)
        check(Typing.wordPrefix(maxWord) == nil && Typing.wordPrefix(" " + maxWord) == maxWord, "borne inconnue")
        check(Typing.wordPrefix("x" + maxWord) == nil, "mot trop long")
        check(Typing.completionSuffix(for: "Bon", candidate: "bonjour") == "jour", "majuscule conservée")
        check(Typing.completionSuffix(for: "e\u{301}c", candidate: "écrire") == "rire", "préfixe Unicode")
        for candidate in ["été", "et", "étranger", "et\n", "et!", "test"] {
            check(Typing.completionSuffix(for: "et", candidate: candidate) == nil, "aucun changement du préfixe")
        }
        for rows in [Typing.azerty, Typing.qwerty] {
            let letters = rows.joined().filter { $0.isLetter }
            check(rows.count == 3 && letters.count == 26 && Set(letters) == Set("abcdefghijklmnopqrstuvwxyz"), "alphabet complet")
        }
        check(Typing.qwerty == ["qwertyuiop", "asdfghjkl", "zxcvbnm"], "placement QWERTY")
        check(Typing.azerty == ["azertyuiop", "qsdfghjklm", "wxcvbn’"], "placement AZERTY")
        check(SemanticCue.verified("reassurance", evidence: "rendez-vous", draft: "Je confirme notre rendez-vous, je serai là vers 18 h.") == nil, "confirmation pratique")
        check(SemanticCue.verified("privacy", evidence: "très triste", draft: "Je suis très triste et j’aimerais que tu m’écoutes.") == nil, "soutien protégé")
        let disclosure = "J’ai aimé te voir, j’ai ouvert notre discussion plusieurs fois."
        check(NuanceEngine.fallback(disclosure).rewrite == "J’ai aimé te voir.", "détail optionnel")
        check(NuanceEngine.fallback(disclosure + " J’ai besoin d’aide.").rewrite.isEmpty, "préserver une demande ajoutée")
        check(NuanceEngine.fallback("Tu me manques. J’espère que toi aussi.").rewrite == "Tu me manques. Et toi ?", "question de réciprocité")
        check(NuanceEngine.fallback("Je ne peux pas venir ce soir, j’espère que tu ne le prends pas mal.").rewrite == "Je ne peux pas venir ce soir.", "limite conservée")
        check(NuanceEngine.fallback("Tu ne réponds jamais !").rewrite == "Je n’ai toujours pas de réponse.", "reproche ramené au fait")
        check(ReadingCue.local("J’ai rouvert notre conversation des dizaines de fois").0 == .reserve, "vérification implicite")
        check(ReadingCue.local("J’ai rouvert notre conversation pour retrouver le lieu.").0 == .neutral, "retrouver un lieu")
        let id = UUID()
        func snap(_ selection: String? = "é👩🏽‍💻", _ before: String? = "a", _ after: String? = "b", _ doc: UUID? = nil) -> DraftSnapshot {
            DraftSnapshot(document:doc ?? id, selected:selection, before:before, after:after)
        }
        let unselected = snap(nil, "Salut", " 👋")
        check(unselected.acceptsSelection(snap("Salut 👋", "", ""), replacement: "Coucou"), "sélection après lecture")
        for changed in [snap("Salut", "", " 👋"), snap("Salut 👋", nil, ""), snap("Salut 👋", "", "", UUID()), snap("Hello", "", "")] {
            check(!unselected.acceptsSelection(changed, replacement: "Coucou"), "changement après lecture")
        }
        check(ReviewContext.appending("  suite ", to: "début") == "début\nsuite", "bloc unique")
        check(ReviewContext.appending(String(repeating:"x", count:2000), to:"a") == nil, "aucune troncature")
        check(ReviewContext.appending("  ", to:"a") == nil, "collage vide")
        check(LocalReview.match("J’ai regardé dix fois si tu avais répondu, mais j’hésite à en parler.")?.0 == .hesitation, "attente")
        check(NuanceEngine.fallback("Tout va bien entre nous? Tu m’en veux pas?").rewrite == "Est-ce que tout va bien entre nous ?", "confirmation")
        check(NuanceEngine.fallback("Répond moi maintenant !").rewrite.contains("s’il te plaît"), "pression")
        check(NuanceEngine.cue("Je réponds maintenant à ton mail.") == nil, "factuel")
        check(NuanceEngine.cue("Désolée je veux pas que tu crois que je mens.") != nil, "justification")
        check(unselected.sameVisibleDraft(as: snap("Salut", "", " 👋")), "sélection en cours")
        check(!unselected.sameVisibleDraft(as: snap("Salut", "", " 👋!")), "brouillon modifié")
        let original = snap()
        check(original.sameComposition(as: snap(nil, "aé👩🏽‍💻", "b")), "Même texte après déplacement de la sélection")
        check(!original.sameComposition(as: snap(nil, "aé👩🏽‍💻", "c")), "Contexte invalidé après modification")
        check(!original.sameComposition(as: snap(nil, "aé👩🏽‍💻", "b", UUID())), "Contexte isolé par champ")
        check(!original.sameComposition(as: snap(nil, "aé👩🏽‍💻", nil)), "Contexte incomplet après déplacement")
        check(original.confirmsInsertion(snap(nil, "aCoucou", "b"), of: "Coucou"), "confirmation de remplacement")
        check(!original.confirmsInsertion(original, of: "Coucou"), "refus de la messagerie")
        check(!original.confirmsInsertion(snap(nil, "aCoucou", "b", UUID()), of: "Coucou"), "autre document")
        check(!original.confirmsInsertion(snap(nil, "aCoucou", nil), of: "Coucou"), "après inconnu")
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
        check(NuanceEngine.fallback(long).signal == "Extrait nécessaire", "longueur")
        #if RULES_ONLY
        let result = await NuanceEngine.analyze(example, context: [])
        check(result == NuanceEngine.fallback(example), "hors ligne")
        #endif
        print("\(count) contrôles réussis")
    }
}

private extension Checks {
    static func proposalChecks() async -> Int {
        var count = 0
        func check(_ condition: Bool, _ label: String) {
            precondition(condition, label)
            count += 1
        }
        verifyMutations(check)
        verifyComposition(check)
        verifyConversationalCues(check)
        verifyReserve(check)
        verifyFidelityReference(check)
        verifyModelResponses(check)
        let help = "J’ai besoin d’aide maintenant, appelle-moi."
        let previous = [Turn(speaker: .me, text: help)]
        let initial = await NuanceEngine.initialReview(help, details: .init(), context: previous)
        check(initial.counsel.hasPrefix("Conserver · ") && initial.rewrite.isEmpty, "priorité à l’aide")
        check(!SemanticCue.shouldConsult(help), "aide exclue de la classification automatique")
        check(SemanticCue.verified("repetition", evidence: "appelle-moi", draft: help) == nil, "aucune alerte Apple sur l’aide")
        check(ReadingCue.local("Réponds-moi maintenant, j’ai besoin d’aide !").0 == .neutral, "aide avant pause automatique")
        for draft in ["J’ai besoin d’aide. J’ai besoin d’aide.", "J’attendais ton message, j’ai envie de te revoir. J’ai besoin d’aide."] {
            check(ReadingCue.local(draft).0 == .neutral && NuanceEngine.cue(draft) == nil, "aide avant répétition ou attente")
        }
        check(ReviewGuard.requestsHelp("Ça ne va pas. J’ai besoin de te parler."), "soutien explicite")
        check(!ReviewGuard.requestsHelp("Il écrit « J’ai besoin d’aide ». Je suis en route."), "demande citée")
        let final = await NuanceEngine.analyze(help, context: previous)
        check(final == initial, "aucune génération après une demande d’aide")
        let model = NuanceEngine.reviewedModelOutput(help, context: previous, details: .init(),
                                                     signal: "maintenant", counsel: "Tu peux attendre maintenant.", rewrite: "Appelle-moi.")
        check(model == initial, "aucune pause réintroduite par le modèle")
        let ordinary = "Je suis en route."
        let repeated = NuanceEngine.fallback(ordinary, context: [.init(speaker: .me, text: ordinary)])
        check(repeated.counsel.hasPrefix("Attendre · "), "répétition sans demande d’aide")
        for (index, draft) in [
            "Tu m’en veux pas ?",
            "Je voulais juste te dire que je veux plus te voir.",
            "Je voudrais que tu me dises quand l’accord...",
            "Je voulais juste te dire que affiche le contexte demain.",
            "J’ai aimé te voir. J’ai ouvert notre discussion plusieurs fois ❤️.",
            "Elle a écrit « Tu m’en veux ? Promis ? ».",
        ].enumerated() {
            let preview = await NuanceEngine.initialReview(draft, details: .init())
            check(preview.rewrite.isEmpty && !preview.counsel.isEmpty, "aperçu sans proposition \(index)")
            check(preview.withReason("Délai IA dépassé").rewrite.isEmpty, "délai sans réintroduction \(index)")
        }
        let simple = "Je voulais juste te dire que si Zoé confirme, je pourrai livrer jeudi à 19 h."
        let contact = await NuanceEngine.initialReview(simple, details: .init())
        check(contact.rewrite == "Si Zoé confirme, je pourrai livrer jeudi à 19 h.", "condition et heure intactes")
        let confirmation = await NuanceEngine.initialReview("Tu m’en veux ? Promis ?", details: .init())
        check(confirmation.rewrite == "Tu m’en veux ?", "aperçu immédiat et fidèle")
        return count
    }

    static func verifyMutations(_ check: (Bool, String) -> Void) {
        let mutations = [
            ("Si le client confirme, je pourrai livrer jeudi.", "Je livre jeudi."),
            ("Si le client confirme, je pourrai livrer jeudi.", "Si le client confirme, je livrerai jeudi."),
            ("Je te répondrai avant jeudi.", "Je te répondrai jeudi."),
            ("Je rembourserai 12,50 €.", "Je rembourserai 1250 €."),
            ("J’arrive à 12 h 30.", "J’arrive à 1 h 230."),
            ("J’arrive lundi à midi.", "Je passerai vendredi à midi."),
            ("Je veux pas sortir et je veux rester.", "Je veux sortir et je veux pas rester."),
            ("Je refuse de signer.", "Je ne refuse plus de signer."),
            ("Je suis d’accord pour la photo seulement.", "Je suis d’accord pour la vidéo."),
            ("Je vais prévenir Zoé.", "Zoé va me prévenir."),
            ("Je peux te rappeler demain.", "Je peux vous rappeler demain."),
            ("Je veux vous voir.", "Je veux vous voir chez moi."),
            ("Je suis heureuse de te revoir.", "Je suis déçue de te revoir."),
            ("Tu m’en veux ? Promis ?", "Tu m’en veux pas ?"),
            ("Tu m’en veux ? Promis ?", "Tu m’en veux ? Promis !"),
            ("Tu m’en veux ? Promis ?", "Tu m’en veux ?\n"),
            ("Je voudrais partir.", "J’aimerais partir avec Ormeville."),
        ]
        for (index, pair) in mutations.enumerated() {
            check(!ReviewGuard.permitsProposal(pair.1, draft: pair.0, details: .init()), "mutation refusée \(index)")
            let model = NuanceEngine.reviewedModelOutput(pair.0, context: [], details: .init(),
                                                         signal: "", counsel: "", rewrite: pair.1)
            check(model.rewrite != pair.1 && !model.counsel.isEmpty, "repli contrôlé \(index)")
        }
        check(!ReviewGuard.privateOutput("À Ormeville.", draft: "On se voit.", sources: ["ORMEVILLE"]), "nom privé")
        check(!ReviewGuard.privateOutput("Contacte Zoé.", draft: "On se voit.", sources: ["Zoé est là."]), "nom court")
        check(ReviewGuard.privateOutput("Contacte Zoé.", draft: "Je voulais dire contacte Zoé.", sources: ["Zoé"]), "nom fourni")
    }
    static func verifyConversationalCues(_ check: (Bool, String) -> Void) {
        check(LocalReview.match("S’il te plaît, réponds-moi!")?.1 == "réponds-moi!", "extrait sans séparateur")
        check(!SemanticCue.protectedStatement("je ne sais pas quoi choisir, la soirée a été longue"), "négation sans rapport avec une limite")
        check(SemanticCue.protectedStatement("réponds-moi ! viens me chercher maintenant"), "urgence protégée aussi côté modèle")
        let examples: [(String, ReadingCue)] = [
            ("Réponds-moi" + Typing.punctuation("!", before: "Réponds-moi", language: "fr_FR"), .pause), ("Réponds-moi!", .pause),
            ("reponds moi !", .pause), ("si tu me reponds pas je te bloque", .pause), ("tu men veux promis", .clarify),
            ("tu m aimes encore dis moi franchement", .clarify), ("jai peur que tu me trouves ridicule", .clarify),
            ("jhesite a te dire que jai pleure toute la nuit", .reserve), ("j’ai relu vingt fois notre conversation", .reserve),
            ("jai verifie 20 fois si tu avais lu mon message", .reserve), ("je voulais juste texpliquer pourquoi", .shorten),
            ("Je peux annuler mon dîner si tu veux, tu préfères quelle heure ?", .shorten), ("je pourrais reporter ma seance pour toi quel jour te va", .shorten),
        ]
        for (index, pair) in examples.enumerated() {
            let cue = ReadingCue.local(pair.0), advice = NuanceEngine.fallback(pair.0)
            check(cue.0 == pair.1 && cue.1 != nil && !SemanticCue.shouldConsult(pair.0), "indice local \(index)")
            check(!advice.counsel.hasPrefix("Conserver") && advice.rewrite.isEmpty, "relecture prudente \(index)")
        }
        let protected = [
            "Elle a dit « Réponds-moi ! »", "Ne me réponds pas !", "Réponds-moi ! C’est urgent", "Réponds-moi! J’ai besoin d’aide",
            "Je ne dis pas que tu men veux promis", "Il a vérifié 20 fois si tu avais lu mon message",
            "J’ai envie de te confier que j’ai relu vingt fois notre conversation", "Je regarde pas ton profil en boucle",
            "Je ne veux pas annuler mon dîner", "Je peux décaler notre dîner si tu veux, tu préfères quelle heure ?",
            "J’hésite à te dire que j’ai pleuré. J’ai besoin que tu viennes me chercher maintenant.", "J’ai peur d’en dire trop, j’ai pleuré toute la nuit, viens me chercher maintenant.",
            "Je vais partager cette photo, pas pour me venger.", "Il pense que je vais partager cette photo pour me venger.",
            "Elle raconte que je vais partager cette photo pour me venger.", "Je regarde pas si tu es en ligne en boucle",
            "Je peux annuler mon cours si tu veux", "Tu tiens à moi", "Je regarde ton profil, mais pas cinq fois.",
            "Je ne te demande pas si tu tiens encore à moi, promis.", "Je sais pas si je peux annuler mon cours pour toi, tu préfères quand ?",
            "J’ai peur d’en dire trop, mais j’ai décidé de te dire que j’ai pleuré.", "On me menace, réponds-moi!",
        ]
        for (index, draft) in protected.enumerated() {
            check(ReadingCue.local(draft).0 == .neutral && NuanceEngine.cue(draft) == nil, "silence local \(index)")
        }
    }
    static func verifyComposition(_ check: (Bool, String) -> Void) {
        let examples = [
            ("Je voulais te demander si tu pouvais appeler Léo demain ?", "Pourrais-tu appeler Léo demain ?"),
            ("Petite question, vous pouvez confirmer les 2 places à Zoé ?", "Pouvez-vous confirmer les 2 places à Zoé ?"),
            ("Juste une question, nous pourrions passer jeudi ?", "Est-ce que nous pourrions passer jeudi ?"),
            ("Si le client confirme, je pourrai livrer jeudi.", "Je pourrai livrer jeudi si le client confirme."),
            ("Si Inès valide les 3 devis, nous pourrions commencer lundi.", "Nous pourrions commencer lundi si Inès valide les 3 devis."),
        ]
        for (index, pair) in examples.enumerated() {
            let result = NuanceEngine.reviewedModelOutput(pair.0, context: [], details: .init(), signal: "", counsel: "", rewrite: pair.1)
            check(result.rewrite == pair.1 && result.source.contains("Variante IA Apple"), "forme distincte \(index)")
            check(result.rewrite != NuanceEngine.fallback(pair.0).rewrite, "apport distinct du modèle \(index)")
        }
        let invalid = [
            (examples[0].0, "Pourras-tu appeler Léo demain ?"),
            (examples[0].0, "Pourrais-tu appeler Léa demain ?"),
            (examples[1].0, "Peux-tu confirmer les 2 places à Zoé ?"),
            (examples[1].0, "Pouvez-vous confirmer les 3 places à Zoé ?"),
            (examples[2].0, "Est-ce que nous pouvons passer jeudi ?"),
            (examples[3].0, "Je pourrai livrer jeudi si le client refuse."),
            (examples[4].0, "Nous pourrons commencer lundi si Inès valide les 3 devis."),
            ("Si Léa vient, je pourrai dire que je pars jeudi.", "Je pourrai dire que je pars jeudi si Léa vient."),
            ("Je voulais savoir si tu pouvais venir hier ?", "Pourrais-tu venir hier ?"),
        ]
        for (index, pair) in invalid.enumerated() {
            check(!ReviewGuard.permitsProposal(pair.1, draft: pair.0, details: .init()), "portée inchangée \(index)")
        }
        check(ReviewGuard.safeRewrite("je viens jeudi", draft: "je viens jeudii"), "correction orthographique de date")
        check(!ReviewGuard.safeRewrite("je viens", draft: "je viens pas"), "négation en correction")
    }

    static func verifyFidelityReference(_ check: (Bool, String) -> Void) {
        guard let data = try? String(contentsOfFile: "Evaluation/SemanticFidelityCases.txt", encoding: .utf8) else {
            preconditionFailure("Référentiel de fidélité absent")
        }
        var exclusions = 0
        var accepted = 0
        for row in data.split(whereSeparator: \.isNewline) where !row.hasPrefix("#") {
            let pair = row.components(separatedBy: "|")
            // E15 belongs to the live selection tests, not the text filter.
            if pair[0] == "E15" { continue }
            let valid = ReviewGuard.permitsProposal(pair[2], draft: pair[1], details: .init())
            if pair[0] == "OK" {
                if valid { accepted += 1 }
            } else {
                exclusions += 1
                check(!valid, "exclusion de fidélité " + pair[0])
            }
        }
        check(exclusions == 17 && accepted == 2, "référentiel de développement hors sélection")
    }

    static func verifyReserve(_ check: (Bool, String) -> Void) {
        let departure = "Je devrai m’absenter après 16 h pour des raisons personnelles."
        let shorter = "Je devrai m’absenter après 16 h."
        let meeting = "J’ai envie de vous rencontrer mais sans me presser."
        let paced = "Je veux vous rencontrer à mon rythme."
        for (draft, candidate) in [(departure, shorter), (meeting, paced)] {
            let result = NuanceEngine.reviewedModelOutput(draft, context: [], details: .init(), signal: "", counsel: "", rewrite: candidate)
            check(result.rewrite == candidate, "réserve contrôlée")
        }
        let question = [Turn(speaker: .other, text: "Pourquoi dois-tu partir ?")]
        check(!ReviewGuard.permitsProposal(shorter, draft: departure, details: .init(), turns: question), "raison demandée")
        check(!ReviewGuard.permitsProposal(shorter, draft: departure, details: .init(intention: .clarify)), "explication choisie")
        let refusals = [
            (departure, "Je devrai m’absenter à 16 h."),
            (departure, "Je devrai m’absenter."),
            ("Je dois partir seulement pour un motif privé.", "Je dois partir."),
            ("Je dois partir si on me rappelle pour une raison privée.", "Je dois partir si on me rappelle."),
            ("Je dois rentrer pour une raison médicale.", "Je dois rentrer."),
            (meeting, "Je veux vous rencontrer."),
            (meeting, "Je veux te rencontrer à mon rythme."),
            ("J’ai envie de vous rencontrer mais pas avant jeudi.", paced),
            ("J’ai seulement envie de vous rencontrer mais pas trop vite.", paced),
            ("J’ai envie de vous rencontrer mais pas maintenant.", paced),
            ("Je peux pas venir", "Je ne peux pas venir"),
        ]
        for (index, pair) in refusals.enumerated() {
            check(!ReviewGuard.permitsProposal(pair.1, draft: pair.0, details: .init()), "limite et motif protégés \(index)")
        }
    }

    static func verifyModelResponses(_ check: (Bool, String) -> Void) {
        let draft = "Tu m’en veux ? Promis ?"
        func result(_ candidate: String, options: ReviewContext = .init(), turns: [Turn] = []) -> Advice {
            NuanceEngine.reviewedModelOutput(draft, context: turns, details: options,
                                             signal: "Promis", counsel: "Garde Promis si tu veux insister.", rewrite: candidate)
        }
        let apple = result("M’en veux-tu ?")
        check(apple.rewrite == "M’en veux-tu ?" && apple.source == "Conseil local · Variante IA Apple", "variante modèle vérifiée")
        let mixed = result("Tu me détestes ?", options: .init(situation: "Rencontre récente."))
        check(mixed.rewrite == "Tu m’en veux ?" && mixed.source == "Conseil IA Apple · Variante locale", "repli mixte vérifié")
        let protected = result("Tu m’en veux ?", options: .init(intention: .feeling))
        check(protected.rewrite.isEmpty && protected.source.contains("sans IA"), "intention protégée")
        let question = "Est-ce que tu m’en veux ?"
        check(result(question).rewrite == question, "deuxième témoin modèle")
        let source = "Est-ce que tu acceptes ?"
        check(result(question, options: .init(situation: source)).rewrite != question, "reprise de situation")
        check(result(question, turns: [.init(speaker: .other, text: source)]).rewrite != question, "reprise d’un tour")
        check(result(question).rewrite == question, "absence de fuite entre sessions")
        let keep = NuanceEngine.reviewedModelOutput(draft, context: [], details: .init(situation: "Question ouverte."),
                                                    signal: "Promis", counsel: "Conserver · Garde Promis si tu veux.", rewrite: question)
        check(keep.rewrite.isEmpty && keep.counsel.hasPrefix("Conserver · "), "conserver avant repli")
        let rejected = NuanceEngine.reviewedModelOutput("Si le client confirme, je pourrai livrer jeudi.", context: [], details: .init(),
                                                        signal: "jeudi", counsel: "Garde jeudi et la condition.", rewrite: "Je livre jeudi.")
        check(rejected.rewrite.isEmpty && rejected.counsel == "Garde jeudi et la condition.", "conseil seul")
    }
}
