import SwiftUI

@main struct NuanceApp: App {
    var body: some Scene { WindowGroup { NuanceHome() } }
}
struct SandboxView: View {
    @State private var draft = ""
    #if targetEnvironment(simulator)
    @State private var testSelection: TextSelection?
    @FocusState private var focused: Bool
    #endif
    @State private var details = ReviewContext()
    @State private var saved = ContextPreferences.saved
    @State private var captureID = UUID()
    @State private var copied = false
    @State private var advice: Advice?
    @State private var loading = false
    @State private var generation = 0
    @Environment(\.scenePhase) private var phase
    @State private var task: Task<Void, Never>?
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
        details = ReviewContext()
        captureID = UUID()
        copied = false
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Essayer le clavier") {
                    Text("Touche le champ, maintiens la touche globe enfoncée et choisis Nuance. Essaie ensuite « Tu m’en veux ? ».")
                    Text("Rien ne sera envoyé. Cette page s’efface quand tu quittes l’app.").font(.footnote).foregroundStyle(.secondary)
                }
                Section("Ton message") {
                    #if targetEnvironment(simulator)
                    TextEditor(text: $draft, selection: $testSelection).focused($focused).frame(minHeight: 100)
                    #else
                    TextEditor(text: $draft).frame(minHeight: 100)
                    #endif
                    if let hint = NuanceEngine.cue(draft) { Text(hint).foregroundStyle(nuanceBlue) }
                }
                Section("Pour cette réponse") {
                    Picker("Relation", selection: $details.relationship) {
                        ForEach(Relationship.allCases, id: \.self) { option in
                            Text(option == .unspecified ? "Non précisée" : option.rawValue).tag(option)
                        }
                    }
                    Picker("Intention", selection: $details.intention) {
                        ForEach(Intention.allCases, id: \.self) { option in
                            Text(option == .unspecified ? "Non précisée" : option.rawValue).tag(option)
                        }
                    }
                    if let previous = saved {
                        Button("Reprendre · " + previous.label) {
                            guard ContextPreferences.saved == previous else { saved = nil; return }
                            details.relationship = previous.relationship
                            details.intention = previous.intention
                        }
                        Button("Oublier ces choix", role: .destructive) {
                            ContextPreferences.forget()
                            saved = nil
                        }
                    }
                    if details.hasPreferences {
                        Button("Mémoriser relation et intention dans l’app") {
                            ContextPreferences.save(details)
                            saved = ContextPreferences.saved
                        }
                    }
                }
                Section("Contexte facultatif") {
                    TextField("Écris ou colle le contexte", text: $details.situation, axis: .vertical)
                        .lineLimit(3...8)
                    #if os(iOS)
                    CaptureImport(transcript: $details.situation).id(captureID)
                    if !details.situation.isEmpty && details.situation.count <= ReviewContext.limit {
                        Button(copied ? "Copié sur cet iPhone" : "Copier le contexte pour le clavier") {
                            UIPasteboard.general.setItems([["public.utf8-plain-text": details.situation]],
                                options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)])
                            copied = true
                        }
                        Text("Copie locale pendant 2 minutes. Dans le clavier, ouvre la bulle puis touche Coller.").font(.caption)
                    }
                    #endif
                    if details.situation.count > ReviewContext.limit {
                        Text("Réduis le contexte à 2 000 caractères.").foregroundStyle(.red)
                    }
                    Text("Vérifie le texte et retire les noms. Seule l’IA locale interprète le texte libre.").font(.caption)
                }
                Button(loading ? "Analyse…" : "Analyser") {
                    let snapshot = draft
                    let options = details
                    generation += 1
                    let token = generation
                    loading = true
                    advice = nil
                    task = Task {
                        let result = await NuanceEngine.analyze(snapshot, context: [], details: options)
                        if generation == token && details == options {
                            if draft == snapshot { advice = result }
                            loading = false
                        }
                    }
                }.disabled(loading || details.situation.count > ReviewContext.limit || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                if let advice {
                    Section("Exposition : \(advice.exposure)") {
                        Text(advice.signal).font(.subheadline)
                        Text(advice.counsel)
                        if !advice.rewrite.isEmpty {
                            Text(advice.rewrite).textSelection(.enabled)
                            Button("Utiliser cette proposition") {
                                guard self.advice?.rewrite == advice.rewrite else { return }
                                draft = advice.rewrite
                                invalidate()
                            }
                        }
                        Text(advice.source).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Button("Effacer la session", role: .destructive) { reset() }
            }
            .navigationTitle("Essai privé")
            #if targetEnvironment(simulator)
            .toolbar {
                if ProcessInfo.processInfo.arguments.contains("-NuanceReplacementFixture") {
                    Button("Sélection test") {
                        draft = "Avant Tu m’en veux ? Promis ? Après"
                        focused = true
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(300))
                            if let range = draft.range(of: "Tu m’en veux ? Promis ?") {
                                testSelection = TextSelection(range: range)
                            }
                        }
                    }
                }
            }
            #endif
            .onDisappear { reset() }
            .autocorrectionDisabled()
            .onChange(of: draft) { invalidate() }
            .onChange(of: details) { invalidate(); copied = false }
            .onChange(of: phase) { if phase == .background { reset() }; if phase == .active { saved = ContextPreferences.saved } }
            .opacity(phase == .active ? 1 : 0)
        }
    }
}

#if os(iOS)
import PhotosUI
import Vision
import UIKit

private struct CaptureImport: View {
    @Binding var transcript: String
    @State private var selection: PhotosPickerItem?
    @State private var note = ""
    var body: some View {
        PhotosPicker(selection: $selection, matching: .images) {
            Label("Ajouter une capture", systemImage: "photo")
        }
        if !note.isEmpty { Text(note).font(.caption) }
        Color.clear.frame(height: 0)
        .task(id: selection) {
            guard let selection else { return }
            defer { if self.selection == selection { self.selection = nil } }
            note = "Lecture en cours…"
            do {
                guard let data = try await selection.loadTransferable(type: Data.self) else {
                    if !Task.isCancelled { note = "Image indisponible." }
                    return
                }
                let result = try await CaptureText.recognize(data)
                guard !Task.isCancelled, self.selection == selection else { return }
                guard let combined = ReviewContext.appending(result.joined(separator: "\n"), to: transcript) else {
                    note = "Aucun texte lisible ou contexte trop long. Recadre la capture."
                    return
                }
                transcript = combined
                note = "Vérifie le texte reconnu et son ordre."
            } catch {
                if !Task.isCancelled && self.selection == selection { note = "Lecture impossible. Essaie une capture recadrée." }
            }
        }
    }
}
#endif
