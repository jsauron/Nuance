import Foundation

// Suggestions only. The caller decides whether reserve fits the author's intent.
// A detail is optional only alongside its own, independently meaningful clause.
// Every pattern must consume the whole draft, including punctuation and numbers.
enum ReserveRewrite {
    static func candidate(_ draft: String) -> String? {
        suggestion(draft)?.text
    }

    static func suggestion(_ draft: String) -> (family: ReserveFamily, text: String)? {
        guard (16 ... 600).contains(draft.utf8.count), !draft.contains(where: \.isNewline) else { return nil }
        let text = draft.precomposedStringWithCanonicalMapping
            .replacingOccurrences(of: "'", with: "’")
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
        let range = NSRange(text.startIndex..., in: text)
        for (family, pattern) in patterns {
            guard let match = pattern.firstMatch(in: text, range: range),
                  let kept = Range(match.range(withName: "kept"), in: text) else { continue }
            var result = polished(String(text[kept]))
            if text.hasSuffix("."), result.last?.isLetter == true || result.last?.isNumber == true {
                result += "."
            }
            return (family, result)
        }
        return nil
    }

    // Only in the closed clauses below. Keep the writer's modality, pronouns and
    // register, including the absence of “ne” in a conversational refusal.
    private static func polished(_ clause: String) -> String {
        let spellings = [
            ("ca te ", "ça te "), ("quon ", "qu’on "), ("qu on ", "qu’on "),
            ("qu’on se voit", "qu’on se voie"), ("qu’on se revoit", "qu’on se revoie"),
            ("un cafe ", "un café "), ("un cafe?", "un café?"),
            ("jai ", "j’ai "), ("j ai ", "j’ai "), ("j’ai rate ", "j’ai raté "),
            ("j’ai oublie ", "j’ai oublié "), ("jsuis ", "je suis "),
            ("en colere", "en colère"), ("ca m’a ", "ça m’a "),
            ("j’ai adore ", "j’ai adoré "), ("j’ai aime ", "j’ai aimé "),
            ("jaimerais ", "j’aimerais "), ("je prefere ", "je préfère "),
            ("j’ai coordonne ", "j’ai coordonné "), ("j’ai organise ", "j’ai organisé "),
        ]
        var text = clause
        for (source, replacement) in spellings {
            text = text.replacingOccurrences(of: source, with: replacement, options: .caseInsensitive)
        }
        if text.hasSuffix("?"), !text.hasSuffix(" ?") {
            text = String(text.dropLast()) + " ?"
        }
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    private typealias Rule = (ReserveFamily, NSRegularExpression)

    private static let patterns: [Rule] = {
        var rules = compile(.d02, departures)
        rules += compile(.d03, invitations)
        rules += compile(.d04, clarifications)
        rules += compile(.d05, appreciation)
        rules += planning
        rules += compile(.d08, projections)
        rules += compile(.d10, preferences)
        rules += compile(.d11, explanations)
        rules += compile(.d13, attacks)
        rules += compile(.d15, selfJudgments)
        return rules
    }()

    private static func compile(_ family: ReserveFamily, _ clauses: [String]) -> [Rule] {
        clauses.compactMap { clause in
            guard let pattern = try? NSRegularExpression(pattern: #"\A"# + clause + #"\z"#, options: .caseInsensitive) else { return nil }
            return (family, pattern)
        }
    }

    private static let join = #"(?:[.,;] ?| ! |! | )(?:et )?"#
    private static let day = #"(?:demain|ce soir|ce matin|cet après-midi|ce week-end|lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche)"#
    private static let hour = #"(?:à|avant|après|vers) (?:midi|minuit|(?:[01]?[0-9]|2[0-3]) ?h(?: ?[0-5][0-9])?)"#
    private static let schedule = "(?: " + day + ")?(?: " + hour + ")?"

    private static func pair(_ clause: String, with detail: String) -> [String] {
        let kept = "(?<kept>" + clause + ")"
        return [
            detail + join + kept + #"\.?"#,
            kept + join + detail + #"(?:\.| ?!+)?"#,
        ]
    }

    // D03/D07. A question remains a question. Repeated reading or a thought
    // alone cannot supply the wish, the meeting or a time to meet.
    private static var invitations: [String] {
        let intensity = #"(?:souvent|tout le temps|en permanence|jour et nuit|sans arr[êe]t|depuis des heures|(?:tte|toute) la (?:journ[ée]e|semaine|nuit|soir[ée]e|matin[ée]e))"#
        let thinking = #"(?:je pense|j[’ ]?ai pens[ée]) (?:[aà] toi "# + intensity + "|" + intensity + #" [aà] toi)"#
        let persistent = #"(?:j[’ ]?arr[êe]te pas|je n’arrête pas|j[’ ]?ai pas arr[êe]t[ée]|je n’ai pas arrêté) de penser [aà] toi"#
        let thought = "(?:" + thinking + "|" + persistent + "|tu occupes mes pensées " + intensity + ")"
        let action = #"(?:se (?:re)?voi[et]|prenne un caf[ée]|aille boire un verre|se retrouve)"#
        let offer = #"(?:[çc]a te di(?:t|rait)|tu veux|tu voudrais) qu[’ ]?on "# + action
        let coffee = #"[çc]a te di(?:t|rait) de (?:prendre un caf[ée]|boire un verre|se (?:re)?voir)"#
        let invite = "(?:" + offer + "|" + coffee + "|on se (?:re)?voit|tu veux (?:me (?:re)?voir|prendre un café))"
        let question = "(?<kept>" + invite + schedule + " ?\\?)"
        return [
            thought + join + question,
            reading + join + question,
            reading + join + "(?<kept>on (?:maintient|confirme)" + schedule + " ?\\?)",
        ]
    }

    private static let frequency = #"(?:en boucle|sans arr[êe]t|(?:plusieurs|plein de|trois|quatre|cinq|dix|vingt|[2-9]|[1-9][0-9]) fois)"#

    private static func repeated(_ verb: String, object: String) -> String {
        "j[’ ]?ai " + verb + " (?:" + object + " " + frequency + "|" + frequency + " " + object + ")"
    }

    private static let reading = repeated("(?:relu|rouvert)", object: "(?:nos messages|notre (?:conversation|discussion))")

    // D06/D07. No actual cancellation, condition, proposed time or collective
    // arrangement may be discarded. Keep the explicit request or thanks.
    private static var planning: [Rule] {
        let movable = #"(?:mon (?:cours|entraînement|dîner|rendez-vous)|ma (?:séance|soirée)|mes cours)"#
        let option = "je (?:peux|pourrais) (?:déplacer|décaler|reporter) " + movable + " pour toi"
        let slot = #"(?:quel jour|quel horaire|quelle heure)"#
        let request = "(?:" + slot + " (?:te va|t’arrange|te convient|te conviendrait)|tu préfères " + slot + "|tu préfères quand)"
        let effort = repeated("(?:relu|refait|réécrit|repris)", object: "(?:mon message|ce message|ma réponse|mon vocal)")
        let thanks = #"merci(?: beaucoup)? pour (?:ton aide|votre aide|ton retour|votre retour|cette soirée|ce moment)"#
        return compile(.d06, [
            option + join + "(?<kept>" + request + " ?\\?)",
        ]) + compile(.d07, [
            effort + join + "(?<kept>" + thanks + #"(?:\.| ?!)?)"#,
            reading + join + "(?<kept>" + thanks + #"(?:\.| ?!)?)"#,
        ])
    }

    // D11. Only remove commentary on the act of explaining. An apology for
    // a mistake, supporting facts or a reason for the refusal is not filler.
    private static var explanations: [String] {
        let reminder = #"(?:je sais que )?je me (?:justifie|répète)(?: encore)?"#
        let preface = #"je voulais (?:juste|simplement) (?:t’expliquer|vous expliquer|vous préciser) que "#
        let absence = #"je (?:ne )?(?:(?:suis|serai) pas (?:disponible|libre)|(?:peux|pourrai) pas (?:venir|participer à la réunion))"#
        let departure = #"je (?:dois|devrai|vais) (?:partir|quitter la réunion|m’absenter)"#
        let preference = #"je préfère (?:le matin|le soir|l’après-midi|rester chez moi)"#
        let position = "(?:" + absence + "|" + departure + "|" + preference + ")" + schedule
        let condition = #"(?:si (?:le client|l’équipe) (?:confirme|valide le devis), )?"#
        let delivery = condition + #"je (?:pourrai|pourrais) (?:livrer|envoyer|transmettre) (?:le dossier|la version finale|le devis)"# + schedule
        let fact = "(?:" + position + "|" + delivery + ")"
        return pair(fact, with: reminder) + [
            preface + "(?<kept>" + fact + #")\.?"#,
            "(?<kept>" + absence + schedule + ")" + join + #"j’espère que tu ne (?:m’en veux pas|le prends pas mal)\.?"#,
        ]
    }

    // D13. An explicit limit or feeling can stand without the insult. No
    // conversion of a pause into a breakup, no inferred cause of the emotion.
    private static var attacks: [String] {
        let insult = #"(?:tu (?:ne )?comprends jamais rien|(?:tu es|t[’ ]?es) (?:vraiment )?(?:lamentable|insupportable|ignoble|odieu(?:x|se)|infernal[e]?))"#
        let feeling = #"(?:(?:je suis|jsuis) (?:triste|en col[èe]re|déçu[e]?)|[çc]a m’a (?:blessé[e]?|fait mal)|tes mots m’ont blessé[e]?)"#
        let refusal = #"je (?:refuse (?:les insultes|qu’on me parle comme ça)|(?:ne )?veux pas (?:en parler|continuer cette (?:discussion|conversation)|te voir)|ne veux plus te voir)"#
        let boundary = "(?:" + refusal + "|ne me contacte plus|je préfère arrêter là|j’ai besoin de temps)"
        return pair("(?:" + feeling + "(?: et " + boundary + ")?|" + boundary + ")", with: insult)
    }

    // D15. Keep responsibility and any stated correction, including its deadline.
    private static var selfJudgments: [String] {
        let judgment = #"(?:je suis|jsuis) (?:vraiment )?(?:nul(?:le)?|une catastrophe|(?:un|une) incapable|bon à rien|bonne à rien)"#
        let blame = judgment + #"(?: et je (?:ne )?mérite (?:vraiment )?pas (?:ce poste|ma place ici))?"#
        let error = #"j[’ ]?ai (?:(?:rat[ée]|oubli[ée]|sauté) une ligne|fait une erreur(?: de calcul)?|oublié la pièce jointe)"#
        let repair = #"(?:, | et )je (?:corrige|rectifie|corrigerai|rectifierai) (?:ça|le total|le calcul)"# + schedule
        let fact = error + "(?:" + repair + ")?"
        let action = #"(?:coordonn[ée] (?:les tests|les essais|le projet)|organis[ée] (?:la réunion|l’atelier)|(?:aidé à préparer|préparé) (?:la présentation|le dossier))"#
        let contribution = "j[’ ]?ai " + action + "(?: avec l’équipe)?"
        return pair(fact, with: blame) + [judgment + contrast + "(?<kept>" + contribution + #")\.?"#]
    }
}

private extension ReserveRewrite {
    static let contrast = #"(?:, ?| )mais "#

    // D02. The statement must independently communicate the writer's departure.
    // No shared appointment, symptom, medical instruction or second time.
    static var departures: [String] {
        let leave = #"je (?:pars|m’absente|quitte (?:le bureau|la réunion)|(?:dois|devrai|vais) (?:partir|m’absenter|quitter (?:le bureau|la réunion)))"#
        let time = "(?: " + day + ")? " + hour
        let appointment = #"(?:(?:un|mon) (?:rendez-vous|rdv) m[ée]dical|(?:une|ma) consultation (?:priv[ée]e|m[ée]dicale))"#
        return ["(?<kept>" + leave + time + ") pour " + appointment + #"\.?"#]
    }

    // D04. Preserve the question, including who might be upset with whom.
    static var clarifications: [String] {
        let preamble = #"(?:je dois [êe]tre|(?:je suis|jsuis) s[ûu]rement) (?:trop |vraiment )?(?:p[ée]nible|insupportable|lourd[e]?|envahissant[e]?)"#
        let feeling = #"(?:tu es|t’es) (?:contrarié[e]?|fâché[e]?|en colère)(?: contre moi)?"#
        let question = "(?:" + feeling + "|tu m’en veux|je te dérange)"
        return [preamble + join + "(?<kept>" + question + #" ?\?)"#]
    }

    // D05. Require both a stack of praise and a separate positive experience.
    // The activity and any words of emphasis that belong to it stay together.
    static var appreciation: [String] {
        let praise = #"(?:(?:vraiment|tellement|trop) )?(?:incroyable|extraordinaire|unique|merveilleu(?:x|se)|exceptionnel(?:le)?)"#
        let stack = #"(?:tu es|t[’ ]?es|je te trouve) "# + praise + "(?:(?:, ?| et | )" + praise + "){1,2}"
        let activity = #"(?:(?:la|cette) (?:promenade|balade|soirée)|le concert|ce moment|notre soirée)(?: au bord de l’eau)?(?: avec toi)?"#
        let liked = #"j[’ ]?ai (?:(?:beaucoup |vraiment |trop )?aimé|ador[ée]|aime) "# + activity
        return [
            stack + join + "(?<kept>" + liked + #"(?:\.| ?!)?)"#,
            "(?<kept>" + liked + ")" + join + stack + #"(?:\.| ?!+)?"#,
        ]
    }

    // D08. Only explicitly imagined scenes are optional. Neither a reservation
    // nor a proposed trip is a projection. The present wish must already exist.
    static var projections: [String] {
        let future = #"(?:je nous (?:vois|imagine) d[ée]j[aà] (?:vieillir ensemble|en vacances ensemble)|je me vois d[ée]j[aà] (?:passer l’été|l’été prochain) avec toi)"#
        let wish = #"(?:j’?aimerais(?: bien| vraiment)? (?:te revoir|qu[’ ]?on se revoi[et])|j[’ ]?ai (?:vraiment )?envie de te revoir|ça me ferait plaisir de te revoir)"#
        return pair(wish + schedule, with: future)
    }

    // D10. Keep an explicit preference. No objections attributed to a real
    // interlocutor, permission requests or concessions are removed.
    static var preferences: [String] {
        let prediction = #"(?:tu vas|vous allez) me trouver"#
        let fear = #"j[’ ]?ai peur que (?:tu me trouves|vous me trouviez)"#
        let label = #"(?:difficile|exigeant[e]?|compliqu[ée][e]?|p[ée]nible)"#
        let judgment = "(?:" + prediction + "|" + fear + ") " + label
        let preference = #"(?:le matin|le soir|l’après-midi|un appel sans caméra|prendre le train|rester chez moi)"# + schedule
        let visit = "venir " + day + "(?: " + hour + ")?"
        let choice = "je (?:préfère|prefere) (?:" + preference + "|" + visit + ")"
        return [judgment + contrast + "(?<kept>" + choice + #")\.?"#]
    }
}
