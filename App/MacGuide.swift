import Network
import SwiftUI

struct MacGuide: View {
    static var enabled: Bool {
        Bundle.main.object(forInfoDictionaryKey: "NuanceRemoteTrial") as? Bool == true
    }

    @Environment(\.scenePhase) private var phase
    @State private var request: Task<Void, Never>?
    @State private var attempted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("OpenAI via ton Mac", systemImage: "macbook.and.iphone")
                .font(.title2.bold()).accessibilityAddTraits(.isHeader)
            Text("La frappe reste locale. Pour essayer OpenAI, connecte ton iPhone et ton Mac au même Wi-Fi.")
            Button("Demander l’accès au réseau local", action: requestNetwork)
                .buttonStyle(ActionStyle())
                .accessibilityIdentifier("NuanceLocalNetwork")
                .disabled(request != nil)
                .opacity(request == nil ? 1 : 0.65)
            Text(attempted
                ? "Si besoin, vérifie Nuance dans Réglages → Confidentialité et sécurité → Réseau local."
                : "Cette recherche temporaire demande l’autorisation à iOS. Elle ne connecte pas ton Mac.")
                .font(.footnote).foregroundStyle(.secondary)
            Divider()
            step(1, "Dans **Réglages → Général → Clavier → Claviers**, choisis ton clavier Nuance. Active **Autoriser l’accès complet** uniquement pour utiliser OpenAI.")
            step(2, "Sur ton Mac, ouvre **Relay/Nuance.command** et laisse-le ouvert. Copie le code d’association valable 4 h.")
            step(3, "Dans les réglages ⚙︎ du clavier, touche **Associer mon Mac**. Ne colle jamais le code dans une conversation.")
            step(4, "Touche **Nuance**, puis **OpenAI**. Vérifie l’aperçu et confirme chaque envoi.")
            Text("Ton Mac transmet à OpenAI uniquement le contenu que tu confirmes. OpenAI peut le conserver jusqu’à 30 jours par défaut pour prévenir les abus.")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .font(.subheadline)
        .fixedSize(horizontal: false, vertical: true)
        .padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20))
        .onDisappear { stop() }
        .onChange(of: phase) { if phase == .background { stop() } }
    }

    private func step(_ number: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(number)").font(.footnote.bold()).foregroundStyle(nuanceBlue)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    // A browser can prompt iOS, but its state cannot attest to permission or pairing.
    // No result handler, connection, clipboard, or data from the keyboard.
    private func requestNetwork() {
        guard Self.enabled, phase == .active, request == nil else { return }
        attempted = true
        request = Task { @MainActor in
            guard !Task.isCancelled else { return }
            let browser = NWBrowser(for: .bonjour(type: "_nuance._tcp", domain: "local."), using: .tcp)
            browser.start(queue: .main)
            defer { browser.cancel() }
            do {
                try await Task.sleep(for: .seconds(15))
            } catch { return }
            if !Task.isCancelled { request = nil }
        }
    }

    private func stop() {
        request?.cancel()
        request = nil
    }
}
