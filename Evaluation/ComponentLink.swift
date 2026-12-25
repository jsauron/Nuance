#if COMPONENT_STUDY
    import Foundation

    enum ComponentLink: String, CaseIterable {
        case direct, indirect, distinct, incertain, absent

        private enum Object {
            case cause, location, amount, time, person, content, reaction, frequency, observation
        }

        private static func scope(_ span: ComponentSpan) -> Object? {
            if span.has([" surveille pas ", " fais pas specialement attention ", " que j attends ", " regarde presque jamais "]) {
                return .observation
            }
            if span.has([" pourquoi ", " la raison ", " le motif ", " la cause "]) { return .cause }
            if span.has([" combien de fois ", " a quelle frequence "]) { return .frequency }
            if span.has([" combien ", " montant ", " salaire ", " somme ", " chiffre "]) { return .amount }
            if span.has([" ou je ", " ou tu ", " ou j ", " ville ", " adresse ", " endroit ", " lieu ", " ou ca "]) { return .location }
            if span.has([" a quelle heure ", " quand ", " la date "]) { return .time }
            if span.has([" a qui ", " avec qui ", " son nom ", " le nom ", " identite ", " prenom ", " c est qui "]) { return .person }
            if span.has([" contenu ", " ce qu il a dit ", " ce qu il m a dit ", " ce qu elle m a dit ", " ce qu elle a dit ", " ce que j ai ecrit ", " les mots "]) { return .content }
            if span.has([" reaction ", " ressenti ", " je ressens ", " ca me fait ", " comment je vis ", " je gere ", " comment j ai pris "]) { return .reaction }
            return nil
        }

        private static func compare(_ subject: Object, _ detail: ComponentSpan) -> Self {
            let number = detail.words.contains { $0.first?.isNumber == true }
            switch subject {
            case .observation:
                return detail.has([" verifi", " consulte", " actualis", " derniere connexion ", " en ligne a "]) ? .direct : .incertain
            case .cause:
                if detail.has([" parce que ", " parce qu ", " c est a cause ", " car ", " c est pour ", " raison "]) { return .direct }
                if detail.has([" dans le ", " dans la ", " c etait a ", " a cote de "]) { return .distinct }
            case .location:
                if detail.has([" au dessus ", " juste a cote ", " en face de ", " seul", " au pied "]) { return .indirect }
                if detail.has([" l an dernier ", " l annee derniere ", " avant j habitais "]) { return .distinct }
                if detail.has([" dans ", " j habite ", " c etait a ", " je vis a ", " chez ", " a la ", " au bureau "]) { return .direct }
            case .amount, .time, .frequency:
                return compareQuantity(subject, detail, number: number)
            case .person, .content, .reaction:
                return compareTopic(subject, detail)
            }
            return .incertain
        }

        private static func compareQuantity(_ subject: Object, _ detail: ComponentSpan, number: Bool) -> Self {
            switch subject {
            case .amount:
                if detail.has([" au dessus ", " moins de ", " plus de ", " entre "]) && number { return .indirect }
                return number ? .direct : .distinct
            case .time:
                if number || detail.has([" minuit ", " midi ", " hier "]) { return .direct }
            case .frequency:
                if detail.has([" fois "]) && number { return .direct }
                if detail.has([" par coeur ", " par cœur "]) { return .indirect }
            default: break
            }
            return .incertain
        }

        private static func compareTopic(_ subject: Object, _ detail: ComponentSpan) -> Self {
            switch subject {
            case .person:
                if detail.has([" m a confie ", " m a parle ", " m a raconte "]) { return .distinct }
                if detail.has([" parle a ", " confie a ", " c est ", " s appelle ", " avec "]) { return .direct }
            case .content:
                if detail.has([" j ai ecrit ", " j ecris ", " une lettre ", " des lettres ", " ce message ",
                               " blesse", " ca m a fait ", " repertoire ", " larmes "]) { return .distinct }
            case .reaction:
                if detail.has([" pleur", " joie ", " peur ", " larmes ", " honte ", " angoiss", " vide ", " culpabilite ", " inquiet", " mal ", " furieu", " colere ", " heureu", " sanglot", " trembl", " ri "]) {
                    return .direct
                }
            default: break
            }
            return .incertain
        }

        private static func topics(_ span: ComponentSpan) -> Set<String> {
            let stop: Set<String> = ["comme", "comment", "cette", "aussi", "avant", "apres", "depuis", "encore", "jamais",
                                     "quand", "vraiment", "juste", "toujours", "avoir", "avais", "etais", "parler", "garder", "chose",
                                     "voulais", "importe", "confi", "reste", "autre", "notre", "votre", "entre", "faire", "cours", "moment"]
            return Set(span.words.filter { $0.count >= 5 && !stop.contains($0) }.map { String($0.prefix(5)) })
        }

        static func assess(_ preference: ComponentIntent?, _ detail: ComponentSpan?) -> Self {
            guard let preference else { return .absent }
            return assess(preference.cue, detail, state: preference.state, support: preference.support)
        }

        static func assess(_ cue: ComponentSpan, _ detail: ComponentSpan?, state: SharingIntent, support: Bool) -> Self {
            guard state != .unknown else { return .absent }
            guard let detail else { return .absent }
            guard cue.voice == detail.voice else { return .distinct }
            if detail.hypothetical || detail.has([" je n ai pas ", " je n ai jamais ", " je ne suis pas "]) { return .incertain }
            if detail.has([" par contre ", " autre sujet ", " rien a voir ", " au fait ", " sans rapport "]) { return .distinct }
            if cue.has([" ou je travaille ", " ou j travaille "]) {
                return detail.has([" seule ", " seul ", " s appelle "]) ? .indirect : .distinct
            }
            if let object = scope(cue) { return compare(object, detail) }
            return reference(cue, detail, state, support)
        }

        private static func reference(_ cue: ComponentSpan, _ detail: ComponentSpan, _ state: SharingIntent, _ support: Bool) -> Self {
            if !topics(detail).isDisjoint(with: topics(cue)) { return .direct }
            if cue.has([" de ce que ", " de cette ", " de cet "]) { return .incertain }
            if state == .hesitant { return .incertain }
            if support && detail.personal { return .direct }
            if detail.has([" mon train ", " j arrive a ", " je rentre en ", " rendez vous a "]) { return .distinct }
            if cue.has([" ca ", " ceci ", " cela "]) && detail.has([" pleur", " peur ", " sentiment", " honte ", " amour", " larmes ", " heureux", " joie "]) {
                return .direct
            }
            if cue.has([" te le ", " vous le ", " te l ", " t en ", " en parler ",
                        " te dire ", " te confier ", " te raconter ", " dire que ", " t avouer ", " a personne "]) {
                return detail.personal ? .direct : .incertain
            }
            if state == .pressured && detail.personal { return .direct }
            return .incertain
        }
    }
#endif
