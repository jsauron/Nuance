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
        hint = nil
        loading = false
    }
    private func reset() {
        invalidate()
        draft = ""
        undo = nil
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
                            .accessibilityIdentifier("NuanceHostHint")
                    }
                    if draft.isEmpty {
                        Text("Pour choisir Nuance, maintiens le globe du clavier enfoncé.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Section {
                    if let advice, let reviewed {
                        let card = ReviewPresentation(advice: advice, draft: reviewed, options: details, passage: nil)
                        TrialReview(card: card) {
                            guard reviewed.utf8.elementsEqual(draft.utf8), self.reviewed?.utf8.elementsEqual(reviewed.utf8) == true,
                                  self.advice == advice,
                                  !card.rewrite.isEmpty else { invalidate(); return }
                            undo = (draft, card.rewrite)
                            draft = card.rewrite
                            invalidate()
                        } keep: {
                            invalidate()
                            focused = true
                        }
                    } else {
                        Button(action: review) {
                            Label(loading ? "Relecture…" : "Relire", systemImage: "sparkles")
                        }
                        .buttonStyle(ActionStyle())
                        .disabled(!canReview)
                        .opacity(canReview ? 1 : 0.55)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                    }
                }
                Section {
                    DisclosureGroup(isExpanded: $showContext) {
                        contextOptions
                    } label: {
                        Label(details.isEmpty ? "Contexte" : "Contexte ajouté", systemImage: "square.3.layers.3d")
                    }
                }
                Button("Effacer la session", role: .destructive) { reset() }
            }
            .scrollContentBackground(.hidden)
            .background(NuanceCanvas())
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
            }
            .task(id: draft) {
                guard !draft.isEmpty, !loading, advice == nil else { return }
                let token = generation
                let sample = draft
                do { try await Task.sleep(for: .milliseconds(Typing.localPause)) } catch { return }
                let result = await ReadingCue.compute(sample)
                guard !Task.isCancelled, generation == token, !loading, advice == nil,
                      draft.utf8.elementsEqual(sample.utf8) else { return }
                hint = result.1
            }
            .onChange(of: details) { invalidate(); copied = false }
            .onChange(of: phase) { if phase == .background { reset() }; if phase == .active { saved = ContextPreferences.saved } }
            .opacity(phase == .active ? 1 : 0)
        }
    }

    private var canReview: Bool {
        !loading && details.situation.count <= ReviewContext.limit && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

private struct TrialReview: View {
    let card: ReviewPresentation
    let apply: () -> Void
    let keep: () -> Void
    @Environment(\.dynamicTypeSize) private var size

    private var badgeColor: Color {
        switch card.kind {
        case .keep: return Color(red: 0, green: 0.40, blue: 0.29)
        case .pause: return Color(red: 0.72, green: 0.04, blue: 0.16)
        case .proposal: return Color(red: 0.01, green: 0.29, blue: 0.63)
        case .review: return Color(red: 0.66, green: 0.25, blue: 0)
        }
    }

    var body: some View {
        let row = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
        VStack(alignment: .leading, spacing: 10) {
            row {
                Text(card.kind.rawValue).font(.caption.bold()).foregroundStyle(.white)
                    .padding(.horizontal, 9).padding(.vertical, 5).background(badgeColor, in: Capsule())
                Text(card.origin).font(.caption).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: size.isAccessibilitySize ? .leading : .trailing)
            }
            Text(card.reason).font(.callout).foregroundStyle(nuanceBlue)
            if !card.rewrite.isEmpty {
                Button(action: apply) {
                    row {
                        Text(card.rewrite).multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        HStack(spacing: 5) {
                            Text("Remplacer")
                            Image(systemName: "arrow.up.right")
                        }.font(.footnote.bold()).fixedSize(horizontal: true, vertical: false)
                    }
                }
                .buttonStyle(ActionStyle())
                .accessibilityLabel(card.rewrite)
                .accessibilityIdentifier("NuanceHostProposal")
                .accessibilityHint("Remplacer le brouillon par cette phrase")
            }
            Button(card.rewrite.isEmpty ? "Retour au clavier" : "Garder mes mots", action: keep)
                .buttonStyle(SecondaryAction()).frame(maxWidth: .infinity)
            if !card.more.isEmpty {
                DisclosureGroup("Pourquoi ?") {
                    Text(card.more).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
                }.font(.subheadline)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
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
