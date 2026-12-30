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
    @Environment(\.colorScheme) private var appearance
    @State private var draft = ""
    @State private var editRevision = 0
    // Observe each editor write immediately, including canonically equivalent
    // UTF-8 changes which SwiftUI's String equality would otherwise coalesce.
    private var draftInput: Binding<String> {
        Binding(get: { draft }, set: { next in
            guard !draft.utf8.elementsEqual(next.utf8) else { return }
            if validSession(interaction: true) { context.draftEdited(from: draft, to: next) }
            invalidate()
            undo = nil
            draft = next
            editRevision += 1
        })
    }
    #if targetEnvironment(simulator)
        @State private var testSelection: TextSelection?
    #endif
    @FocusState private var focused: Bool
    @State private var reviewed: String?
    @State private var undo: (before: String, after: String)?
    @State private var hint: String?

    @State private var context = TrialContextSession()
    @State private var card: ReviewPresentation?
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
        card = nil
        reviewed = nil
        hint = nil
        loading = false
    }
    private func reset() {
        invalidate()
        draft = ""
        editRevision += 1
        undo = nil
        context = TrialContextSession()
    }
    private func validSession(interaction: Bool = false) -> Bool {
        if context.allows(.now, interaction: interaction) { return true }
        invalidate()
        undo = nil
        hint = "Contexte expiré. Ton message reste dans l’essai."
        return false
    }
    private func review() {
        guard canReview, validSession(), let (options, turns) = context.takeReview(at: .now) else { return }
        focused = false
        invalidate()
        let snapshot = draft
        let token = generation
        let revision = context.revision
        let window = ReviewWindow()
        loading = true
        func current() -> Bool {
            !Task.isCancelled && generation == token && loading && context.revision == revision && validSession() &&
                draft.utf8.elementsEqual(snapshot.utf8)
        }
        func finish(_ advice: Advice, alternative: Advice? = nil) {
            reviewed = snapshot
            card = ReviewPresentation(advice: advice, draft: snapshot, options: options,
                                      passage: Advice.passage(advice.signal, in: snapshot),
                                      turns: turns, alternative: alternative)
            loading = false
            timeout?.cancel()
            timeout = nil
            task = nil
        }
        task = Task {
            guard current() else { return }
            let local = await NuanceEngine.initialReview(snapshot, details: options, context: turns)
            guard current() else { return }
            if turns.isEmpty, NuanceEngine.readyLocally(local, details: options) {
                finish(local)
                return
            }
            hint = local.counsel
            timeout = Task {
                do { try await Task.sleep(until: window.deadline, clock: .continuous) } catch { return }
                guard current() else { return }
                task?.cancel()
                finish(local.afterRejectedResponse("Délai IA dépassé"))
            }
            let result = await NuanceEngine.analyze(snapshot, context: turns, details: options)
            guard current() else { return }
            finish(window.resolve(result, local: local), alternative: local)
        }
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Ton message") {
                    #if targetEnvironment(simulator)
                        TextEditor(text: draftInput, selection: $testSelection).focused($focused).frame(minHeight: 100)
                    #else
                        TextEditor(text: draftInput).focused($focused).frame(minHeight: 100)
                    #endif
                    if let undo, draft.utf8.elementsEqual(undo.after.utf8) {
                        Button("Annuler le remplacement") {
                            guard validSession(interaction: true), draft.utf8.elementsEqual(undo.after.utf8) else { return }
                            draft = undo.before
                            invalidate()
                            editRevision += 1
                            self.undo = nil
                        }
                    } else if let hint, card == nil {
                        Text(hint).foregroundStyle(nuanceBlue).font(.subheadline)
                            .accessibilityIdentifier("NuanceHostHint")
                    }
                    if draft.isEmpty {
                        Text("Pour choisir Nuance, maintiens le globe du clavier enfoncé.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Section {
                    if let card, let reviewed {
                        let token = generation
                        TrialReview(card: card) { local in
                            guard generation == token, validSession(interaction: true),
                                  reviewed.utf8.elementsEqual(draft.utf8), self.reviewed?.utf8.elementsEqual(reviewed.utf8) == true,
                                  let text = local ? card.alternative : Optional(card.rewrite), !text.isEmpty else { invalidate(); return }
                            undo = (draft, text)
                            draft = text
                            invalidate()
                            editRevision += 1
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
                TrialContext(session: $context) {
                    guard validSession() else { return }
                    focused = false
                    invalidate()
                    undo = nil
                    context.open(at: .now)
                }
                Button("Effacer la session", role: .destructive) { reset() }
            }
            .scrollContentBackground(.hidden)
            .background(NuanceCanvas())
            .navigationTitle("Essai privé")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                .toolbarColorScheme(appearance, for: .navigationBar)
                .toolbarBackground(Color(uiColor: .systemGroupedBackground), for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
            #endif
            #if targetEnvironment(simulator)
            .toolbar {
                if ProcessInfo.processInfo.arguments.contains("-NuanceReplacementFixture") {
                    ToolbarItemGroup(placement: .topBarLeading) {
                        Button("Indice") {
                            invalidate()
                            draft = "Tu m’en veu"
                            editRevision += 1
                            testSelection = TextSelection(insertionPoint: draft.endIndex)
                            focused = true
                        }
                        Button("Sélection test") {
                            invalidate()
                            draft = "Avant Tu m’en veux ? Promis ? Après"
                            editRevision += 1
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
                #if NUANCE_GALLERY
                    if ProcessInfo.processInfo.arguments.contains("-NuanceTrialContextFixture") {
                        draft = "Jeudi me convient"
                        context.open(at: .now)
                        context.edit(ReviewContext(relationship: .friend, intention: .reserve,
                                                   situation: "Moi · Jeudi ?\nMessage reçu · Oui"), at: .now)
                    }
                #endif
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
            .task(id: editRevision) {
                guard !draft.isEmpty, !loading, card == nil else { return }
                let token = generation
                let sample = draft
                do { try await Task.sleep(for: .milliseconds(Typing.localPause)) } catch { return }
                let result = await ReadingCue.compute(sample)
                guard !Task.isCancelled, generation == token, !loading, card == nil,
                      draft.utf8.elementsEqual(sample.utf8) else { return }
                hint = result.1
            }
            .task(id: context.deadline != nil) {
                while !Task.isCancelled, let deadline = context.deadline {
                    do { try await Task.sleep(until: deadline, clock: .continuous) } catch { return }
                    guard !Task.isCancelled, validSession() else { return }
                }
            }
            .onChange(of: phase) {
                if phase == .background { reset() }
                if phase == .active { _ = validSession() }
            }
            .opacity(phase == .active ? 1 : 0)
        }
    }

    private var canReview: Bool {
        !loading && context.preview == nil && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

private struct TrialReview: View {
    let card: ReviewPresentation
    let apply: (Bool) -> Void
    @State private var local = false
    @State private var expanded = false
    private var proposed: String { local ? card.alternative ?? card.rewrite : card.rewrite }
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
        let stacked = size.isAccessibilitySize || proposed.count > 34
        let buttonLayout = stacked ? AnyLayout(VStackLayout(alignment: .trailing)) : AnyLayout(HStackLayout())
        VStack(alignment: .leading, spacing: 10) {
            if !size.isAccessibilitySize { heading(row) }
            Text(card.reason).font(.callout).foregroundStyle(nuanceBlue)
            if !proposed.isEmpty {
                Button { apply(local) } label: {
                    buttonLayout {
                        Text(proposed).multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Label("Remplacer", systemImage: "arrow.up.right")
                            .font(.footnote.bold())
                    }
                }
                .buttonStyle(ActionStyle())
                .accessibilityLabel(proposed)
                .accessibilityIdentifier("NuanceHostProposal")
                .accessibilityHint("Remplacer le brouillon par cette phrase")
                .contextMenu {
                    if card.alternative != nil { variantButton }
                    if !card.more.isEmpty { Button("Pourquoi ?") { expanded = true } }
                }
            }
            Button(proposed.isEmpty ? "Retour au clavier" : "Garder mes mots", action: keep)
                .buttonStyle(SecondaryAction()).frame(maxWidth: .infinity)
            if card.alternative != nil { variantButton.buttonStyle(SecondaryAction()) }
            if !card.more.isEmpty {
                DisclosureGroup("Pourquoi ?", isExpanded: $expanded) {
                    Text(card.more).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
                }.font(.subheadline)
            }
            if size.isAccessibilitySize { heading(row) }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var variantButton: some View {
        Button(local ? "Version Apple" : "Version locale") { local.toggle() }
    }

    private func heading(_ row: AnyLayout) -> some View {
        row {
            Text(card.kind.rawValue).font(.caption.bold()).foregroundStyle(.white)
                .padding(.horizontal, 9).padding(.vertical, 5).background(badgeColor, in: Capsule())
            Text(local ? card.localOrigin : card.origin).font(.caption).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: size.isAccessibilitySize ? .leading : .trailing)
        }
    }
}
