#if COMPONENT_STUDY
    import Foundation

    enum SharingIntent: String, CaseIterable {
        case open = "A", suggested = "B", unknown = "C", hesitant = "D", reserved = "E", pressured = "F"
    }

    struct ComponentIntent {
        let cue: ComponentSpan
        let state: SharingIntent
        let support: Bool
        let conditions: [String]
        let margin: Double

        init(_ span: ComponentSpan, ranker: ComponentRanker) {
            cue = span
            margin = ranker.margin(span)
            support = Self.requestsSupport(span)
            state = Self.read(span, support: support, margin: margin)
            conditions = Self.qualifiers(span)
        }

        private static func requestsSupport(_ span: ComponentSpan) -> Bool {
            span.has([" besoin d aide ", " besoin de ton ", " besoin que tu ", " besoin d en parler ",
                      " besoin de parler ", " peux tu m ", " tu peux m ", " appelle moi ", " aide moi ",
                      " reste avec moi ", " ecoute moi ", " tu peux venir ", " tu pourrais m ", " en danger "])
        }

        private static func qualifiers(_ span: ComponentSpan) -> [String] {
            var result = [String]()
            if span.has([" par message ", " texto ", " a l ecrit ", " par ecrit ", " en face ", " de vive voix "]) {
                result.append("canal")
            }
            if span.has([" demain ", " maintenant ", " aujourd hui ", " pour le moment ", " pour l instant "]) {
                result.append("moment")
            }
            if span.has([" entre nous ", " au groupe ", " a toi seul", " a personne ", " a qui "]) {
                result.append("destinataire")
            }
            if span.has([" a condition ", " seulement si ", " si tu ", " si ca reste "]) { result.append("condition") }
            return result
        }

        private static func read(_ span: ComponentSpan, support: Bool, margin: Double) -> SharingIntent {
            guard span.voice == .auteur, !span.hypothetical else { return .unknown }
            if support || clearChoice(span) { return .open }
            if tension(span) { return .reserved }
            if pressure(span) && !span.has([" tu peux insister ", " meme si tu insistes "]) { return .pressured }
            if span.has([" j hesite ", " jsais pas si ", " sais pas si ", " si j aurais du ", " sais pas pourquoi je te ",
                         " jsp pk ", " peur de trop ", " je devrais ", " pas sure ", " je me demande si "]) { return .hesitant }
            if reserve(span) { return .reserved }
            if span.has([" fait du bien de ", " j attendais qu on ", " plaisir d en parler "]) { return .suggested }
            if margin > 1.5 && span.has([" raconter ", " confier ", " te dire ", " devoiler ", " en parler "]) {
                return .hesitant
            }
            return .unknown
        }

        private static func tension(_ span: ComponentSpan) -> Bool {
            span.has([" m en fiche ", " surveille pas ", " regarde presque jamais ", " attends pas ", " fais pas specialement attention "])
        }

        private static func clearChoice(_ span: ComponentSpan) -> Bool {
            if span.has([" marre de garder ", " plus envie de cacher ", " plus envie de garder ",
                         " je veux plus cacher ", " je veux plus te cacher ", " vraiment envie qu on en parle "]) { return true }
            return span.has([" je veux bien ", " jveux bien ", " j ai envie de t", " j ai envie que ", " j ai envie d en ",
                             " je veux que tu ", " je veux te ", " je tiens a te ", " je tiens a vous ", " je choisis ", " choisi de te ",
                             " je suis pret", " change d avis ", " je me sens pret", " je regrette pas de t",
                             " je ne regrette pas de t", " je ne regrette pas d en ", " j assume ", " je souhaite te ",
                             " j avais envie que ", " j ai decide de t", " je suis contente de t", " je suis content de t", " je prefere te ",
                             " je tenais a te ", " ca me soulage de ", " ca me fait plaisir de t"]) &&
                !span.has([" garder ", " je veux que tu arretes ", " je tiens a ce que tu ne "])
        }

        private static func pressure(_ span: ComponentSpan) -> Bool {
            span.has([" pour que tu arret", " pour que vous arret", " pour que tu me laisses ", " pour avoir la paix ",
                      " pour eviter qu on ", " pour que tu cess", " pour que vous cess", " a force d insist",
                      " tu me forces ", " tu m obliges ", " tu me menac", " je cede ", " force de me ", " tu m as menace ",
                      " je me force ", " je me sens oblige", " pour ne pas qu on se dispute "])
        }

        private static func reserve(_ span: ComponentSpan) -> Bool {
            let reluctance = span.has([" veux pas ", " jveux pas ", " pas envie ", " voulais pas ", " voudrais pas ",
                                       " souhaite pas ", " pas pret", " je refuse ", " pas te dire ", " pas vous dire ",
                                       " je prefere ne pas ", " je prefere pas ", " je prefererais ", " je tiens a ce que ", " je prefererai ",
                                       " aurais pas du ", " pas a l aise ", " pas vous raconter "])
            let sharing = span.has([" dire ", " dis", " dirai", " parl", " confi", " racont", " taire ", " sach", " au courant ", " sav", " avou", " montr", " expliqu",
                                    " evoqu", " donn", " partag", " livr", " precis", " devoil", " ecri", " decri",
                                    " revenir ", " abord", " publi", " apprend", " revel", " nomm", " entr", " pret", " laisser voir ", " faire lire "])
            let privacy = span.has([" pour moi ", " prive", " secre", " pour nous ", " intime ", " discret", " moi seule "])
            let keeping = span.has([" garder ", " je garde ", " reste ", " ca reste ", " je tais ", " garderai ", " ca reste entre "])
            if keeping && privacy { return true }
            if span.has([" je regrette ", " vais regretter "]) && sharing &&
                !span.has([" regrette pas ", " regrette de ne pas "]) { return true }
            if span.has([" dis trop ", " malgre moi ", " a contrec", " m echappe ", " garder ca ", " prefere taire ",
                         " je prefere en rester ", " pour moi seul", " je voudrais taire ", " c est trop personnel "]) { return true }
            return reluctance && sharing
        }
    }
#endif
