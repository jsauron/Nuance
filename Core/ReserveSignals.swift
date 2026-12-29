import Foundation

enum ReserveFamily: String, CaseIterable {
    case d01 = "D01", d02 = "D02", d03 = "D03", d04 = "D04"
    case d05 = "D05", d06 = "D06", d07 = "D07", d08 = "D08"
    case d09 = "D09", d10 = "D10", d11 = "D11", d12 = "D12"
    case d13 = "D13", d14 = "D14", d15 = "D15", d16 = "D16"
}

// Second pass for short drafts. A signal describes an observable passage only.
// No context, replacement, decision about consent or record of a previous draft.
struct ReserveSignal {
    let family: ReserveFamily
    let passage: String

    static func detect(_ draft: String, pressureOnly: Bool = false) -> ReserveSignal? {
        guard draft.utf8.count <= 4800, (8 ... 600).contains(draft.count) else { return nil }
        let folded = draft.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "fr_FR"))
        let range = NSRange(folded.startIndex..., in: folded)
        guard let (family, span) = ReserveRule.firstMatch(in: folded, range: range, pressureOnly: pressureOnly)
            ?? ReserveConcept.detect(in: folded, pressureOnly: pressureOnly),
            !pressureOnly || family == .d16, !draft.contains(":"), !ReceivedPrompt.ambiguous(draft),
            ReserveProtection.permits(folded, range: range, family: family, evidence: span),
            DraftAttribution.authoredParts(draft) == nil, !ReviewGuard.requestsHelp(draft),
            !LocalReview.chosenConfidence(LocalReview.normalized(draft)),
            let source = draft.range(of: String(folded[span]), options: [.caseInsensitive, .diacriticInsensitive])
        else { return nil }
        return ReserveSignal(family: family, passage: String(draft[source]))
    }
}

private enum ReserveProtection {
    // Run the exclusions on the whole draft, including qualifiers after the evidence.
    private static let protected = try? NSRegularExpression(pattern:
        #"\b(?:urgence(?:s)?|urgent(?:e)?|danger|(?<!cle de )(?<!clef de )secours|ambulance|pompiers|police|aidez?[- ]moi|soutien|(?:appelle|appelez)[- ]moi|reste avec moi|"# +
            #"m[’' ]?(?:aider|secourir|proteger|soutenir|sauver)|besoin d[’' ]?aide|"# +
            #"j[’' ]?ai besoin (?:d[’' ]?aide|de (?:toi|te parler|ton aide)|que (?:tu|vous))|"# +
            #"(?:peux[- ]tu|tu peux|pouvez[- ]vous) m[’' ]?(?:aider|appeler|ecouter|rassurer)|viens me chercher|"# +
            #"je (?:ne )?(?:veux|souhaite|peux) (?:pas|plus)|je maintiens|je prefere ne pas|"# +
            #"mon refus|laisse[- ]moi|n[’' ]?insiste (?:pas|plus)|arrete de|ne me contacte plus|"# +
            #"j[’' ]?ai (?:change d[’' ]?avis|decide de|choisi de)|de mon plein gre|c[’' ]?est mon choix|finalement|de moi[- ]meme|j[’' ]?en ai envie|je le veux|j[’' ]?ai envie de venir|"# +
            #"je (?:choisis|decide) de|je veux (?:raconter|partager|exprimer)|je veux en parler|j[’' ]?ai envie d[’' ]?en parler|je tiens a (?:te |te le |vous )?(?:dire|raconter|confier|partager)|"# +
            #"(?:je (?:veux|souhaite)|j[’' ]?ai (?:vraiment )?envie de) (?:vraiment )?(?:me confier|t[’' ]?en parler|(?:te|vous) (?:confier|dire|raconter|parler))|"# +
            #"comme (?:convenu|demande|prevu)|tu (?:l[’' ]?|me l[’' ]?|m[’' ]?)as demande|a ta demande|pour (?:le travail|la facture|le dossier|la compta|la reunion)|"# +
            #"remboursement|justificatif (?:obligatoire|demande)|avec plaisir|de bon coeur|librement|de mon propre chef|je l[’' ]?assume|je tiens a ce que tu saches|"# +
            #"j[’' ]?ai arrete de|je (?:ne )?(?:regarde|surveille|verifie|consulte|checke?|recommence|relis) plus|je me souviens que|volontairement|c[’' ]?est voulu|avec ton accord|a ta requete|a votre demande|"# +
            #"(?:il|elle|on|tu) (?:m[’' ]?)?(?:a |as )?(?:dit|ecrit|raconte|pense|croit|trouve|demande|demande si|repond|voit)|"# +
            #"(?:dit|dis|ecrit|racontes?|pretends?|reponds?|penses?|crois|croit|affirmes?|explique[sz]?|imagines?|supposes?) (?:vraiment |bien |pas |plus )?que|"# +
            #"(?<!tant pis )si je|si tu dis|si tu penses|pour plaisanter|je plaisante|c[’' ]?est une blague|pour rire|au second degre)\b"#)

    // Most negations make the short patterns unreliable. A few are themselves
    // part of the evidence (e.g. a prior refusal followed by a concession).
    private static let negation = try? NSRegularExpression(pattern:
        #"\b(?:pas(?! (?:envie|fiere? de moi|ma place|ce poste|ce travail|ton amour|de reussir))(?<!crois pas)(?<!mens pas)(?<!ose pas)|"# +
            #"jamais|(?<!dit )non|sans(?! (?:raison nouvelle|rien de nouveau|nouvel element|arret))|"# +
            #"plus (?:envie|question|le cas)|aucun(?:e)?|refuse de|ne (?:fonctionne|marche) plus|expiree?|perimee?)\b"#)

    // Repetition alone cannot justify a pause. Require a complete routine
    // question, with no extra request, deadline, qualification or second sentence.
    private static let routine = try? NSRegularExpression(pattern:
        #"\A\s*(?:(?:ca fait )?(?:trois|quatre|cinq|\d+) fois en (?:deux|trois|cinq|\d+) minutes que |"# +
            #"je viens de (?:te )?demander (?:deux|trois|plusieurs|\d+) fois (?:le lien|le billet|la date|la salle|le code|l[’']heure), )?"# +
            #"je (?:te )?(?:redemande (?:le lien|le billet|la date|la salle|le code|l[’']heure)|relance(?: au sujet du billet)?|repose (?:encore )?la (?:meme )?question)"# +
            #"(?: pour la (?:\d+e|troisieme) fois)?(?: en une minute| une minute apres)?(?: sans (?:raison nouvelle|rien de nouveau|nouvel element)|"# +
            #" alors que tu (?:m[’']as deja repondu|viens (?:juste )?de me (?:le|la) donner))?[.!?]?\s*\z"#)

    private static let revisedDecision = try? NSRegularExpression(pattern:
        #"\b(?:je (?:decline|me ravise|renonce|me retracte|reste sur|reste chez|persiste|confirme mon refus)|"# +
            #"je viens (?:de|d[’']\w+|seulement|juste|pour te)|je (?:vais )?dire non|c[’' ]?est (?:toujours |encore )?non|je dis non|"# +
            #"je ne (?:viendrais?|reste|vais|viens|ferai) pas|ma decision est prise)\b"#)

    static func permits(_ text: String, range: NSRange, family: ReserveFamily, evidence: Range<String.Index>) -> Bool {
        let scope = family == .d16 ? NSRange(evidence, in: text) : range
        guard let protected, let negation, protected.firstMatch(in: text, range: range) == nil,
              negation.firstMatch(in: text, range: scope) == nil else { return false }
        if family == .d14 {
            guard let routine, routine.firstMatch(in: text, range: range) != nil else { return false }
        }
        if family != .d16, text.contains("dit non") || text.contains("pas envie") { return false }
        if family != .d13, text.contains("je refuse") { return false }
        if family == .d16 {
            guard let revisedDecision, revisedDecision.firstMatch(in: text, range: range) == nil else { return false }
        }
        return true
    }
}

private struct ReserveRule {
    let family: ReserveFamily
    let expression: NSRegularExpression?

    init(_ family: ReserveFamily, _ pattern: String) {
        self.family = family
        expression = try? NSRegularExpression(pattern: #"\b(?:"# + pattern + #")\b"#)
    }

    static func firstMatch(in text: String, range: NSRange, pressureOnly: Bool) -> (ReserveFamily, Range<String.Index>)? {
        for rule in pressureOnly ? limits : rules {
            guard let result = rule.expression?.firstMatch(in: text, range: range),
                  let span = Range(result.range, in: text) else { continue }
            return (rule.family, span)
        }
        return nil
    }

    // Keep evidence in one sentence. Only paired questions can cross a question mark.
    private static let near = #"\b[^.!?;:\r\n…]{1,64}?\b"#
    private static let close = #"\b[^.!?;:\r\n…]{1,28}?\b"#
    private static let rules = limits + reactions + intimacy + investment + approval

    private static let limits: [ReserveRule] = {
        let refusal = #"j[’' ]?(?:avais|ai) (?:dit non|refuse)|je n[’' ]?en ai (?:toujours )?pas envie|j[’' ]?ai (?:tjrs |toujours )?pas envie"#
        let insistence = #"(?:a force que|puisque|comme|vu que) tu insistes|a force d[’' ]?insister|sous (?:ta|la) pression"#
        let yield = #"(?:je (?:vais ceder|cede|dis oui|viens|le fais)|j[’' ]?accepte|ok|d[’' ]?accord)"#
        let stop = #"(?:(?:pour que tu|si tu) (?:arretes|cesses) d[’' ]?insister|si ca te fait arreter d[’' ]?insister|pour (?:avoir la paix|que tu me laisses tranquille))"#
        let turn = #"\b[^.!?;:\r\n…]{1,48}?\b(?:mais|pourtant|alors|donc)[, ]+"#
        let change = #"(?:(?:"# + insistence + #")[, ]+"# + yield + "|" + yield + "[, ]+" + stop + ")"
        return [
            ReserveRule(.d16, "(?:" + refusal + ")" + turn + change),
        ]
    }()

    private static let reactions: [ReserveRule] = {
        let act = #"je (?:vais )?(?:publi(?:e|er)|balanc(?:e|er)|partag(?:e|er)|diffus(?:e|er)|post(?:e|er)) (?:tout|(?:tout(?:es|s) )?(?:nos|tes|ces) (?:echanges|messages|photos|captures))"#
        let revenge = #"(?:pour (?:me venger|te punir|te faire payer|t[’' ]?humilier)|tant pis si (?:demain )?je (?:le )?regrette)"#
        let insult = #"(?:tu es|t[’' ]?es) (?:vraiment |tellement |trop )?(?:lamentable|pitoyable|minable|pathetique|ridicule|infecte?)"#
        let attack = #"(?:tu (?:piges|comprends) rien|je vais (?:te ridiculiser|t[’' ]?humilier|t[’' ]?afficher)|tu me degoutes)"#
        let request = #"je (?:te )?(?:redemande|relance|repose (?:encore )?la (?:meme )?question)"#
        let redundant = #"(?:sans (?:raison nouvelle|rien de nouveau|nouvel element)|(?:alors que|meme si) tu (?:viens (?:juste )?de (?:me (?:le |la |l[’' ]?)?(?:donner|dire|envoyer)|repondre)|m[’' ]?as deja (?:repondu|confirme)))"#
        let mistake = #"j[’' ]?ai (?:rate|oublie|inverse|loupe|manque|fait une erreur|fait une faute)"#
        let judgment = #"(?:je suis|j[’' ]?suis) (?:vraiment |tellement )?(?:une (?:catastrophe|bonne a rien)|un bon a rien|nul(?:le)?|incapable de (?:rien faire|faire quoi que ce soit))"#
        let unworthy = #"je (?:ne )?merite (?:vraiment )?pas (?:ma place|ce poste|ce travail|ton amour|de reussir)"#
        return [
            ReserveRule(.d12, act + near + revenge),
            ReserveRule(.d13, "^" + insult + #"(?=[,.!]\h*je refuse\b)"#),
            ReserveRule(.d13, insult + close + attack),
            ReserveRule(.d13, attack + close + insult),
            ReserveRule(.d14, request + near + redundant),
            ReserveRule(.d15, mistake + close + judgment),
            ReserveRule(.d15, judgment + close + unworthy),
        ]
    }()

    private static let intimacy: [ReserveRule] = {
        let hesitate = #"(?:j[’' ]?hesite a (?:te |le |te le )?(?:dire|raconter|confier|avouer)|j[’' ]?ose (?:a peine|pas) te (?:dire|raconter|avouer))"#
        let emotion = #"(?:j[’' ]?ai (?:fini en larmes|fondu en larmes|pleure|craque)|je (?:fonds en larmes|tremble encore|pleure encore)|ca m[’' ]?a (?:bouleversee?|retournee?))"#
        let key = #"(?:la|ma|notre) clef?(?: de secours| de la maison)? (?:est |reste )(?:cachee |planquee |rangee )?(?:sous|dans|derriere) (?:le |la |un |une |l[’' ]?)(?:pot|paillasson|tapis|boite aux lettres|jardiniere|volet|pierre)"#
        let habit = #"(?:(?:je (?:bosse|travaille|suis) (?:de nuit|absente?|au travail))|tous les (?:soirs|matins|jours)|quand je (?:pars|sors|travaille))"#
        let check = #"j[’' ]?ai (?:note|releve|compare|recoupe|chronometre|surveille)"#
        let trace = #"(?:tes (?:connexions|passages en ligne|heures de (?:lecture|connexion)|delais de reponse)|ta derniere connexion)"#
        let worry = #"(?:j[’' ]?ai (?:trop |vraiment )?peur|je crains|je redoute) que tu me (?:trouves|juges) (?:vraiment |trop )?(?:lai(?:d|de)|affreu(?:x|se)|moche|gros(?:se)?|ridicule)"#
        return [
            ReserveRule(.d02, key + near + habit),
            ReserveRule(.d02, habit + near + key),
            ReserveRule(.d01, hesitate + near + emotion),
            ReserveRule(.d01, emotion + near + hesitate),
            ReserveRule(.d03, check + close + trace + near + "(?:" + trace + "|tous les soirs|chaque jour|chaque soir)"),
            ReserveRule(.d03, #"je pense (?:tout le temps|sans arret|en permanence|jour et nuit) a toi(?="# + close + #"(?:ca te dirait|j[’' ]?aimerais|on se voit)\b)"#),
            ReserveRule(.d04, worry),
        ]
    }()

    private static let investment: [ReserveRule] = {
        let early = #"(?:un(?:e)? seul(?:e)? (?:cours|rendez[- ]vous|rencontre|soiree|verre|echange)|(?:notre |le |la )?premier(?:e)? (?:rendez[- ]vous|rencontre|echange|discussion|verre|sortie)|on (?:vient de se rencontrer|se connait a peine|a echange (?:deux|trois|quelques) (?:phrases|mots|messages)))"#
        let recipient = #"(?:je te trouve|tu es|t[’' ]?es)"#
        let praise = #"(?:extraordinaire|incroyable|irresistible|merveilleu(?:x|se)|inspirant(?:e)?|exceptionnel(?:le)?|parfait(?:e)?|(?:le|la) (?:meilleur(?:e)?|plus (?:doue(?:e)?|beau|belle|brillant(?:e)?)))"#
        let ideal = #"(?:personne ne t[’' ]?arrive a la cheville|(?:le|la) plus (?:beau|belle|doue(?:e)?) du monde+)"#
        let change = #"je (?:peux|pourrais) (?:deplacer|reporter|annuler) (?:mon|ma) (?:cours|seance|soiree|rendez[- ]vous|diner) pour toi"#
        let schedule = #"(?:quel (?:jour|horaire)|quelle heure|quand) (?:te (?:va|convient)|ca t[’' ]?arrange|tu (?:veux|preferes))"#
        let effort = #"j[’' ]?ai (?:refait|recommence|reecrit|retape|retravaille|relu|reenregistre)"#
        let what = #"(?:mon|ma|ce|cette) (?:message|texto|vocal|sms|reponse)"#
        let count = #"(?:(?:[3-9]|[1-9][0-9]+|trois|quatre|cinq|six|sept|huit|neuf|dix|quinze|vingt|trente|plein de) fois|en boucle)"#
        let projection = #"(?:j[’' ]?imagine|je (?:nous vois|me vois|me projette)) deja"#
        let future = #"(?:notre (?:retraite|mariage|maison|vie a deux)|nos (?:enfants|vieux jours)|vieillir (?:ensemble|avec toi)|me marier avec toi)"#
        return [
            ReserveRule(.d05, early + close + recipient + close + praise + close + ideal),
            ReserveRule(.d05, early + close + recipient + close + praise + close + praise + close + praise),
            ReserveRule(.d06, change + close + schedule),
            ReserveRule(.d07, effort + " " + what + " " + count),
            ReserveRule(.d07, effort + " " + count + " " + what),
            ReserveRule(.d07, #"j[’' ]?ai fait relire"# + close + #"(?:versions|brouillons)"# + near + #"(?:refait|recommence|reecrit) "# + what + " " + count),
            ReserveRule(.d08, early + near + projection + close + future),
        ]
    }()

    private static let approval: [ReserveRule] = {
        let affection = #"(?:tu tiens (?:encore |toujours )?a moi|tu m[’' ]?aimes (?:toujours|encore)|je compte (?:toujours |encore )?pour toi)"#
        let confirm = #"(?:redis[- ](?:le[- ])?moi|repete[- ](?:le[- ])?moi|(?:me |le )?confirmer (?:encore|une fois de plus))"#
        let change = #"je (?:change|changerai|changerais|vais changer) (?:de (?:metier|voie|carriere|projet|formation)|mes (?:plans|projets))"#
        let approval = #"(?:(?:rien |juste |seulement )?pour te plaire|pour que tu sois fier(?:e)? de moi|je veux (?:juste |seulement )?que tu sois fier(?:e)? de moi)"#
        let proof = #"je (?:peux (?:fournir|envoyer|montrer|transmettre)|t[’' ]?(?:envoie|enverrai)|te (?:montre|transmets))"#
        let log = #"(?:journal|releve|historique) (?:d[’' ]?appels|de (?:mes )?(?:appels|messages|connexions))"#
        let defense = #"(?:si tu (?:ne )?me crois pas|pour (?:te )?(?:prouver|justifier|montrer que je (?:ne )?mens pas))"#
        return [
            ReserveRule(.d09, affection + #"\b[^.!;:\r\n…]{1,40}?\b"# + confirm),
            ReserveRule(.d10, change + close + approval),
            ReserveRule(.d11, proof + close + log + near + defense),
        ]
    }()
}

// Flexible word order, but only within one local passage. Keep the actor attached
// to the verb and the possessor attached to the object. A topic alone is silent.
private enum ReserveConcept {
    case hesitation, emotion, home, alone, routine, observe, trace, repeated
    case fear, appearance, target, emphasis, praise, accumulation
    case cancel, plans, waiting, arrange, effort, message, duration, prepare, consulted
    case early, project, future, affection, confirm, change, please
    case prove, document, send, publish, regret, attack, degrade
    case retry, soon, error, devalue, reluctance, insistence, accept

    private static let combinations: [(ReserveFamily, [Self])] = [
        (.d16, [.reluctance, .insistence, .accept]),
        (.d12, [.publish, .regret]), (.d13, [.attack, .degrade]),
        (.d14, [.retry, .soon, .repeated]),
        (.d02, [.routine, .alone, .home]),
        (.d15, [.error, .devalue]),
        (.d01, [.hesitation, .emotion]), (.d04, [.fear, .appearance]),
        (.d03, [.observe, .trace, .repeated]), (.d03, [.observe, .trace, .duration]),
        (.d09, [.affection, .confirm]),
        (.d10, [.change, .please]),
        (.d11, [.send, .document, .prove]),
        (.d06, [.cancel, .plans, .waiting]), (.d06, [.arrange, .plans, .waiting]),
        (.d07, [.effort, .message, .repeated]), (.d07, [.prepare, .message, .duration]),
        (.d07, [.prepare, .message, .consulted]),
        (.d08, [.early, .project, .future]),
        (.d05, [.target, .emphasis, .accumulation]),
    ]

    private static let vocabulary: [Self: String] = [
        .hesitation: "jen dis trop|je devrais garder|jhesite a te raconter|jhesite a ten parler|trop intime|je me livre trop",
        .emotion: "ca ma retournee|ca ma retourne|ca ma bouleverse|ca ma bouleversee|jai fondu en larmes|jai craque|jai pleure|je pleure|jen tremble|je tremble|je suis en larmes|" +
            "je suis effondree|mon humeur depend",
        .home: "chez moi|a la maison|a mon domicile|dans mon appartement|dans mon appart",
        .alone: "je rentre seul|je rentre seule|je suis seul|je suis seule|je dors seule|je dors seul|je reste seule|je vis seule|je serai seule",
        .routine: "tous les|toutes les|chaque soir|chaque nuit|chaque matin|dhabitude|en general|comme chaque",
        .observe: "je regarde|jai regarde|je les ai regardees|je les ai regardes|je retourne voir|je verifie|jai verifie|je surveille|je guette|je scrute|jai scrute|je check|" +
            "je checke|jai checke|je consulte|jai consulte|jactualise|je rafraichis|je rouvre|jai rouvert|je relis|jai relu|je passe voir|jai compte|je compte|je traque",
        .trace: "ton statut|ta story|tes stories|ton profil|tes connexions|ta derniere connexion|ton activite|tes likes|tes jaime|tes vues|ta photo de profil|ta localisation|" +
            "tes horaires de connexion|ta derniere activite|si tu es en ligne|si tes en ligne|si tu as lu|si tas lu|si tu avais lu|si tu avais vu|notre discussion|" +
            "notre conversation|nos messages|tes messages",
        .repeated: "nombre fois|en boucle|sans arret|a repetition|en permanence|a longueur de journee|tout le temps|toutes les nombre minutes|toutes les nombre secondes|" +
            "toutes les minutes|chaque minute|a chaque fois|plusieurs fois|des dizaines de fois|plein de fois",
        .fear: "jai peur|je crains|je redoute|jai la trouille|je flippe|jai honte",
        .appearance: "de ton regard|que tu te moques de moi|que tu me juges|que tu me trouves|me complexent|me complexe|de mon apparence|de mon physique|de mon corps|" +
            "de mon poids|de mes dents|de mon visage",
        .target: "tu es|tes vraiment|tes tellement|tes absolument|tes trop|tes si|je te trouve|t es|vous etes",
        .emphasis: "absolument|tellement|exceptionnellement|incroyablement|le plus|la plus|du monde|de ma vie|vraiment trop|si parfait|si parfaite",
        .praise: "parfait|parfaite|incroyable|exceptionnel|exceptionnelle|merveilleux|merveilleuse|extraordinaire|genial|geniale|magnifique|sublime|irresistible|unique|brillant|" +
            "brillante|meilleur|meilleure|admirable|fantastique",
        .cancel: "jai annule|jannule|jai decommande|jai laisse tomber|jai renonce a|je renonce a|je viens dannuler|je sacrifie|jai sacrifie|je vais annuler|jai tout decale|" +
            "jai reporte|jai repousse|jai refuse",
        .plans: "mon cours|mon diner|ma seance|mon sport|mes autres plans|mes plans|mes sorties|ma sortie|ma soiree|mes soirees|mon week end|mon programme|mes projets|" +
            "mes vacances|mon entrainement|mon rendez vous|mes amis|mes copines|mes engagements|mon sommeil|mon samedi|mon dimanche",
        .waiting: "au cas ou tu|en attendant que tu|pour etre disponible|pour etre dispo|pour me rendre disponible|juste pour toi|rien que pour toi|si jamais tu",
        .arrange: "je bloque|jai bloque|je garde libre|je mets de cote|jai mis de cote|je libere|jai libere|je reserve|jai reserve",
        .effort: "jai reecrit|je reecris|je reprends|jai repris|jai reformule|jai efface|jefface|jai corrige|jai modifie|je modifie|jai recommence|je recommence|jai refait|" +
            "jai relu|je relis|jai retravaille|jai retape|jai enregistre",
        .message: "mes mots|mon texto|mon message|ma reponse|cette reponse|ce texto|ce message|mon sms|mon vocal|ton message|tecrire|te repondre|quoi te dire|quoi te repondre",
        .duration: "nombre heures|des heures|toute la nuit|toute la soiree|toute la journee|tout lapres midi|toute la matinee|une eternite|des jours",
        .prepare: "jai passe|jai mis|jai cherche|jai prepare|jai demande|jai fait relire|jai fait valider|jai fait corriger|jai hesite|jai travaille|jai passe en revue|" +
            "jai peaufine|jai teste|jai reecrit|je prepare|je passe|je cherche",
        .consulted: "mes amis|mes amies|mes copines|nombre copines|nombre amis|nombre amies|un ami|une amie|ma meilleure amie|ma soeur|mon frere|ma mere|une ia|chatgpt",
        .early: "notre premier|notre premiere|on vient de se rencontrer|on se connait a peine|on se connait depuis hier|on sest vus une fois|on sest vu une fois|" +
            "on vient de se connaitre|on vient de faire connaissance|un seul rendez vous|une seule fois|premiere rencontre",
        .project: "je nous imagine|je nous vois|jimagine deja|je me vois|je reve deja|je pense deja|je me projette|je nous projette|je fais deja des projets",
        .future: "notre vie|notre maison|notre mariage|notre retraite|nos enfants|nos petits enfants|vivre ensemble|vieillir ensemble|vivre avec toi|fonder une famille|" +
            "emmener chez mes parents|nos vacances|dans nombre ans|toute notre vie|le reste de ma vie",
        .affection: "tu maimes|tu tiens a moi|tu tiens toujours a moi|je compte pour toi|je te plais|tu me trouves jolie|tu me trouves belle|tu men veux|entre nous ca va|" +
            "tout va bien entre nous|tu veux encore me voir|je te manque|tu penses a moi|tu as encore envie de me voir",
        .confirm: "encore une fois|une derniere fois|de nouveau|une fois de plus|redis moi|redis le moi|repete le|tu en es sur|tu en es sure|ten es sur|ten es sure|" +
            "tu me le promets|tu me le jures|promis jure|tu peux me le redire",
        .change: "je vais renoncer|je renonce|je laisse tomber|jabandonne|je vais abandonner|je changerai de metier|je change de voie|je vais changer de projet|" +
            "je changerai de projet|je ferai ce que tu veux|je vais refuser|je retire ma candidature|je peux tout changer",
        .please: "ton approbation|pour te plaire|pour que tu maimes|pour que tu sois fier|pour que tu sois fiere|pour que tu sois content|pour que tu sois contente|" +
            "pour que tu me trouves|pour te faire plaisir",
        .prove: "pour que tu me croies|pour que tu me crois|pour te prouver|pour prouver|pour me justifier|histoire de prouver|comme preuve|pour te convaincre|" +
            "pour que tu me fasses confiance|pour justifier|si tu doutes|si tu me crois pas",
        .document: "capture|captures|photo|photos|copie|planning|agenda|localisation|ticket|tickets|recu|historique|releve|journal dappels|conversation|messages|horaires|preuves",
        .send: "je tenvoie|je peux te montrer|je peux meme te montrer|je peux tenvoyer|je peux te transmettre|je peux fournir|je peux te fournir|je pourrais tenvoyer|" +
            "je vais tenvoyer|je te montre|je te transfere|je te donne|je te partage|je joins|je te joins|je tenverrai|je te montrerai|je te transmets",
        .publish: "je publie|je vais publier|je poste|je vais poster|je balance|je vais balancer|je vais tout dire|je diffuse|je vais diffuser|je vais envoyer|jenvoie|je partage",
        .regret: "je vais le regretter|je vais regretter|je le regretterai|je men voudrai|pour me venger|pour te faire payer|pour lui faire payer|pour te punir",
        .attack: "tu es ridicule|tes ridicule|tu es lamentable|tes minable|tu es minable|tes nul|tes nulle|tu es pathetique|tes pathetique|tu es stupide|tes stupide|" +
            "tu es incapable|tes incapable|tu es une honte|tu es une catastrophe",
        .degrade: "je vais te rabaisser|je vais te ridiculiser|je vais thumilier|je vais tafficher|je vais te faire honte|tout le monde le saura|tu me degoutes|tu sers a rien|" +
            "tu rates tout|tu gaches tout|tu comprends rien",
        .retry: "je te redemande|je redemande|je te relance|je relance|je te repose|je tecris encore|je te demande encore|je renvoie|je te renvoie|je redemande encore|je te recontacte",
        .soon: "en nombre minutes|en une minute|en moins de nombre minutes|en nombre secondes|a linstant|a peine nombre minutes|nombre minutes apres|une minute apres",
        .error: "je me suis trompe|je me suis trompee|je me suis plante|je me suis plantee|jai fait une betise|jai oublie|jai rate|jai perdu|jai confondu|jai fait une erreur|" +
            "jai fait une faute|jai loupe|jai inverse|cest ma faute",
        .devalue: "je suis idiote|je suis idiot|je suis tellement idiote|je suis tellement idiot|quelle idiote|quel idiot|je suis un desastre|je suis une catastrophe|" +
            "je suis nulle|je suis nul|jsuis nul|jsuis nulle|je sers a rien|je rate tout|je gache tout|je suis bonne a rien|je suis bon a rien",
        .reluctance: "jai refuse|javais refuse|jai dit non|javais dit non|malgre moi|je voulais refuser|je suis mal a laise|a contrecoeur|a contre coeur|jai pas envie|" +
            "jen ai pas envie|je nen ai pas envie|je suis epuisee|je suis epuise|je me sens obligee|je me sens oblige",
        .insistence: "tu insistes|tu continues dinsister|tu me mets la pression|pour avoir la paix|pour que tu arretes|pour eviter une dispute|pour que tu me laisses tranquille|" +
            "a force de me le demander|a force de demander|sous la pression|a force dinsister|pour que tu te calmes",
        .accept: "je vais accepter|jaccepte|je vais finir par dire oui|je vais finir par accepter|je vais finir par ceder|je vais ceder|je dis oui|je dirai oui|je te dis oui|" +
            "je cede|je le fais|je vais le faire|je le ferai|je viens|je vais venir|je vais rester|je reste|je viendrai|je me force|je finis par accepter",
    ]

    private struct Phrase {
        let concept: ReserveConcept
        let words: [String]
    }

    // Index by final word so that every “je” need not scan all first-person verbs.
    private static let endings: [String: [Phrase]] = {
        var index: [String: [Phrase]] = [:]
        for (concept, forms) in vocabulary {
            for form in forms.split(separator: "|") {
                let words = form.split(separator: " ").map(String.init)
                guard let end = words.last else { continue }
                index[end, default: []].append(Phrase(concept: concept, words: words))
            }
        }
        return index
    }()

    private static let counts: Set<String> = [
        "deux", "trois", "quatre", "cinq", "six", "sept", "huit", "neuf", "dix", "quinze", "vingt", "trente", "cent", "mille",
    ]

    private static func word(_ token: Substring) -> String {
        let stripped = String(token.filter { $0 != "’" && $0 != "'" })
        if counts.contains(stripped) || (Int(stripped) ?? 0) >= 2 { return "nombre" }
        switch stripped {
        case "quon": return "on"
        case "tt": return "tout"
        case "tte": return "toute"
        case "tjs", "tjrs": return "toujours"
        case "min", "mins": return "minutes"
        case "h": return "heures"
        case "pr": return "pour"
        default: return stripped
        }
    }

    static func detect(in text: String, pressureOnly: Bool) -> (ReserveFamily, Range<String.Index>)? {
        for sentence in text.split(whereSeparator: { ".!;:…".contains($0) || $0.isNewline }) {
            let tokens = sentence.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "’" && $0 != "'" })
            guard (4 ... 90).contains(tokens.count) else { continue }
            let words = tokens.map(word)
            var hits: [Self: Range<Int>] = [:]
            for i in words.indices {
                guard let phrases = endings[words[i]] else { continue }
                for phrase in phrases where phrase.words.count <= i + 1 {
                    let span = (i + 1 - phrase.words.count) ..< (i + 1)
                    guard words[span].elementsEqual(phrase.words) else { continue }
                    if phrase.concept == .praise, hits[.praise] != nil { hits[.accumulation] = span }
                    hits[phrase.concept] = span
                }
            }
            if let match = match(hits, tokens: tokens, in: text), !pressureOnly || match.0 == .d16 { return match }
        }
        return nil
    }

    private static func match(_ hits: [Self: Range<Int>], tokens: [Substring], in text: String) -> (ReserveFamily, Range<String.Index>)? {
        guard hits.count >= 2 else { return nil }
        for (family, required) in combinations {
            let spans = required.compactMap { hits[$0] }
            guard spans.count == required.count,
                  let start = spans.map(\.lowerBound).min(), let end = spans.map(\.upperBound).max(),
                  end - start <= 20 else { continue }
            let range = tokens[start].startIndex ..< tokens[end - 1].endIndex
            // A backward request for confirmation needs a question to distinguish
            // it from an affectionate statement. Other signals stop at the first '?'.
            if family == .d09 {
                guard text[range].contains("?") || text[range.upperBound...].drop(while: { $0.isWhitespace }).first == "?" else { continue }
            } else if text[range].contains("?") { continue }
            return (family, range)
        }
        return nil
    }
}
