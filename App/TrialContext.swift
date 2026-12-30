import SwiftUI
#if os(iOS)
    import PhotosUI
    import UIKit
#endif

struct TrialContext: View {
    @Binding var session: TrialContextSession
    let begin: () -> Void
    @State private var saved: ReviewContext?
    @State private var copied = false
    @State private var remember = false
    @Environment(\.scenePhase) private var phase

    private var choices: Binding<ReviewContext> {
        let editor = session.editorID
        return Binding(get: { session.editorID == editor ? session.preview ?? ReviewContext() : ReviewContext() },
                       set: { if session.editorID == editor { session.edit($0, at: .now) } })
    }

    var body: some View {
        Section {
            if let preview = session.preview {
                editor(preview)
            } else {
                Button {
                    saved = ContextPreferences.saved
                    remember = false
                    begin()
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Label(session.active.isEmpty ? "Contexte" : "Contexte ajouté", systemImage: "square.3.layers.3d")
                        if session.active.hasPreferences {
                            Text(session.active.label).font(.subheadline).foregroundStyle(Color.primary)
                        }
                    }
                }
                .accessibilityIdentifier("NuanceTrialContext")
                #if os(iOS)
                    let revision = session.revision
                    if !session.active.situation.isEmpty {
                        Button(copied ? "Copié sur cet iPhone" : "Copier le contexte pour le clavier") {
                            guard session.revision == revision, session.allows(.now, interaction: true), session.preview == nil,
                                  !session.active.situation.isEmpty else { return }
                            UIPasteboard.general.setItems([["public.utf8-plain-text": session.active.situation]],
                                                          options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)])
                            copied = true
                        }
                        Text("Copie locale pendant 2 minutes. Dans le clavier, ouvre Contexte puis touche Coller.").font(.caption)
                    }
                #endif
            }
        }
        .onChange(of: session.revision) { copied = false }
        .onChange(of: phase) { if phase == .active { saved = ContextPreferences.saved } }
    }

    @ViewBuilder private func editor(_ preview: ReviewContext) -> some View {
        let revision = session.revision
        preferences(preview, revision: revision)
        TextField("Écris ou colle le contexte", text: choices.situation, axis: .vertical)
            .lineLimit(3 ... 8)
            .accessibilityIdentifier("NuanceTrialTranscript")
        #if os(iOS)
            CaptureImport { text in
                session.appendCapture(text, revision: revision, at: .now)
            }
            .id(revision)
        #endif
        if preview.situation.count > ReviewContext.limit {
            Text("Réduis le contexte à 2 000 caractères.").foregroundStyle(.red)
        } else if !preview.situation.isEmpty {
            let count = ContextExchange.confirmedTurns(in: preview.situation).count
            Text(count == 0 ? "Note libre · vérifie le texte et retire les noms." :
                "\(count) message\(count > 1 ? "s" : "") · vérifie les auteurs et l’ordre.")
                .font(.caption)
            Button("Effacer l’extrait") {
                guard session.revision == revision else { return }
                choices.situation.wrappedValue = ""
            }
        }
        if preview.hasPreferences {
            Toggle("Mémoriser uniquement la relation et l’intention", isOn: $remember)
        }
        Button("Appliquer le contexte") {
            guard session.revision == revision else { return }
            session.close(apply: true, at: .now)
            if remember, session.preview == nil, session.active.hasPreferences {
                ContextPreferences.save(session.active)
                saved = ContextPreferences.saved
            }
        }
        .buttonStyle(ActionStyle())
        .disabled(preview.situation.count > ReviewContext.limit)
        .opacity(preview.situation.count > ReviewContext.limit ? 0.5 : 1)
        Button("Annuler") {
            guard session.revision == revision else { return }
            session.close(apply: false, at: .now)
        }
    }

    @ViewBuilder private func preferences(_ preview: ReviewContext, revision: UUID) -> some View {
        DisclosureGroup {
            Picker("Relation", selection: choices.relationship) {
                ForEach(Relationship.allCases, id: \.self) { option in
                    Text(option == .unspecified ? "Non précisée" : option.rawValue).tag(option)
                }
            }
            .pickerStyle(.inline)
        } label: {
            LabeledContent("Relation") {
                Text(preview.relationship == .unspecified ? "Non précisée" : preview.relationship.rawValue)
                    .fontWeight(.semibold).foregroundStyle(nuanceBlue)
            }
        }
        DisclosureGroup {
            Picker("Intention", selection: choices.intention) {
                ForEach(Intention.allCases, id: \.self) { option in
                    Text(option == .unspecified ? "Non précisée" : option.rawValue).tag(option)
                }
            }
            .pickerStyle(.inline)
        } label: {
            LabeledContent("Intention") {
                Text(preview.intention == .unspecified ? "Non précisée" : preview.intention.rawValue)
                    .fontWeight(.semibold).foregroundStyle(nuanceBlue)
            }
        }
        if let previous = saved {
            Button("Reprendre · " + previous.label) {
                guard session.revision == revision, ContextPreferences.saved == previous else { saved = nil; return }
                var choices = preview
                choices.relationship = previous.relationship
                choices.intention = previous.intention
                session.edit(choices, at: .now)
            }
            Button("Oublier ces choix", role: .destructive) {
                remember = false
                ContextPreferences.forget()
                saved = nil
            }
        }
    }
}

#if os(iOS)
    private struct CaptureImport: View {
        let append: (String) -> Bool
        @State private var selection: PhotosPickerItem?
        @State private var note = ""

        var body: some View {
            PhotosPicker(selection: $selection, matching: .images) {
                Label("Ajouter une capture", systemImage: "photo")
            }
            .task(id: selection) {
                guard let selection else { return }
                defer { if self.selection == selection { self.selection = nil } }
                note = "Lecture en cours…"
                do {
                    guard let data = try await selection.loadTransferable(type: Data.self) else {
                        if !Task.isCancelled { note = "Image indisponible." }
                        return
                    }
                    try Task.checkCancellation()
                    let result = try await CaptureText.recognize(data)
                    guard !Task.isCancelled, self.selection == selection else { return }
                    if !append(result.joined(separator: "\n")) {
                        note = "Aucun texte lisible ou contexte trop long. Recadre la capture."
                    }
                } catch {
                    if !Task.isCancelled && self.selection == selection { note = "Lecture impossible. Essaie une capture recadrée." }
                }
            }
            if !note.isEmpty { Text(note).font(.caption) }
        }
    }
#endif
