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
    case setup = "Activer Nuance", privacy = "Réglages", trial = "Essai privé"
    var id: String { rawValue }
}

struct NuanceHome: View {
    @State private var page: Page?
    @AppStorage("nuanceGuideCompleted") private var guideCompleted = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 6) {
                    Image("NuanceMark").resizable().frame(width: 60, height: 60)
                        .clipShape(RoundedRectangle(cornerRadius: 18)).accessibilityHidden(true)
                    Text("Nuance").font(.title.weight(.medium)).accessibilityAddTraits(.isHeader)
                    Text("Less said. More felt.").font(.subheadline).foregroundStyle(.secondary)
                    Text("Emotionally Intelligent Keyboard").font(.callout).padding(.top, 8)
                }.multilineTextAlignment(.center)
                KeyboardDemo()
                Button { page = .privacy } label: {
                    Label("Réglages et confidentialité", systemImage: "gearshape")
                        .font(.subheadline).frame(minHeight: 44)
                }
            }.frame(maxWidth: 550).padding(.horizontal, 20).padding(.vertical, 18)
        }
        .background(Canvas())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                Button(guideCompleted ? "Essayer Nuance" : "Activer le clavier") {
                    page = guideCompleted ? .trial : .setup
                }.buttonStyle(ActionStyle())
                if guideCompleted {
                    Button("Guide d’activation") { page = .setup }
                        .font(.subheadline).frame(minHeight: 44)
                }
            }.frame(maxWidth: 550).padding(.horizontal, 20).padding(.vertical, 10)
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
                            SetupGuide {
                                guideCompleted = true
                                page = nil
                            }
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
        .tint(nuanceBlue)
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
    let complete: () -> Void
    @Environment(\.openURL) private var openURL
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Hint(icon: "1.circle", title: "Dans Réglages",
                 bodyText: "Général → Clavier → Claviers")
            Hint(icon: "2.circle", title: "Ajouter un clavier",
                 bodyText: "Choisis Nuance, puis AZERTY, QWERTY ou les deux. Laisse l’accès complet désactivé.")
            Hint(icon: "3.circle", title: "Dans Messages ou WhatsApp",
                 bodyText: "Maintiens le globe enfoncé et choisis Nuance. Si tu as ajouté les deux claviers, le globe permet de passer de l’un à l’autre.")
            Button("Ouvrir les réglages de Nuance") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url) { accepted in failed = !accepted }
                }
            }.frame(minHeight: 44)
            Text(failed ? "Ouvre Réglages et suis le chemin indiqué en haut." :
                "Si Claviers n’apparaît pas, passe par Général dans Réglages.")
                .font(.footnote).foregroundStyle(.secondary)
            Button("Terminé", action: complete).buttonStyle(ActionStyle())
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
            Hint(icon: "eraser", title: "Aucun historique dans Nuance", bodyText: "Le contexte importé s’efface après l’analyse ou à la fermeture du clavier. La bulle pleine indique un contexte actif. Ferme le clavier avant de changer de conversation. Le presse-papiers reste géré par iOS.")
        }.frame(maxWidth: 550).padding(20)
    }
}

private struct KeyboardDemo: View {
    private struct Example {
        let title: String
        let message: String
        let proposal: String
    }

    // Curated examples only. No inference or document proxy operations on this screen.
    private static let examples = [
        Example(title: "Pro",
                message: "Désolée de te relancer encore… Je sais que je suis pénible, mais tu as pu regarder mon dossier ?",
                proposal: "Tu as eu le temps de regarder mon dossier ?"),
        Example(title: "Amitié",
                message: "Je suis épuisée, je vais rester chez moi ce soir. Tu m’en veux pas ? Promis, c’est pas contre toi.",
                proposal: "Je vais me reposer ce soir. On se voit une autre fois ?"),
        Example(title: "Crush",
                message: "J’ai écouté ce morceau dix fois depuis hier. À chaque fois, je pense à toi.",
                proposal: "Ce morceau me fait penser à toi.")
    ]
    @State private var index = 0
    @State private var applied = false

    private func move(_ step: Int) {
        applied = false
        index = (index + step + Self.examples.count) % Self.examples.count
    }

    var body: some View {
        let current = Self.examples[index]
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                arrow(previous: true)
                Spacer()
                VStack(spacing: 3) {
                    Text(current.title).font(.headline)
                    Text("Exemple \(index + 1) sur \(Self.examples.count)")
                        .font(.caption).foregroundStyle(.secondary)
                }.accessibilityElement(children: .combine)
                Spacer()
                arrow(previous: false)
            }
            Text(applied ? current.proposal : current.message)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("ExampleMessage")
            Divider()
            Button {
                applied.toggle()
            } label: {
                HStack {
                    Text(applied ? "Annuler" : current.proposal)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Image(systemName: applied ? "arrow.uturn.backward" : "arrow.up.right")
                        .accessibilityHidden(true)
                }.frame(minHeight: 44).contentShape(Rectangle())
            }.accessibilityIdentifier("ExampleAction")
                .accessibilityHint(applied ? "Restaure le message fictif" : "Remplace le message fictif")
        }
        .padding(18).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius: 26).stroke(.primary.opacity(0.08)))
        .contentShape(Rectangle())
        .simultaneousGesture(DragGesture(minimumDistance: 25).onEnded { drag in
            let delta = drag.translation
            guard abs(delta.width) > 45, abs(delta.width) > 1.5 * abs(delta.height) else { return }
            move(delta.width < 0 ? 1 : -1)
        })
    }

    private func arrow(previous: Bool) -> some View {
        Button { move(previous ? -1 : 1) } label: {
            Image(systemName: previous ? "chevron.left" : "chevron.right")
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }.accessibilityLabel(previous ? "Exemple précédent" : "Exemple suivant")
    }
}
