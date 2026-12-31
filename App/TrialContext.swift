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
    @State private var writingID: UUID?
    @FocusState private var writing: Bool
    @State private var expanded: Choice?
    @State private var captureRevision: UUID?
    @State private var failedEdit: UUID?
    @Environment(\.dynamicTypeSize) private var size
    private enum Choice { case relationship, intention }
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
                        if !session.active.situation.isEmpty {
                            let count = ContextExchange.confirmedTurns(in: session.active.situation).count
                            let summary = count == 0 ? "Note libre" : "\(count) message\(count > 1 ? "s" : "")"
                            Text(summary + " · prochaine relecture").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .accessibilityIdentifier("NuanceTrialContext")
                #if os(iOS)
                    let revision = session.revision
                    if !ContextExchange(session.active.situation).visibleText.isEmpty {
                        Button(copied ? "Copié sur cet iPhone" : "Copier le contexte pour le clavier") {
                            guard session.revision == revision, session.allows(.now, interaction: true), session.preview == nil else { return }
                            let visible = ContextExchange(session.active.situation).visibleText
                            guard !visible.isEmpty else { return }
                            UIPasteboard.general.setItems([["public.utf8-plain-text": visible]],
                                                          options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)])
                            copied = true
                        }
                        Text("Copie locale pendant 2 minutes. Dans le clavier, ouvre Contexte puis touche Coller.").font(.caption)
                    }
                #endif
            }
        }
        .onChange(of: session.revision) { copied = false }
        .onChange(of: session.editorID) {
            writingID = nil
            expanded = nil
        }
        .onChange(of: phase) { if phase == .active { saved = ContextPreferences.saved } }
    }

    @ViewBuilder private func editor(_ preview: ReviewContext) -> some View {
        let revision = session.revision
        let exchange = ContextExchange(preview.situation)
        Label("Contexte", systemImage: "square.3.layers.3d").font(.headline)
        preferences(preview, revision: revision)
        if let writingID {
            transcript(writingID)
        } else {
            if !exchange.lines.isEmpty {
                TrialTurns(exchange: exchange) { value in
                    guard session.revision == revision else { return }
                    guard let value else { failedEdit = revision; return }
                    choices.situation.wrappedValue = value
                }.id(revision)
            }
            importActions(containsText: !preview.situation.isEmpty, revision: revision)
        }
        if let notice = exchange.gapNotice { Text(notice).font(.footnote).foregroundStyle(.secondary) }
        if let issue = exchange.issue {
            Label(issue, systemImage: "exclamationmark.circle").font(.footnote).foregroundStyle(.red)
        } else if failedEdit == revision {
            Text("Modification impossible. Corrige le texte de l’extrait.").font(.footnote).foregroundStyle(.red)
        }
        if !preview.situation.isEmpty {
            Button("Effacer l’extrait", role: .destructive) {
                guard session.revision == revision else { return }
                self.writingID = nil
                choices.situation.wrappedValue = ""
            }
            .accessibilityIdentifier("NuanceTrialClear")
        }
        actions(preview, revision: revision, valid: exchange.issue == nil)
    }

    @ViewBuilder private func actions(_ preview: ReviewContext, revision: UUID, valid: Bool) -> some View {
        let canApply = writingID == nil && valid && failedEdit != revision && captureRevision != revision
        if preview.hasPreferences {
            Toggle("Mémoriser uniquement la relation et l’intention", isOn: $remember)
        }
        Button("Appliquer le contexte") {
            guard session.revision == revision, writingID == nil, captureRevision != revision, canApply else { return }
            session.close(apply: true, at: .now)
            if remember, session.preview == nil, session.active.hasPreferences {
                ContextPreferences.save(session.active)
                saved = ContextPreferences.saved
            }
        }
        .buttonStyle(ActionStyle())
        .disabled(!canApply)
        .opacity(canApply ? 1 : 0.5)
        Button("Annuler") {
            guard session.revision == revision else { return }
            session.close(apply: false, at: .now)
        }
    }

    @ViewBuilder private func transcript(_ id: UUID) -> some View {
        let current = choices
        TextField("Écris ou colle le contexte", text: Binding(
            get: { current.wrappedValue.situation },
            set: { if writingID == id { current.situation.wrappedValue = $0 } }
        ), axis: .vertical)
            .lineLimit(3 ... 8)
            .focused($writing)
            .onAppear { writing = true }
            .accessibilityIdentifier("NuanceTrialTranscript")
        Text("Un message par ligne ou une note libre.").font(.caption).foregroundStyle(.secondary)
        Button("Voir l’aperçu") {
            guard writingID == id else { return }
            writing = false
            writingID = nil
        }
    }

    @ViewBuilder private func importActions(containsText: Bool, revision: UUID) -> some View {
        Button {
            guard session.revision == revision, session.allows(.now, interaction: true) else { return }
            expanded = nil
            session.invalidateCapture()
            writingID = UUID()
        } label: {
            Label(containsText ? "Modifier le texte" : "Écrire ou coller", systemImage: "square.and.pencil")
        }
        #if os(iOS)
            CaptureImport(loading: { busy in
                guard session.revision == revision else { return }
                captureRevision = busy ? revision : nil
            }) { text in
                session.appendCapture(text, revision: revision, at: .now)
            }
            .id(revision)
        #endif
    }

    @ViewBuilder private func preferences(_ preview: ReviewContext, revision: UUID) -> some View {
        selector("Relation", .relationship, Relationship.allCases, choices.relationship)
        selector("Intention", .intention, Intention.allCases, choices.intention)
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

    @ViewBuilder private func selector<T>(_ title: String, _ axis: Choice, _ options: [T],
                                          _ selection: Binding<T>) -> some View where T: Hashable & RawRepresentable, T.RawValue == String {
        let open = expanded == axis
        let selected = selection.wrappedValue
        Button {
            expanded = open ? nil : axis
        } label: {
            HStack {
                Text(title).foregroundStyle(Color.primary)
                Spacer()
                Text(open ? "Fermer" : selected == options.first ? "Non précisée" : selected.rawValue)
                    .fontWeight(.semibold)
                Image(systemName: open ? "chevron.up" : "chevron.down").font(.caption)
            }.foregroundStyle(nuanceBlue)
        }
        if open {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: size.isAccessibilitySize ? 245 : 145))], spacing: 8) {
                ForEach(options, id: \.self) { option in
                    let active = selected == option
                    Button {
                        selection.wrappedValue = option
                        expanded = nil
                    } label: {
                        HStack {
                            if active { Image(systemName: "checkmark") }
                            Text(option == options.first ? "Non précisée" : option.rawValue)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .foregroundStyle(active ? Color.white : Color.primary)
                        .background(active ? Color(red: 0, green: 0.31, blue: 0.72) : nuanceBlue.opacity(0.09),
                                    in: RoundedRectangle(cornerRadius: 12))
                    }
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }.buttonStyle(.plain)
        }
    }
}

private struct TrialTurns: View {
    let exchange: ContextExchange
    let change: (String?) -> Void
    @State private var editing: Int?
    private let blue = Color(red: 0, green: 0.31, blue: 0.72)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            let visible = exchange.lines.filter { !$0.isMasked }
            let mine = visible.filter { $0.speaker == .me }.count
            let other = visible.filter { $0.speaker == .other }.count
            Text(mine + other == 0 ? "Note libre · vérifie le texte" :
                "Du plus ancien au plus récent · \(mine) de moi · \(other) reçu\(other > 1 ? "s" : "")")
                .font(.caption.weight(.medium)).foregroundStyle(.secondary)
            ForEach(exchange.lines.indices, id: \.self) { index in
                let line = exchange.lines[index]
                bubble(line, at: index)
                if editing == index { tools(line, at: index) }
            }
        }.buttonStyle(.plain)
    }

    private func bubble(_ line: ContextExchange.Line, at index: Int) -> some View {
        let mine = line.speaker == .me
        let author = mine ? "Moi" : line.speaker == .other ? "Message reçu" : "Sans auteur"
        return Button {
            editing = editing == index ? nil : index
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("\(index + 1) · \(author)").font(.caption.bold())
                    Spacer()
                    Image(systemName: editing == index ? "chevron.up" : "slider.horizontal.3")
                }
                if line.isQuotation { Label("Citation", systemImage: "quote.opening").font(.caption) }
                Text(line.isMasked ? "Masqué · exclu" : line.text).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .foregroundStyle(mine ? Color.white : Color.primary)
            .background(mine ? blue : nuanceBlue.opacity(0.09), in: RoundedRectangle(cornerRadius: 15))
        }
        .padding(mine ? .leading : .trailing, 24)
        .accessibilityHint("Modifier l’auteur, l’ordre ou le contenu de l’extrait")
        .accessibilityIdentifier("NuanceTrial\(line.isMasked ? "Masked" : "Turn")-\(index)")
    }

    @ViewBuilder private func tools(_ line: ContextExchange.Line, at index: Int) -> some View {
        if !line.isMasked {
            Picker("Auteur du message \(index + 1)", selection: Binding(
                get: { line.speaker },
                set: { change(exchange.settingSpeaker($0, at: index)) }
            )) {
                Text("Non précisé").tag(nil as Speaker?)
                Text("Moi").tag(Speaker.me as Speaker?)
                Text("Reçu").tag(Speaker.other as Speaker?)
            }
            .pickerStyle(.segmented)
        }
        if exchange.mergingWithPrevious(index) != nil {
            Button("Fusionner avec le message précédent") { change(exchange.mergingWithPrevious(index)) }
                .buttonStyle(SecondaryAction())
        }
        HStack {
            Button { change(exchange.moving(index, by: -1)) } label: {
                Image(systemName: "arrow.up")
            }.accessibilityLabel("Déplacer vers le haut").disabled(index == 0)
            Button { change(exchange.moving(index, by: 1)) } label: {
                Image(systemName: "arrow.down")
            }.accessibilityLabel("Déplacer vers le bas").disabled(index + 1 == exchange.lines.count)
            Spacer()
            if !line.isMasked {
                Button { change(exchange.masking(index)) } label: {
                    Image(systemName: "eye.slash")
                }.accessibilityLabel("Masquer ce message").accessibilityIdentifier("NuanceTrialMask-\(index)")
            }
            Button { change(exchange.removing(index)) } label: {
                Image(systemName: "trash")
            }.accessibilityLabel("Retirer ce message")
        }.buttonStyle(SecondaryAction())
    }
}

#if os(iOS)
    private struct CaptureImport: View {
        let loading: (Bool) -> Void
        let append: (String) -> Bool
        @State private var selection: PhotosPickerItem?
        @State private var note = ""

        var body: some View {
            PhotosPicker(selection: $selection, matching: .images) {
                Label("Ajouter une capture", systemImage: "photo")
            }
            .disabled(selection != nil)
            .task(id: selection) {
                guard let selection, !Task.isCancelled else { return }
                loading(true)
                defer {
                    if self.selection == selection {
                        self.selection = nil
                        loading(false)
                    }
                }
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
