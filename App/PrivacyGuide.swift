import SwiftUI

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

struct PrivacyGuide: View {
    @Environment(\.scenePhase) private var phase
    @State private var model = NuanceEngine.availability
    @State private var automatic = false
    @State private var probe: Task<Void, Never>?
    @State private var expiration = ContextPreferences.expires
    @State private var saved = ContextPreferences.saved
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            if PersonalKey.enabled { PersonalKeyGuide(automatic: $automatic) }
            VStack(alignment: .leading, spacing: 14) {
                Label("Confidentialité", systemImage: "lock.shield").font(.title2.bold())
                LabeledContent("Analyse distante", value: PersonalKey.enabled ? (automatic ? "OpenAI automatique" : "OpenAI sur demande") : "Aucune")
                LabeledContent(PersonalKey.enabled ? "Historique dans Nuance" : "Messages enregistrés", value: "Aucun")
                LabeledContent("IA locale dans l’app", value: model)
                Button(probe == nil ? "Tester l’IA locale" : "Test en cours…") {
                    probe = Task {
                        let result = await NuanceEngine.probe()
                        guard !Task.isCancelled else { return }
                        model = result
                        probe = nil
                    }
                }.disabled(probe != nil)
                    .onDisappear { probe?.cancel(); probe = nil }
                Text("Le test utilise un exemple fictif. Dans le clavier, touche Réglages, puis « Tester l’IA du clavier ».").font(.caption)
                LabeledContent("Accès complet", value: PersonalKey.enabled ? "Facultatif" : "Non demandé")
                Text("Les réglages de chaque clavier indiquent son état et ses préférences.").font(.footnote).foregroundStyle(.secondary)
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
            Hint(icon: "iphone", title: "Sur ton iPhone", bodyText: "La pastille est verte au repos, bleue pour une suggestion, orange pour « À relire » et rouge pour « Pause ». Touche le logo Nuance pour lire le conseil. La relecture indique la source.")
            Hint(icon: "eye.slash", title: "Seulement ce que tu partages", bodyText: "Le clavier ne parcourt pas tes conversations. Il lit la sélection ou un extrait du champ de saisie. Il ne consulte le presse-papiers que si tu demandes un collage.")
            Hint(icon: "hand.raised", title: "Sans accès complet", bodyText: "Les deux claviers fonctionnent avec les permissions standard prévues. Si iOS refuse le collage dans le clavier, utilise l’essai privé de l’app.")
            Hint(icon: "bookmark", title: "Reprendre tes choix", bodyText: "Tu peux mémoriser une relation et une intention sans nom ni message. Reprendre les applique à ta demande. Oublier les supprime. L’app et chaque clavier ont leurs propres choix.")
            Hint(icon: "eraser", title: "Aucun historique dans Nuance", bodyText: "Le contexte est temporaire. Il s’efface à la fermeture du clavier ou à l’expiration de la session. L’icône à trois couches signale quand le contexte est actif. Ferme le clavier avant de changer de conversation. Le presse-papiers reste géré par iOS.")
        }.frame(maxWidth: 550).padding(20)
    }
}
