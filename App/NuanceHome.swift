import SwiftUI
#if os(iOS)
import UIKit
#endif

#if os(iOS)
let nuanceBlue = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark
        ? UIColor(red: 0.31, green: 0.74, blue: 1, alpha: 1)
        : UIColor(red: 0, green: 0.29, blue: 0.69, alpha: 1)
})
#else
let nuanceBlue = Color.blue
#endif

private struct Canvas: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        ZStack {
            Color(white: scheme == .dark ? 0.045 : 0.98)
            RadialGradient(colors: [nuanceBlue.opacity(0.16), .clear],
                           center: .topTrailing, startRadius: 0, endRadius: 370)
        }.ignoresSafeArea()
    }
}

private struct ActionStyle: ButtonStyle {
    @Environment(\.colorScheme) private var scheme
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline).foregroundStyle(scheme == .dark ? Color.black : Color.white)
            .padding(.horizontal, 16).frame(maxWidth: .infinity, minHeight: 52)
            .background(nuanceBlue.gradient, in: Capsule())
            .overlay(Capsule().stroke(.white.opacity(0.28)))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

private enum Page: String, Identifiable {
    case setup = "Installer Nuance", privacy = "Tes messages", trial = "Essai privé"
    var id: String { rawValue }
}

struct NuanceHome: View {
    @State private var page: Page?
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 10) {
                    Image("NuanceMark").resizable().frame(width: 44, height: 44)
                        .clipShape(RoundedRectangle(cornerRadius: 11)).accessibilityHidden(true)
                    Text("Nuance").font(.title2.bold())
                    Spacer()
                    Button { page = .privacy } label: {
                        Image(systemName: "lock.shield").font(.title3).frame(width: 44, height: 44)
                            .background(.thinMaterial, in: Circle())
                    }.accessibilityLabel("Confidentialité")
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text("Être honnête,\n\(Text("sans tout dévoiler.").foregroundColor(nuanceBlue))")
                        .font(.system(.largeTitle, design: .serif, weight: .medium))
                        .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Text("Tu peux montrer ton intérêt et garder une part de mystère. Avant d’envoyer, le clavier Nuance t’aide à choisir ce que tu as envie de partager, et quand.")
                        .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                KeyboardDemo()
                VStack(alignment: .leading, spacing: 9) {
                    Text("Les repères du clavier").font(.headline)
                    ForEach([ReadingCue.neutral, .reserve, .shorten, .clarify, .pause], id: \.rawValue) { item in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("●").foregroundStyle(item.tint)
                            Text(item.rawValue).bold()
                            Text(item.explanation).foregroundStyle(.secondary)
                        }.font(.subheadline)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 16) {
                    Text("Dans tes conversations").font(.title2.bold())
                    Hint(icon: "text.cursor", title: "Écris comme d’habitude",
                         bodyText: "Dans Messages ou WhatsApp, sélectionne le passage à relire. Le clavier peut ne voir qu’un extrait autour du curseur.")
                    Hint(icon: "bubble.left.and.bubble.right", title: "Ajoute du contexte si tu veux",
                         bodyText: "Nuance ne voit pas la conversation. Touche la bulle pour ajouter des messages, préciser la relation et choisir ton intention. Pour une capture d’écran, ouvre Essai privé.")
                    Hint(icon: "hand.draw", title: "Accents et curseur",
                         bodyText: "Maintiens une lettre et glisse vers son accent. Maintiens la barre espace et glisse à gauche ou à droite pour déplacer le curseur.")
                    Hint(icon: "textformat.abc", title: "Corriger un mot",
                         bodyText: "Touche une suggestion pour compléter un mot. Pour remplacer un mot, sélectionne-le puis touche la correction.")
                    Hint(icon: "checkmark.circle", title: "Tu gardes le dernier mot",
                         bodyText: "Touche Nuance pour un conseil. Garde tes mots ou remplace la sélection si la proposition te convient. Rien ne part tout seul.")
                }
                Button { page = .privacy } label: {
                    Label("Comment tes messages restent privés", systemImage: "lock")
                        .font(.subheadline.weight(.medium)).foregroundStyle(nuanceBlue)
                }
                Text("Be honest. Keep some mystery.")
                    .font(.system(.title3, design: .serif)).foregroundStyle(nuanceBlue)
                    .frame(maxWidth: .infinity)
                Text("Say what you mean. Mean what you say.")
                    .font(.system(.footnote, design: .serif)).italic().foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
            }.frame(maxWidth: 550).padding(.horizontal, 20).padding(.top, 10)
        }
        .background(Canvas())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                Button { page = .setup } label: {
                    Label("Installer le clavier", systemImage: "keyboard")
                }.buttonStyle(ActionStyle())
                Button { page = .trial } label: {
                    Label("Essayer le clavier", systemImage: "arrow.right.circle")
                        .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                }
            }.padding(.horizontal, 20).padding(.top, 12)
                .background(.ultraThinMaterial)
        }
        .sheet(item: $page) { item in
            if item == .trial {
                SandboxView().overlay(alignment: .topTrailing) {
                    closeButton
                }
            } else {
                NavigationStack {
                    ScrollView {
                        if item == .setup {
                            SetupGuide { page = .trial }
                        } else {
                            PrivacyGuide()
                        }
                    }
                    .background(Canvas())
                    .navigationTitle(item.rawValue)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { closeButton } }
                }
            }
        }
        .tint(.primary)
    }
    private var closeButton: some View {
        Button { page = nil } label: {
            Image(systemName: "xmark").frame(width: 40, height: 40).background(.thinMaterial, in: Circle())
        }.accessibilityLabel("Fermer").padding(4)
    }
}

private struct Hint: View {
    let icon: String
    let title: String
    let bodyText: String
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).foregroundStyle(nuanceBlue).frame(width: 24).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(bodyText).font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct SetupGuide: View {
    let tryIt: () -> Void
    @Environment(\.openURL) private var openURL
    @State private var failed = false
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("1. Active Nuance").font(.title2.bold())
            Text("Choisis Nuance AZERTY, Nuance QWERTY ou les deux dans les réglages de clavier iOS. Tu peux laisser l’accès complet désactivé.")
            VStack(spacing: 12) {
                HStack {
                    Image(systemName: "keyboard")
                    Text("Claviers")
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(.secondary)
                }
                Divider()
                HStack {
                    Text("Nuance AZERTY")
                    Spacer()
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    Text("Activé").font(.caption).foregroundStyle(.green)
                }
            }.padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18))
                .accessibilityElement(children: .ignore).accessibilityLabel("Exemple de réglage, Nuance activé")
            Text("Illustration · le réglage se fait dans iOS").font(.caption).foregroundStyle(.secondary)
            Button {
                #if os(iOS)
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url) { accepted in failed = !accepted }
                } else { failed = true }
                #else
                failed = true
                #endif
            } label: {
                Label("Ouvrir les réglages de Nuance", systemImage: "gearshape")
            }.buttonStyle(ActionStyle())
            if failed { Text("Ouvre l’app Réglages et suis le chemin ci-dessous.").foregroundStyle(nuanceBlue) }
            Text("Tu ne vois pas Claviers ?").font(.headline)
            Text("Réglages → Général → Clavier → Claviers → Ajouter un clavier → Nuance")
                .font(.subheadline).foregroundStyle(.secondary)
            Divider()
            Text("2. Change de clavier").font(.title2.bold())
            Text("Ouvre une note ou fais un essai ici. Maintiens le doigt sur le globe ou la touche emoji, puis choisis Nuance.")
            HStack {
                Image(systemName: "globe").font(.title2).padding(12).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
                Image(systemName: "arrow.right").foregroundStyle(.secondary)
                Text("Nuance").font(.headline)
                Spacer()
                Image(systemName: "checkmark").foregroundStyle(nuanceBlue)
            }.accessibilityHidden(true)
            Text("Le bouton bleu Nuance au-dessus des lettres confirme que tu utilises le bon clavier.").foregroundStyle(.secondary)
            Button("Essayer le clavier", action: tryIt).buttonStyle(ActionStyle())
        }.frame(maxWidth: 550).padding(20)
    }
}

private struct PrivacyGuide: View {
    @Environment(\.scenePhase) private var phase
    @State private var model = NuanceEngine.availability
    @State private var probe: Task<Void, Never>?
    @State private var expiration = ContextPreferences.expires
    @State private var saved = ContextPreferences.saved
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 14) {
                Label("Confidentialité", systemImage: "lock.shield").font(.title2.bold())
                LabeledContent("Analyse distante", value: "Aucune")
                LabeledContent("Messages enregistrés", value: "Aucun")
                LabeledContent("IA dans l’app", value: model)
                Button(probe == nil ? "Tester l’IA de l’app" : "Test en cours…") {
                    probe = Task {
                        let result = await NuanceEngine.probe()
                        guard !Task.isCancelled else { return }
                        model = result
                        probe = nil
                    }
                }.disabled(probe != nil)
                .onDisappear { probe?.cancel(); probe = nil }
                Text("Le test utilise un exemple fictif. Pour vérifier l’extension séparément, touche ⚙ dans le clavier puis Tester l’IA du clavier.").font(.caption)
                LabeledContent("Accès complet", value: "Non demandé")
                Text("Dans chaque clavier, ouvre ⚙ pour consulter son état réel et ses préférences.").font(.footnote).foregroundStyle(.secondary)
                Divider()
                Toggle("Expiration des choix après 24 h", isOn: $expiration)
                    .onChange(of: expiration) {
                        ContextPreferences.expires = expiration
                        saved = ContextPreferences.saved
                    }
                Text(saved == nil ? "Aucun choix enregistré dans l’app." : "Relation et intention disponibles sur demande.").font(.footnote)
                Button("Effacer mes préférences de l’app", role: .destructive) {
                    ContextPreferences.forget()
                    expiration = false
                    saved = nil
                }
            }.padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20))
            .onChange(of: phase) { if phase == .active { model = NuanceEngine.availability; saved = ContextPreferences.saved } }
            Hint(icon: "iphone", title: "Sur ton iPhone", bodyText: "Après une pause, le clavier relit automatiquement le texte visible avec l’IA d’Apple si elle est disponible. La barre indique « IA Apple » ou « Règles locales ». Touche Nuance pour un conseil détaillé.")
            Hint(icon: "eye.slash", title: "Seulement ce que tu partages", bodyText: "Le clavier ne parcourt pas tes conversations. Il lit la sélection ou un extrait du champ de saisie. Il ne consulte le presse-papiers que si tu demandes un collage.")
            Hint(icon: "hand.raised", title: "Sans accès complet", bodyText: "Les deux claviers fonctionnent avec les permissions standard prévues. Si iOS refuse le collage dans le clavier, utilise l’essai privé de l’app.")
            Hint(icon: "bookmark", title: "Reprendre tes choix", bodyText: "Tu peux mémoriser une relation et une intention sans nom ni message. Reprendre les applique à ta demande. Oublier les supprime. L’app et chaque clavier ont leurs propres choix.")
            Hint(icon: "eraser", title: "Aucun historique dans Nuance", bodyText: "Le contexte importé s’efface après l’analyse ou à la fermeture du clavier. La bulle pleine signale un contexte à confirmer. Ferme-le avant de changer de conversation. Le presse-papiers reste géré par iOS.")
        }.frame(maxWidth: 550).padding(20)
    }
}

private struct KeyboardDemo: View {
    private struct Example {
        let title: String
        let message: String
    }
    private let examples = [
        Example(title: "Garder une part de mystère", message: "J’ai envie de te revoir. J’ai regardé mon téléphone toute la soirée."),
        Example(title: "Après une soirée", message: "Franchement j’ai trop aimé notre soirée, j’arrête pas d’y penser depuis hier, j’espère que toi aussi et que je ne me fais pas de films haha."),
        Example(title: "Se justifier", message: "J’ai peur que tu aies une mauvaise image de moi, je voulais juste t’expliquer encore…"),
        Example(title: "Réagir à chaud", message: "Réponds-moi tout de suite !"),
        Example(title: "Poser une limite", message: "Je préfère ne pas en parler ce soir.")
    ]
    @State private var index = 0
    @State private var expanded = false
    @State private var contextHelp = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var current: Example { examples[index] }
    private var cue: (ReadingCue, String?) { ReadingCue.local(current.message) }
    private var advice: Advice {
        let turns: [Turn] = contextHelp ? [Turn(speaker: .me, text: "Je cherche mes mots."),
                                           Turn(speaker: .other, text: "Tu peux m’expliquer ?")] : []
        return NuanceEngine.fallback(current.message, context: turns)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Le clavier en action").font(.headline)
                Spacer()
                Text("Exemple \(index + 1)/\(examples.count)").foregroundStyle(.secondary).font(.caption.monospacedDigit())
            }
            VStack(spacing: 0) {
                HStack {
                    Button { change(-1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }
                        .accessibilityLabel("Exemple précédent")
                    Spacer()
                    Text(current.title).font(.subheadline.bold()).multilineTextAlignment(.center)
                    Spacer()
                    Button { change(1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44) }
                        .accessibilityLabel("Exemple suivant")
                }.foregroundStyle(nuanceBlue)
                Text(current.message).font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true).padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal, 12).padding(.bottom, 14)
                Divider()
                VStack(spacing: 10) {
                    if expanded {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Conseil de Nuance").font(.headline).foregroundStyle(nuanceBlue)
                            Text(advice.counsel).font(.subheadline)
                            if !advice.rewrite.isEmpty {
                                Divider()
                                Text("« \(advice.rewrite) »").font(.system(.body, design: .serif)).italic()
                            }
                            Text("Exemple · règles locales").font(.caption).foregroundStyle(.secondary)
                            Button("Revoir le clavier") { expanded = false }
                                .font(.subheadline.bold()).frame(minHeight: 44).foregroundStyle(nuanceBlue)
                        }.fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(10)
                    } else {
                        HStack(spacing: 6) {
                            Button { expanded = true } label: {
                                Text("✦  " + cue.0.rawValue).font(.subheadline.bold()).foregroundStyle(.white)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(LinearGradient(colors: [nuanceBlue, Color(red: 0, green: 0.31, blue: 0.8), .cyan], startPoint: .top, endPoint: .bottom), in: Capsule())
                                    .overlay(Capsule().stroke(.white.opacity(0.5)))
                            }.buttonStyle(.plain).accessibilityLabel("Nuance, voir le conseil de cet exemple")
                            Button("Contexte") { contextHelp = true }
                                .frame(maxWidth: .infinity, minHeight: 44).background(.thinMaterial, in: Capsule())
                            Button("Clavier") { contextHelp = false }
                                .frame(maxWidth: .infinity, minHeight: 44).background(.thinMaterial, in: Capsule())
                        }.font(.caption.weight(.medium))
                        if contextHelp {
                            Text("Exemple de contexte").font(.headline).foregroundStyle(nuanceBlue)
                            Text("Moi: Je cherche mes mots.\nAutre: Tu peux m’expliquer ?")
                                .frame(maxWidth: .infinity, alignment: .leading).font(.subheadline)
                            Text("Touche la bulle, choisis la relation et ton intention. Écris ou colle le contexte, ou colle une capture. Vérifie le texte avant de toucher Nuance.").font(.footnote).foregroundStyle(.secondary)
                            Button("Retour au clavier") { contextHelp = false }.foregroundStyle(nuanceBlue)
                        } else {
                            HStack(spacing: 6) {
                                Circle().fill(cue.0.tint).frame(width: 9, height: 9)
                                Text(cue.1 ?? "Touche Nuance pour voir le conseil").font(.caption.weight(.medium))
                            }
                            MiniKeys().accessibilityHidden(true)
                        }
                    }
                }.padding(10).background(Color.primary.opacity(0.045))
            }
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 24))
            .clipShape(RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).stroke(.primary.opacity(0.18)))
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: expanded)
        }
    }
    private func change(_ step: Int) {
        index = (index + step + examples.count) % examples.count
        expanded = false
        contextHelp = false
    }
}

private struct MiniKeys: View {
    @Environment(\.colorScheme) private var scheme
    private func key(_ value: String) -> some View {
        Text(value).font(.system(size: 14, weight: .medium)).lineLimit(1).minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity, minHeight: 29)
            .background(LinearGradient(colors: scheme == .dark ? [Color(white: 0.33), Color(white: 0.16), Color(white: 0.23)] : [.white, Color(white: 0.95), .white], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(.white.opacity(0.22), lineWidth: 0.7))
    }
    var body: some View {
        VStack(spacing: 4) {
            ForEach(["azertyuiop", "qsdfghjklm", "⇧wxcvbn⌫"], id: \.self) { row in
                HStack(spacing: 3) {
                    ForEach(Array(row), id: \.self) { char in key(String(char)) }
                }
            }
            HStack(spacing: 4) {
                key("123").frame(width: 44)
                Image(systemName: "globe").frame(width: 30)
                key("espace")
                Text("↵").font(.system(size: 21, weight: .semibold)).foregroundStyle(.white).frame(width: 52, height: 29)
                    .background(nuanceBlue.gradient, in: RoundedRectangle(cornerRadius: 7))
            }
        }
    }
}

private extension ReadingCue {
    var tint: Color {
        switch self {
        case .neutral: return nuanceBlue
        case .reserve: return .purple
        case .shorten: return .yellow
        case .clarify: return .orange
        case .pause: return .red
        }
    }
    var explanation: String {
        switch self {
        case .neutral: return "Relire à ta demande."
        case .reserve: return "Choisis ce que tu veux confier."
        case .clarify: return "Quelle réponse veux-tu obtenir ?"
        case .shorten: return "Une phrase peut suffire."
        case .pause: return "Relis le ton avant d’envoyer."
        }
    }
}
