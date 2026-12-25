import SwiftUI
#if targetEnvironment(simulator) && NUANCE_SWITCH_TRACE
    import os
#endif

@main struct NuanceApp: App {
    var body: some Scene {
        WindowGroup {
            #if targetEnvironment(simulator) && NUANCE_GALLERY
                NuanceHome().preferredColorScheme(Self.galleryScheme)
            #else
                NuanceHome()
            #endif
        }
    }
    #if targetEnvironment(simulator) && NUANCE_GALLERY
        private static var galleryScheme: ColorScheme? {
            switch UserDefaults.standard.string(forKey: "NuanceAppearance") {
            case "dark": return .dark
            case "light": return .light
            default: return nil
            }
        }
    #endif
}
struct SandboxView: View {
    @State private var draft = ""
    #if targetEnvironment(simulator)
    @State private var testSelection: TextSelection?
    #endif
    @FocusState private var focused: Bool
    @State private var showContext = false
    @State private var reviewed: String?
    @State private var undo: (before: String, after: String)?
    @State private var hint: String?

    @State private var details = ReviewContext()
    @State private var saved = ContextPreferences.saved
    @State private var captureID = UUID()
    @State private var copied = false
    @State private var advice: Advice?
    @State private var loading = false
    @State private var generation = 0
    @Environment(\.scenePhase) private var phase
    @State private var task: Task<Void, Never>?
    @State private var timeout: Task<Void, Never>?
    private func invalidate() {
        generation += 1
        timeout?.cancel()
        timeout = nil
        task?.cancel()
        task = nil
        advice = nil
        reviewed = nil
        loading = false
    }
    private func reset() {
        invalidate()
        draft = ""
        undo = nil
        hint = nil
        showContext = false
        details = ReviewContext()
        captureID = UUID()
        copied = false
    }
    private func review() {
        focused = false
        showContext = false
        invalidate()
        let snapshot = draft
        let options = details
        let token = generation
        let window = ReviewWindow()
        loading = true
        task = Task {
            let local = await NuanceEngine.initialReview(snapshot, details: options)
            guard !Task.isCancelled, generation == token, details == options,
                  draft.utf8.elementsEqual(snapshot.utf8) else { return }
            if NuanceEngine.readyLocally(local, details: options) {
                reviewed = snapshot
                advice = local
                loading = false
                return
            }
            hint = local.counsel
            timeout = Task {
                do { try await Task.sleep(until: window.deadline, clock: .continuous) } catch { return }
                guard !Task.isCancelled, generation == token, loading, details == options,
                      draft.utf8.elementsEqual(snapshot.utf8) else { return }
                task?.cancel()
                reviewed = snapshot
                advice = local.afterRejectedResponse("Délai IA dépassé")
                loading = false
            }

            let result = await NuanceEngine.analyze(snapshot, context: [], details: options)
            guard !Task.isCancelled, generation == token, details == options,
                  draft.utf8.elementsEqual(snapshot.utf8) else { return }
            reviewed = snapshot
            timeout?.cancel()
            timeout = nil
            advice = window.resolve(result, local: local)
            loading = false
        }
    }
    @ViewBuilder private var contextOptions: some View {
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
            Button("Mémoriser ces choix") {
                ContextPreferences.save(details)
                saved = ContextPreferences.saved
            }
        }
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
            Text("Copie locale pendant 2 minutes. Dans le clavier, ouvre Contexte puis touche Coller.").font(.caption)
        }
        #endif
        if details.situation.count > ReviewContext.limit {
            Text("Réduis le contexte à 2 000 caractères.").foregroundStyle(.red)
        }
        Text("Vérifie le texte et retire les noms. Seule l’IA locale interprète le texte libre.").font(.caption)
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Ton message") {
                    #if targetEnvironment(simulator)
                    TextEditor(text: $draft, selection: $testSelection).focused($focused).frame(minHeight: 100)
                    #else
                    TextEditor(text: $draft).focused($focused).frame(minHeight: 100)
                    #endif
                    if let undo, draft.utf8.elementsEqual(undo.after.utf8) {
                        Button("Annuler le remplacement") {
                            guard draft.utf8.elementsEqual(undo.after.utf8) else { return }
                            draft = undo.before
                            self.undo = nil
                        }
                    } else if let hint, advice == nil {
                        Text(hint).foregroundStyle(nuanceBlue).font(.subheadline)
                    }
                    Text("Pour choisir Nuance, maintiens le globe du clavier enfoncé.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if let advice {
                    Section {
                        if !advice.rewrite.isEmpty {
                            Button {
                                guard let reviewed, reviewed.utf8.elementsEqual(draft.utf8),
                                      self.advice == advice else { invalidate(); return }
                                undo = (draft, advice.rewrite)
                                draft = advice.rewrite
                                invalidate()
                            } label: {
                                HStack(spacing: 12) {
                                    Text(advice.rewrite).font(.headline).multilineTextAlignment(.leading)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Image(systemName: "arrow.up.left.circle.fill").font(.title2).accessibilityHidden(true)
                                }.foregroundStyle(nuanceBlue).padding(14)
                                    .background(nuanceBlue.opacity(0.10), in: RoundedRectangle(cornerRadius: 16))
                                    .contentShape(Rectangle())
                            }.buttonStyle(.plain)
                                .accessibilityIdentifier("NuanceHostProposal")
                                .accessibilityHint("Remplacer le brouillon par cette phrase")
                        }
                        Text(advice.counsel).font(.subheadline)
                        Text(advice.source).font(.caption).foregroundStyle(.secondary)
                    } header: { Text(advice.rewrite.isEmpty ? "Conseil" : "Proposition") }
                }
                Section {
                    Button(action: review) {
                        Label(loading ? "Relecture…" : "Relire", systemImage: "sparkles")
                            .font(.headline).frame(maxWidth: .infinity, minHeight: 36)
                    }.disabled(loading || details.situation.count > ReviewContext.limit || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                Section {
                    DisclosureGroup(isExpanded: $showContext) {
                        contextOptions
                    } label: {
                        Label(details.isEmpty ? "Contexte" : "Contexte ajouté", systemImage: "text.bubble")
                    }
                }
                Button("Effacer la session", role: .destructive) { reset() }
            }
            .navigationTitle("Essai privé")
            #if targetEnvironment(simulator)
                .toolbar {
                    if ProcessInfo.processInfo.arguments.contains("-NuanceReplacementFixture") {
                        ToolbarItemGroup(placement: .topBarLeading) {
                            Button("Indice") {
                                draft = "Tu m’en veu"
                                testSelection = TextSelection(insertionPoint: draft.endIndex)
                                focused = true
                            }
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
                }
            #endif
            #if targetEnvironment(simulator)
            .onAppear {
                if ProcessInfo.processInfo.arguments.contains("-NuanceHostFixture") {
                    draft = "Tu m’en veux ? Promis ?"
                }
            }
            #endif
            #if targetEnvironment(simulator) && NUANCE_SWITCH_TRACE
            .onChange(of: focused) {
                let logger = Logger(subsystem: "nuance.simulator", category: "EditorFocus")
                let ticks = Int(ProcessInfo.processInfo.systemUptime * 1000)
                let state = focused ? "gained" : "lost"
                logger.notice("NUANCE_FOCUS \(state, privacy: .public) \(ticks, privacy: .public)")
            }
            #endif
            .onDisappear { reset() }
            .autocorrectionDisabled()
            .onChange(of: draft) {
                if let undo, !draft.utf8.elementsEqual(undo.after.utf8) { self.undo = nil }
                invalidate()
                hint = nil
            }
            .task(id: draft) {
                guard !draft.isEmpty else { return }
                let sample = draft
                do { try await Task.sleep(for: .milliseconds(Typing.localPause)) } catch { return }
                let result = await ReadingCue.compute(sample)
                guard !Task.isCancelled, !loading, draft.utf8.elementsEqual(sample.utf8) else { return }
                hint = result.1
            }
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
