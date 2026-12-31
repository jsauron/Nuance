import SwiftUI

struct PersonalKeyGuide: View {
    @Environment(\.scenePhase) private var phase
    @FocusState private var focused: Bool
    @State private var entry = ""
    @State private var configured = false
    @State private var replacing = false
    @State private var confirmDelete = false
    @State private var confirmTest = false
    @State private var test: Task<Void, Never>?
    @State private var notice: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Clé API OpenAI", systemImage: "key.fill")
                .font(.title2.bold()).accessibilityAddTraits(.isHeader)
            if configured && !replacing {
                savedKey
            } else {
                editor
            }
            if let notice {
                Text(notice).font(.subheadline.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("NuanceKeyStatus")
            }
            Divider()
            Text("Dans **Réglages → Général → Clavier → Claviers**, active **Autoriser l’accès complet** pour chaque clavier Nuance que tu utilises avec OpenAI.")
            Text("Sélectionne ton texte, touche **Nuance** puis **OpenAI**. Vérifie l’aperçu avant chaque envoi.")
            Text("La frappe et la relecture locale fonctionnent sans clé. OpenAI peut conserver les extraits confirmés jusqu’à 30 jours par défaut pour prévenir les abus.")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .font(.subheadline)
        .padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20))
        .onAppear { configured = PersonalKey.isConfigured }
        .onDisappear { reset() }
        .onChange(of: phase) {
            if phase == .active { configured = PersonalKey.isConfigured }
            else { reset() }
        }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Utilise une clé dédiée avec un plafond de dépenses. Les appels sont facturés par OpenAI.")
            SecureField("Clé personnelle", text: $entry)
                .keyboardType(.asciiCapable)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .privacySensitive()
                .focused($focused)
                .submitLabel(.done).onSubmit { focused = false }
                .font(.body).padding(.horizontal, 12)
                .frame(minHeight: 48)
                .background(.background, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(nuanceBlue.opacity(focused ? 1 : 0.3)))
                .accessibilityLabel("Clé API personnelle")
                .accessibilityIdentifier("NuanceKeyEntry")
                .onChange(of: entry) { notice = nil }
            Text("Le Trousseau de cet iPhone partage la clé avec les claviers Nuance AZERTY et QWERTY.")
                .font(.footnote).foregroundStyle(.secondary)
            Button(replacing ? "Remplacer la clé" : "Enregistrer la clé", action: save)
                .buttonStyle(ActionStyle())
                .disabled(entry.isEmpty).opacity(entry.isEmpty ? 0.55 : 1)
                .accessibilityIdentifier("NuanceKeySave")
            if replacing {
                Button("Annuler") { reset() }.buttonStyle(SecondaryAction())
            }
        }
    }

    private var savedKey: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Clé enregistrée sur cet iPhone", systemImage: "checkmark.shield")
                .foregroundStyle(nuanceBlue)
            Button(test == nil ? "Tester la connexion" : "Annuler le test") {
                if test == nil { confirmTest = true } else { stopTest() }
            }
            .buttonStyle(ActionStyle())
            .accessibilityIdentifier("NuanceKeyTest")
            .alert("Envoyer cet exemple fictif à OpenAI ?", isPresented: $confirmTest) {
                Button("Envoyer le test", action: startTest)
                Button("Annuler", role: .cancel) {}
            } message: {
                Text("« \(PersonalKey.testDraft) »\n\nUn appel API facturé par OpenAI.")
            }
            HStack(spacing: 18) {
                Button("Changer la clé") { notice = nil; replacing = true }
                    .buttonStyle(SecondaryAction())
                Spacer(minLength: 0)
                Button("Retirer la clé", role: .destructive) { confirmDelete = true }
                    .frame(minHeight: 44)
                    .alert("Retirer la clé de cet iPhone ?", isPresented: $confirmDelete) {
                        Button("Retirer", role: .destructive, action: remove)
                        Button("Annuler", role: .cancel) {}
                    } message: {
                        Text("Les deux claviers restent utilisables en local. La clé reste valide chez OpenAI.")
                    }
            }
            .disabled(test != nil)
        }
    }

    private func save() {
        guard phase == .active, PersonalKey.enabled, test == nil else { return }
        let value = entry.trimmingCharacters(in: .whitespacesAndNewlines)
        guard PersonalKey.valid(value) else {
            notice = "Vérifie que tu as copié la clé en entier."
            return
        }
        guard PersonalKey.save(value) else {
            notice = "Enregistrement impossible dans le Trousseau. Réessaie après avoir déverrouillé ton iPhone."
            return
        }
        reset()
        configured = true
    }

    private func remove() {
        guard phase == .active, test == nil else { return }
        reset()
        if PersonalKey.remove() { configured = false }
        else { notice = "La clé n’a pas pu être retirée du Trousseau." }
    }

    private func startTest() {
        guard phase == .active, PersonalKey.enabled, configured, test == nil else { return }
        notice = "Vérification en cours…"
        test = Task { @MainActor in
            guard !Task.isCancelled, phase == .active else { return }
            let result: String
            do {
                try await PersonalKey.testConnection()
                result = "OpenAI a répondu. Tu peux faire un essai dans le clavier."
            } catch {
                result = (error as? OpenAIError)?.message ?? "Test impossible. La relecture locale reste disponible."
            }
            guard !Task.isCancelled, phase == .active else { return }
            test = nil
            notice = result
        }
    }

    private func stopTest() {
        test?.cancel()
        test = nil
        notice = nil
    }

    private func reset() {
        stopTest()
        focused = false
        entry = ""
        replacing = false
        confirmDelete = false
        confirmTest = false
    }
}
