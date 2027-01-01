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

struct NuanceCanvas: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        ZStack {
            dark ? Color(red: 0.04, green: 0.07, blue: 0.13) : Color(red: 0.96, green: 0.98, blue: 1)
            RadialGradient(colors: [Color.indigo.opacity(dark ? 0.34 : 0.21), .clear],
                           center: UnitPoint(x: 1, y: 0.28), startRadius: 0, endRadius: 410)
            RadialGradient(colors: [Color(red: 0.1, green: 0.64, blue: 1).opacity(dark ? 0.22 : 0.28), .clear],
                           center: .topLeading, startRadius: 0, endRadius: 450)
        }
        .ignoresSafeArea()
    }
}

private struct FrostedPage<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        GeometryReader { bounds in
            ScrollView {
                content
                    .frame(maxWidth: 510, minHeight: max(0, bounds.size.height - 36))
                    .padding(.horizontal, 20).padding(.vertical, 18)
                    .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(NuanceCanvas())
        .foregroundStyle(scheme == .dark || contrast == .increased
            ? Color.primary : Color(red: 0.04, green: 0.12, blue: 0.24))
    }
}

private struct FrostedCard: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let dark = scheme == .dark
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        let surface = dark ? Color(red: 0.1, green: 0.15, blue: 0.23) : Color.white
        content
            .background(surface.opacity(opaque || contrast == .increased ? 1 : 0.86), in: shape)
            .overlay(shape.strokeBorder(.white.opacity(dark ? 0.2 : 0.95)).allowsHitTesting(false))
            .shadow(color: .black.opacity(dark ? 0.12 : 0.055), radius: 16, y: 9)
    }
}

struct ActionStyle: ButtonStyle {
    @Environment(\.colorSchemeContrast) private var contrast

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 17, style: .continuous)
        let blue = Color(red: 0.02, green: 0.26, blue: 0.7)
        let top = contrast == .increased ? blue : Color(red: 0.02, green: 0.4, blue: 0.84)
        configuration.label
            .font(.headline).foregroundStyle(.white).multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16).padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(LinearGradient(colors: [top, blue], startPoint: .topLeading, endPoint: .bottomTrailing), in: shape)
            .overlay(shape.strokeBorder(.white.opacity(0.3)).allowsHitTesting(false))
            .contentShape(shape)
            .shadow(color: blue.opacity(0.19), radius: 8, y: 5)
            .brightness(configuration.isPressed ? -0.12 : 0)
    }
}

struct SecondaryAction: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
            .foregroundStyle(nuanceBlue).fixedSize(horizontal: false, vertical: true)
            .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

private struct PrivacyReminder: View {
    var body: some View {
        Text(PersonalKey.enabled ? "OpenAI facultatif · Sans historique dans Nuance" : "Sur ton iPhone · Sans historique des messages")
            .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct BrandMark: View {
    let size: CGFloat

    var body: some View {
        Image("NuanceMark").resizable().frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.29, style: .continuous))
            .shadow(color: nuanceBlue.opacity(0.14), radius: size * 0.2, y: 5)
            .accessibilityHidden(true)
    }
}

private enum Page: String, Identifiable {
    case privacy = "Réglages", trial = "Essai privé"
    var id: String { rawValue }
}

struct NuanceHome: View {
    @State private var page: Page?
    @State private var showingSetup = false
    @AppStorage("nuanceGuideCompleted") private var guideCompleted = false

    var body: some View {
        FrostedPage {
            VStack(spacing: 0) {
                Spacer(minLength: 6)
                VStack(spacing: 4) {
                    BrandMark(size: 56).padding(.bottom, 9)
                    Text("Nuance").font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
                    Text("Less said. More felt.").font(.subheadline).foregroundStyle(.secondary)
                    Text("Emotionally Intelligent Keyboard").font(.body.weight(.medium)).padding(.top, 12)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 20)
                KeyboardDemo()
                Spacer(minLength: 20)
                actions
                Spacer(minLength: 8)
                PrivacyReminder()
            }
        }
        .onAppear { PersonalKey.prepareHost() }
        .fullScreenCover(isPresented: $showingSetup) {
            SetupGuide {
                guideCompleted = true
                showingSetup = false
            }
        }
        .sheet(item: $page) { item in
            if item == .trial {
                SandboxView().overlay(alignment: .topTrailing) { closeButton }
            } else {
                NavigationStack {
                    ScrollView { PrivacyGuide() }
                        .scrollDismissesKeyboard(.interactively)
                        .background(NuanceCanvas())
                        .navigationTitle(item.rawValue)
                        .toolbar { ToolbarItem(placement: .confirmationAction) { closeButton } }
                }
            }
        }
        .tint(nuanceBlue)
    }

    private var actions: some View {
        VStack(spacing: 0) {
            Button(guideCompleted ? "Essayer Nuance" : "Activer le clavier") {
                if guideCompleted { page = .trial } else { showingSetup = true }
            }
            .buttonStyle(ActionStyle())
            if guideCompleted {
                Button("Guide d’activation") { showingSetup = true }.buttonStyle(SecondaryAction())
            }
            Button(PersonalKey.enabled ? "OpenAI et confidentialité" : "Confidentialité") { page = .privacy }
                .buttonStyle(SecondaryAction())
                .accessibilityLabel(PersonalKey.enabled ? "OpenAI et confidentialité" : "Réglages et confidentialité")
                .accessibilityIdentifier("NuancePrivacy")
        }
    }

    private var closeButton: some View {
        Button { page = nil } label: {
            Image(systemName: "xmark").frame(width: 44, height: 44).background(.thinMaterial, in: Circle())
        }.accessibilityLabel("Fermer").padding(4)
    }
}

private struct SetupGuide: View {
    let complete: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var failed = false

    var body: some View {
        FrostedPage {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    BrandMark(size: 36)
                    Text("Nuance").font(.headline).layoutPriority(1)
                    Spacer(minLength: 0)
                    Text("Clavier iPhone").font(.footnote.weight(.medium)).foregroundStyle(.secondary)
                }
                Button { dismiss() } label: {
                    Label("Accueil", systemImage: "chevron.left")
                }
                .buttonStyle(SecondaryAction())
                .accessibilityLabel("Fermer")
                .accessibilityInputLabels(["Accueil", "Fermer"])
                .accessibilityHint("Revenir à l’accueil sans terminer le guide")
                Spacer(minLength: 10)
                Text("Activer Nuance").font(.title.weight(.semibold)).accessibilityAddTraits(.isHeader)
                steps.padding(.vertical, 16)
                Text("Avec les deux, passe de l’un à l’autre avec le globe. Un seul clavier s’affiche à la fois.")
                    .fixedSize(horizontal: false, vertical: true)
                    .font(.subheadline).foregroundStyle(.secondary)
                Spacer(minLength: 12)
                actions
                PrivacyReminder().frame(maxWidth: .infinity).padding(.top, 10)
            }
        }
        .tint(nuanceBlue)
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 18) {
            step(1, "Ouvre **Réglages → Général → Clavier → Claviers**.")
            if PersonalKey.enabled {
                step(2, "Touche **Ajouter un clavier**, puis **Nuance**. Choisis AZERTY, QWERTY ou les deux. Pour OpenAI, ouvre **OpenAI et confidentialité** dans Nuance.")
            } else {
                step(2, "Touche **Ajouter un clavier**, puis **Nuance**. Choisis AZERTY, QWERTY ou les deux. Laisse l’accès complet désactivé.")
            }
            step(3, "Dans Messages ou WhatsApp, maintiens le globe enfoncé et choisis le clavier Nuance voulu.")
        }
        .padding(.vertical, 22).padding(.horizontal, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(FrostedCard())
    }

    private func step(_ number: Int, _ instruction: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 11) {
            Text("\(number)").font(.footnote.bold()).foregroundStyle(nuanceBlue)
                .frame(minWidth: 26, minHeight: 26).background(nuanceBlue.opacity(0.06), in: Circle())
            Text(instruction).font(.subheadline).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var actions: some View {
        VStack(spacing: 8) {
            Button("Ouvrir les réglages de Nuance") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url) { accepted in failed = !accepted }
                } else {
                    failed = true
                }
            }
            .buttonStyle(SecondaryAction())
            if failed {
                Text("Ouvre Réglages et suis le chemin indiqué à l’étape 1.")
                    .font(.footnote).fixedSize(horizontal: false, vertical: true)
            }
            Button("Terminé", action: complete).buttonStyle(ActionStyle())
        }
        .frame(maxWidth: .infinity)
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
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 4) {
                arrow(previous: true)
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(current.title).font(.headline)
                    Text("\(index + 1) / \(Self.examples.count)")
                        .font(.footnote.weight(.medium)).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(current.title), exemple \(index + 1) sur \(Self.examples.count)")
                Spacer(minLength: 0)
                arrow(previous: false)
            }
            .padding(.horizontal, -10)
            Text(applied ? current.proposal : current.message)
                .font(.body).lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
                .accessibilityIdentifier("ExampleMessage")
            Divider()
            Button {
                applied.toggle()
            } label: {
                HStack(spacing: 8) {
                    Text(applied ? "Annuler" : current.proposal)
                        .font(.body.weight(.semibold)).lineSpacing(2)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: applied ? "arrow.uturn.backward" : "arrow.up.right")
                        .font(.headline).accessibilityHidden(true)
                }
                .foregroundStyle(nuanceBlue).frame(minHeight: 60).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("ExampleAction")
            .accessibilityHint(applied ? "Restaure le message fictif" : "Remplace le message fictif")
        }
        .padding(.horizontal, 16).padding(.vertical, 11)
        .modifier(FrostedCard())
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
                .font(.headline).foregroundStyle(nuanceBlue)
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }.accessibilityLabel(previous ? "Exemple précédent" : "Exemple suivant")
    }
}
