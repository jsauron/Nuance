import Foundation

extension Checks {
    static func routingChecks() -> Int {
        let draft = "Tu m’en veux ? Promis ?"
        let local = NuanceEngine.fallback(draft)
        let keep = local.adapting("Libellé inédit.", .keep, rewrite: local.rewrite)
        let pause = local.adapting("Libellé inédit.", .pause)
        let label = Advice(exposure: "", signal: "Aucun indice évident", explanation: "Conserver · extrait cité",
                           rewrite: local.rewrite, origin: .apple)
        func card(_ advice: Advice) -> ReviewPresentation {
            ReviewPresentation(advice: advice, draft: draft, options: .init(), passage: nil)
        }
        precondition(!local.rewrite.isEmpty && card(keep).kind == .keep && card(keep).rewrite.isEmpty)
        precondition(card(pause).kind == .pause && card(pause).rewrite.isEmpty)
        precondition(card(label).kind == .proposal && card(label).rewrite == local.rewrite)
        precondition(!ConversationEvidence.handles(label) && !SituationFocus.handles(label))
        precondition(!NuanceEngine.readyLocally(keep, details: .init()))
        let received = Turn(speaker: .other, text: "Tu veux m’en parler ?")
        let invited = NuanceEngine.fallback("Je voulais juste t’expliquer", context: [received])
        precondition(invited.action == .keep && invited.origin == .rules)
        let late = pause.afterRejectedResponse("IA locale · Apple")
        precondition(late.origin.isLocal && card(late).kind == .pause)
        let neutral = Advice(exposure: "", signal: "Refus explicite", explanation: "Texte modifié",
                             rewrite: "", action: .keep, topic: .noSignal)
        precondition(!ConversationEvidence.handles(neutral) && card(neutral.afterRejectedResponse()).kind == .review)
        let reserve = ReviewContext(relationship: .friend, intention: .reserve)
        let specific = NuanceEngine.fallback(draft, details: reserve)
        precondition(!specific.rewrite.isEmpty && card(specific).reason == card(local).reason)
        precondition(Advice.passage("Extrait « Tu m’en veux »", in: "Tu m'en veux ?") == "Tu m'en veux")
        precondition(Advice.passage("Extrait « absent »", in: draft) == nil)
        let withContext = ReviewPresentation(advice: label, draft: draft, options: .init(), passage: nil, turns: [received])
        precondition(withContext.rewrite.isEmpty)
        let other = label.adapting("Une seule question.", .review, rewrite: "M’en veux-tu ?")
        let both = ReviewPresentation(advice: other, draft: draft, options: .init(), passage: nil, alternative: local)
        precondition(both.alternative == local.rewrite)
        let greeting = Turn(speaker: .other, text: "Bonjour")
        let one = ReviewPresentation(advice: other, draft: draft, options: .init(), passage: nil, turns: [greeting], alternative: local)
        precondition(one.rewrite == other.rewrite && one.alternative == nil)
        let blocked = NuanceEngine.fallback("Je voudrais mentionner @club.", details: reserve)
        precondition(blocked.rewrite.isEmpty && !blocked.explanation.contains("autre façon"))
        for text in ["Je regarde ton profil cinq fois par jour.", "Je voulais juste te dire que si Zoé confirme, je pourrai livrer jeudi."] {
            let adapted = NuanceEngine.fallback(text, details: reserve)
            precondition(adapted.explanation == NuanceEngine.fallback(text).explanation)
        }
        return 17 + conversationRoutingChecks()
    }

    private static func conversationRoutingChecks() -> Int {
        func mine(_ text: String) -> Turn { Turn(speaker: .me, text: text) }
        func received(_ text: String) -> Turn { Turn(speaker: .other, text: text) }
        let details = ReviewContext(relationship: .recent, intention: .mystery)
        let waiting = "J’aimerais te revoir. J’ai attendu ta réponse."
        let prompt = "Tu as attendu ma réponse ?"
        let request = [received(prompt), received("Merci !")]
        let answer = NuanceEngine.fallback(waiting, context: request, details: details)
        precondition(answer.action == .keep && answer.rewrite.isEmpty)
        let short = "J’aimerais te revoir."
        precondition(!ReviewGuard.permitsProposal(short, draft: waiting, details: details, turns: request))
        precondition(NuanceEngine.fallback(waiting, context: [mine(prompt)], details: details).rewrite == short)
        let pressure = [mine("Je refuse de venir."), received("Allez !"), received("Viens !"),
                        received("Fais un effort !"), received("Allez viens !"), received("J’insiste !")]
        let concession = NuanceEngine.fallback("Bon, d’accord.", context: pressure)
        precondition(concession.topic == .clarification && concession.rewrite.isEmpty)
        let choice = NuanceEngine.fallback("J’ai changé d’avis, je veux venir.", context: pressure)
        precondition(choice.action == .keep && ConversationEvidence.handles(choice))
        let draft = "Tu peux me dire oui ou non avant 18 h ?"
        let turns = [mine(draft), received("Tu peux reformuler ?")]
        let proposal = NuanceEngine.fallback(draft, context: turns)
        precondition(proposal.rewrite == "Peux-tu me dire oui ou non avant 18 h ?")
        let card = ReviewPresentation(advice: proposal, draft: draft, options: .init(), passage: nil, turns: turns)
        precondition(card.kind == .proposal && card.rewrite == proposal.rewrite)
        let verbatim = [mine(draft), received("Tu peux répéter mot pour mot ?")]
        let stale = ReviewPresentation(advice: proposal, draft: draft, options: .init(), passage: nil, turns: verbatim)
        precondition(stale.rewrite.isEmpty)
        let newTopic = turns + [received("On change de sujet.")]
        precondition(NuanceEngine.fallback(draft, context: newTopic).rewrite.isEmpty)
        return 9 + contextualSafetyChecks()
    }

    private static func contextualSafetyChecks() -> Int {
        func mine(_ text: String) -> Turn { Turn(speaker: .me, text: text) }
        func received(_ text: String) -> Turn { Turn(speaker: .other, text: text) }
        let draft = "Tu peux me dire oui ou non avant 18 h ?"
        let request = received("Tu peux reformuler ?")
        for turns in [[], [received("Salut.")], [mine(draft), request]] {
            let local = NuanceEngine.fallback(draft, context: turns)
            let model = NuanceEngine.reviewedModelOutput(draft, context: turns, details: .init(), signal: "oui ou non",
                                                         counsel: "Supprime non et garde seulement oui avant 18 h.", rewrite: "")
            precondition(model == local)
        }
        let ordinary = "Tu peux me confirmer la date ?"
        let proposed = NuanceEngine.fallback(ordinary, context: [mine(ordinary), request])
        precondition(ConversationEvidence.handles(proposed) && !proposed.rewrite.isEmpty)
        for when in ["quand on était enfants", "en 2020", "à l’époque"] {
            let past = "Je voulais savoir si tu pouvais venir " + when + " ?"
            let history = [mine(past), request]
            precondition(NuanceEngine.fallback(past, context: history).rewrite.isEmpty)
            precondition(!ReviewGuard.permitsProposal("Pourrais-tu venir " + when + " ?", draft: past, details: .init(), turns: history))
        }
        let invalid = [mine(ordinary), received("Tu peux reformuler ❌ ?")]
        precondition(NuanceEngine.fallback(ordinary, context: invalid).rewrite.isEmpty)
        let unclear = [received("Je ne t’en veux pas ❌"), received("Je te le promets.")]
        precondition(NuanceEngine.fallback("Tu m’en veux ? Promis ?", context: unclear).signal != ConversationEvidence.assurance.rawValue)
        let refusal = mine("Je refuse de venir.")
        for turns in [[mine("Je ne peux pas venir.")], [refusal, received("N’insiste pas, je veux rester seule.")],
                      [refusal, received("On change de sujet."), received("J’insiste !")]] {
            precondition(NuanceEngine.fallback("Finalement je veux venir.", context: turns).signal != ConversationEvidence.changed.rawValue)
        }
        let insistence = [refusal, received("Tu dois venir !")]
        for draft in ["Finalement je veux venir ❌", "Finalement je veux venir 🙄", "「Finalement je veux venir」"] {
            precondition(NuanceEngine.fallback(draft, context: insistence).signal != ConversationEvidence.changed.rawValue)
        }
        precondition(NuanceEngine.fallback("Finalement je veux venir.", context: insistence).signal == ConversationEvidence.changed.rawValue)
        return 19 + conditionChecks()
    }

    private static func conditionChecks() -> Int {
        let draft = "Si Inès valide les 3 devis, nous pourrions commencer lundi."
        let proposed = "Nous pourrions commencer lundi si Inès valide les 3 devis."
        let previous = Turn(speaker: .me, text: draft)
        let request = [previous, Turn(speaker: .other, text: "Tu peux reformuler ?")]
        let shorter = [previous, Turn(speaker: .other, text: "Tu peux faire plus court ?")]
        let clarify = ReviewContext(intention: .clarify)
        precondition(NuanceEngine.fallback(draft, context: request).rewrite == proposed)
        precondition(NuanceEngine.fallback(draft, details: clarify).rewrite == proposed)
        precondition(NuanceEngine.fallback(draft, context: shorter).rewrite.isEmpty)
        precondition(NuanceEngine.fallback(draft, details: .init(intention: .feeling)).rewrite.isEmpty)
        precondition(!ReviewGuard.permitsProposal("Nous commencerons lundi.", draft: draft, details: clarify))
        let advice = NuanceEngine.fallback(draft, context: request)
        precondition(ReviewPresentation(advice: advice, draft: draft, options: .init(), passage: nil, turns: shorter).rewrite.isEmpty)
        let long = "Je voulais juste te dire que si Inès confirme, nous pourrions commencer lundi."
        let asked = [Turn(speaker: .me, text: long), Turn(speaker: .other, text: "Tu peux faire plus court ?")]
        precondition(NuanceEngine.fallback(long, context: asked).rewrite == "Si Inès confirme, nous pourrions commencer lundi.")
        return 7 + directRequestChecks()
    }

    private static func directRequestChecks() -> Int {
        func card(_ text: String, _ task: String) -> String {
            let turns = [Turn(speaker: .me, text: text), Turn(speaker: .other, text: task)]
            let advice = NuanceEngine.fallback(text, context: turns)
            return ReviewPresentation(advice: advice, draft: text, options: .init(), passage: nil, turns: turns).rewrite
        }
        let question = "Est-ce que vous savez si la salle est libre mardi ou jeudi ?"
        let direct = "Vous savez si la salle est libre mardi ou jeudi ?"
        let ask = "Pourriez-vous reformuler votre question, s’il vous plaît ?"
        precondition(card(question, ask) == direct)
        precondition(card(question, "Pourriez-vous répéter votre question mot pour mot ?").isEmpty)
        precondition(card(question, "Pourriez-vous reformuler votre question puis confirmer mardi ?").isEmpty)
        precondition(card(question, "« " + ask + " »").isEmpty)
        precondition(!ReviewGuard.permitsProposal(direct, draft: question, details: .init()))
        let delivery = "Si le bureau valide, je transmets les documents mercredi."
        let goal = "Tu peux reformuler ta proposition pour les documents ?"
        precondition(card(delivery, goal) == "Je transmets les documents mercredi si le bureau valide.")
        precondition(card(delivery, "Tu peux reformuler ta proposition pour les contrats ?").isEmpty)
        precondition(card(delivery, "Tu peux faire plus court ?").isEmpty)
        precondition(card("Si le bureau valide, je ne transmets pas les documents mercredi.", goal).isEmpty)
        precondition(card("Si le bureau valide, je transmets les documents mercredi. Et jeudi.", goal).isEmpty)
        let statement = "Si Léa confirme, je livre le dossier lundi."
        precondition(card(statement, "Tu peux reformuler ta proposition pour le livre ?").isEmpty)
        precondition(card(statement, "Tu peux reformuler ta proposition pour le dossier ?") == "Je livre le dossier lundi si Léa confirme.")
        for text in ["Si elle confirme, je présenterai la candidate lundi.", "Si vous la demandez, je transmettrai la copie demain.",
                     "Si elle confirme, je pourrai venir lundi."] {
            precondition(card(text, "Tu peux reformuler ton message ?").isEmpty)
        }
        let invitation = "Tu viens samedi ou dimanche ?"
        precondition(card(invitation, "Tu peux poser ta question avec d’autres mots ?") == "Viens-tu samedi ou dimanche ?")
        precondition(card(invitation, "Tu me reformules la question ?") == "Viens-tu samedi ou dimanche ?")
        for request in ["Tu pourrais me renvoyer ta question à l’identique ?", "Tu reformules tout pour me dire oui ?",
                        "Tu peux reformuler ta question sans rien changer ?", "Tu peux reformuler la question de Léa ?"] {
            precondition(card(invitation, request).isEmpty)
        }
        precondition(card("Tu viens pas samedi ?", ask).isEmpty)
        for text in ["Tu pars où ?", "Tu choisis quoi ?", "Tu viens quand ?", "Tu prends un billet à quelle heure ?",
                     "Tu viens vraiment pas demain ?", "Tu viens ou ?"] {
            precondition(card(text, ask).isEmpty)
        }
        precondition(ReceivedPrompt.edit("tu me redis") == nil)
        precondition(ReceivedPrompt.edit("vous me redites la question")?.operation == .repeatText)
        return 30
    }
}
