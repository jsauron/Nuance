import SwiftUI

private let callFormat = IntegerFormatStyle<Int>.number.locale(Locale(identifier: "fr_FR"))

struct PersonalKeyGuide: View {
    @Environment(\.scenePhase) private var phase
    @FocusState private var focused: Bool
    @State private var entry = ""
    @Binding var automatic: Bool
    @State private var configured = false
    @State private var confirmAutomatic = false
    @State private var pendingKey: UUID?
    @State private var replacing = false
    @State private var confirmDelete = false
    @State private var confirmTest = false
    @State private var test: Task<Void, Never>?
    @State private var usageRevision = UUID()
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
            automaticControl
            Divider()
            MonthlyUsage(revision: phase == .active ? usageRevision : nil)
            Text("Dans **Réglages → Général → Clavier → Claviers**, active **Autoriser l’accès complet** pour chaque clavier Nuance que tu utilises avec OpenAI.")
            if !automatic {
                Text("En mode manuel, sélectionne ton texte, touche **Nuance** puis **OpenAI** et confirme l’aperçu.")
            }
            Text("OpenAI facture les appels et peut conserver les extraits jusqu’à 30 jours par défaut pour prévenir les abus.")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .font(.subheadline)
        .padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20))
        .onAppear { refresh() }
        .onDisappear { reset() }
        .onChange(of: phase) {
            if phase == .active { refresh() }
            else { reset() }
        }
    }

    private var automaticControl: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle("Analyse automatique OpenAI", isOn: Binding(get: { automatic }, set: { @MainActor in toggleAutomatic($0) }))
                .font(.headline).tint(nuanceBlue)
                .frame(minHeight: 44)
                .disabled(!configured || (replacing && !automatic))
                .accessibilityIdentifier("NuanceAutomaticOpenAI")
                .alert("Autoriser les envois automatiques à OpenAI ?", isPresented: $confirmAutomatic) {
                    Button("Autoriser et activer") { enableAutomatic() }
                    Button("Annuler", role: .cancel) { pendingKey = nil }
                } message: {
                    Text("""
                    Dans toutes les apps avec l’accès complet, les deux claviers peuvent envoyer à OpenAI ton brouillon, même inachevé ou jamais envoyé, avec la relation et l’intention choisies, jusqu’à désactivation.

                    Nuance attend 0,5 s en fin de phrase ou en cas d’alerte, 0,85 s sinon. Aucun message reçu ni capture du contexte n’est joint. Les filtres peuvent manquer des données sensibles. Conservation possible jusqu’à 30 jours par défaut.

                    Appels facturés. Sur cet iPhone, Nuance autorise \(TrialBudget.minuteCalls) appels par minute et \(TrialBudget.monthlyCalls.formatted(callFormat)) par mois, dans la limite de \(TrialBudget.monthlyUSD) $ US estimés par mois. Les autres usages de ta clé restent hors de ce budget.
                    """)
                }
            Text(automaticHint)
                .fixedSize(horizontal: false, vertical: true)
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var automaticHint: String {
        if !configured { return "Enregistre ta clé pour activer cette option." }
        if automatic {
            return "Après une pause de 0,5 à 0,85 s, les deux claviers peuvent envoyer tes brouillons à OpenAI dans toutes les apps. Désactive ici ou depuis le clavier."
        }
        return "Après une pause de 0,5 à 0,85 s, OpenAI peut relire le brouillon sans confirmation à chaque fois. Le remplacement reste ton choix."
    }

    private func refresh() {
        configured = PersonalKey.isConfigured
        automatic = PersonalKey.automaticRevision != nil
    }

    private func toggleAutomatic(_ enabled: Bool) {
        guard phase == .active else { return }
        notice = nil
        if enabled {
            guard let key = PersonalKey.revision else { refresh(); return }
            pendingKey = key
            confirmAutomatic = true
        } else {
            if !PersonalKey.setAutomatic(false) {
                notice = "Désactivation impossible. Coupe l’accès complet pour les deux claviers dans Réglages."
            }
            refresh()
        }
    }

    private func enableAutomatic() {
        defer { pendingKey = nil; refresh() }
        guard phase == .active, let pendingKey, pendingKey == PersonalKey.revision else { return }
        if !PersonalKey.setAutomatic(true) {
            notice = "Activation non confirmée. Vérifie le réglage après avoir déverrouillé ton iPhone."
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
        refresh()
    }

    private func remove() {
        guard phase == .active, test == nil else { return }
        reset()
        if !PersonalKey.remove() { notice = "La clé n’a pas pu être retirée du Trousseau." }
        refresh()
    }

    private func startTest() {
        guard phase == .active, PersonalKey.enabled, configured, test == nil else { return }
        notice = "Vérification en cours…"
        test = Task { @MainActor in
            // Cancellation may race the asynchronous reservation. Refresh after
            // the request unwinds, including a late release of unused credit.
            defer { usageRevision = UUID() }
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
        confirmAutomatic = false
        pendingKey = nil
        confirmTest = false
    }
}

private struct MonthlyUsage: View {
    let revision: UUID?
    @State private var usage: BudgetUsage?
    @State private var unavailable = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let usage {
                summary(usage)
            } else if unavailable {
                Text("Consommation indisponible. Rouvre les réglages de Nuance pour réessayer.")
            } else {
                ProgressView("Lecture du budget…")
            }
            Text("Estimation sur cet iPhone en dollars US, tests inclus. Remise à zéro le 1er du mois (UTC).")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .task(id: revision) {
            guard revision != nil else { return }
            let snapshot = await PersonalKey.usage()
            guard !Task.isCancelled else { return }
            usage = snapshot
            unavailable = snapshot == nil
        }
    }

    @ViewBuilder
    private func summary(_ snapshot: BudgetUsage) -> some View {
        let total = snapshot.estimatedUSD + snapshot.reservedUSD
        LabeledContent("Budget mensuel") {
            Text("\(amount(total)) sur \(TrialBudget.monthlyUSD) $")
                .foregroundStyle(nuanceBlue).monospacedDigit()
        }
        .font(.headline)
        ProgressView(value: min(total, Double(TrialBudget.monthlyUSD)), total: Double(TrialBudget.monthlyUSD))
            .tint(nuanceBlue).accessibilityHidden(true)
        Text("\(snapshot.calls.formatted(callFormat)) sur \(TrialBudget.monthlyCalls.formatted(callFormat)) appels · \(TrialBudget.minuteCalls) par minute")
            .monospacedDigit()
            .accessibilityIdentifier("NuanceUsageCalls")
        if snapshot.reservedUSD > 0 {
            Text("Dont \(amount(snapshot.reservedUSD)) de réserve pour les appels au coût inconnu.")
                .font(.footnote)
        }
        if snapshot.blocked {
            Label("Plafond mensuel atteint. La relecture locale reste disponible.", systemImage: "pause.circle")
                .font(.subheadline.weight(.semibold))
        }
    }

    private func amount(_ value: Double) -> String {
        if value > 0 && value < 0.001 { return "< 0,001 $" }
        let decimals = value > 0 && value < 0.01 ? 3 : 2
        return value.formatted(.number.locale(Locale(identifier: "fr_FR")).precision(.fractionLength(decimals))) + " $"
    }
}
