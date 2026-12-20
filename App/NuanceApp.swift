import SwiftUI

@main struct NuanceApp: App {
    var body: some Scene { WindowGroup { NuanceHome() } }
}
struct SandboxView: View {
    @State private var draft = ""
    @State private var transcript = ""
    @State private var advice: Advice?
    @State private var loading = false
    @State private var generation = 0
    @Environment(\.scenePhase) private var phase
    @State private var task: Task<Void, Never>?
    private var parsed: ContextBuffer {
        var buffer = ContextBuffer()
        buffer.importLabeled(transcript)
        return buffer
    }
    private func invalidate() {
        generation += 1
        task?.cancel()
        task = nil
        advice = nil
        loading = false
    }
    private func reset() {
        invalidate()
        draft = ""
        transcript = ""
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Essayer le clavier") {
                    Text("Touche le champ, maintiens la touche globe enfoncée et choisis Nuance. Essaie ensuite « Tu m’en veux ? ».")
                    Text("Rien ne sera envoyé. Cette page s’efface quand tu quittes l’app.").font(.footnote).foregroundStyle(.secondary)
                }
                Section("Ton message") {
                    TextEditor(text: $draft).frame(minHeight: 100)
                    if NuanceEngine.cue(draft) != nil { Text("À relire").foregroundStyle(nuanceBlue) }
                }
                Section("Contexte facultatif — une ligne par message") {
                    Text("Moi: … / Autre: … (3 derniers messages par personne)")
                        .font(.caption).foregroundStyle(.secondary)
                    TextEditor(text: $transcript).frame(minHeight: 85)
                    Text(parsed.summary).font(.caption.bold())
                    Text("Les lignes sans auteur reconnu ou dépassant 1 000 caractères sont ignorées.").font(.caption)
                }
                Button(loading ? "Analyse…" : "Analyser") {
                    let snapshot = draft
                    let contextSnapshot = transcript
                    generation += 1
                    let token = generation
                    var context = ContextBuffer()
                    context.importLabeled(transcript)
                    let turns = context.turns
                    loading = true
                    advice = nil
                    task = Task {
                        let result = await NuanceEngine.analyze(snapshot, context: turns)
                        if generation == token {
                            if draft == snapshot && transcript == contextSnapshot { advice = result }
                            loading = false
                        }
                    }
                }.disabled(loading || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                if let advice {
                    Section("Exposition : \(advice.exposure)") {
                        Text(advice.signal).font(.subheadline)
                        Text(advice.counsel)
                        if !advice.rewrite.isEmpty { Text(advice.rewrite).textSelection(.enabled) }
                        Text(advice.source).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Button("Effacer la session", role: .destructive) { reset() }
            }
            .navigationTitle("Essai privé")
            .onDisappear { reset() }
            .autocorrectionDisabled()
            .onChange(of: draft) { invalidate() }
            .onChange(of: transcript) { invalidate() }
            .onChange(of: phase) { if phase == .background { reset() } }
            .opacity(phase == .active ? 1 : 0)
        }
    }
}
