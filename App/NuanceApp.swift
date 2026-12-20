import SwiftUI

@main struct NuanceApp: App {
    var body: some Scene { WindowGroup { NuanceHome() } }
}
struct SandboxView: View {
    @State private var draft = ""
    @State private var transcript = ""
    @State private var details = ReviewContext()
    @State private var saved = ContextPreferences.saved
    @State private var captureID = UUID()
    @State private var copied = false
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
                    TextEditor(text: $draft).frame(minHeight: 100)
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
                    TextField("Résume la situation en une phrase", text: $details.situation, axis: .vertical)
                    if !details.situation.isEmpty {
                        Text("La situation est destinée à l’IA locale. Les règles seules ne l’interprètent pas.").font(.caption)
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
                #if os(iOS)
                CaptureImport(transcript: $transcript).id(captureID)
                #endif
                Section("Contexte facultatif — une ligne par message") {
                    Text("Moi: … / Autre: … (3 derniers messages par personne)")
                        .font(.caption).foregroundStyle(.secondary)
                    TextEditor(text: $transcript).frame(minHeight: 85)
                    Text(parsed.summary).font(.caption.bold())
                    ForEach(Array(parsed.turns.enumerated()), id: \.offset) { _, turn in
                        Text(turn.speaker.rawValue + " · " + turn.text)
                            .padding(10)
                            .background(turn.speaker == .me ? nuanceBlue.opacity(0.16) : Color.secondary.opacity(0.12),
                                        in: RoundedRectangle(cornerRadius: 14))
                            .frame(maxWidth: .infinity, alignment: turn.speaker == .me ? .trailing : .leading)
                    }
                    #if os(iOS)
                    if !parsed.turns.isEmpty {
                        Button(copied ? "Copié · coller via Échange" : "Copier les messages pour le clavier") {
                            let text = parsed.turns.map { $0.speaker.rawValue + ": " + $0.text }.joined(separator: "\n")
                            UIPasteboard.general.setItems([["public.utf8-plain-text": text]],
                                options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)])
                            copied = true
                        }
                        Text("Sur demande uniquement. Le presse-papiers de cet iPhone garde la copie jusqu’à 2 minutes. Dans le clavier, touche la bulle puis Échange.").font(.caption)
                    }
                    #endif
                    Text("Les lignes sans auteur reconnu ou dépassant 1 000 caractères sont ignorées.").font(.caption)
                }
                Button(loading ? "Analyse…" : "Analyser") {
                    let snapshot = draft
                    let contextSnapshot = transcript
                    let options = details
                    generation += 1
                    let token = generation
                    var context = ContextBuffer()
                    context.importLabeled(transcript)
                    let turns = context.turns
                    loading = true
                    advice = nil
                    task = Task {
                        let result = await NuanceEngine.analyze(snapshot, context: turns, details: options)
                        if generation == token && details == options {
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
            .onChange(of: transcript) { invalidate(); copied = false }
            .onChange(of: details) {
                if details.situation.count > 400 { details.situation = String(details.situation.prefix(400)) }
                invalidate()
            }
            .onChange(of: phase) { if phase == .background { reset() }; if phase == .active { saved = ContextPreferences.saved } }
            .opacity(phase == .active ? 1 : 0)
        }
    }
}

#if os(iOS)
import PhotosUI
import Vision
import UIKit

private struct ScannedLine: Identifiable {
    let id = UUID()
    var text: String
    var author: Speaker?
}

private struct CaptureImport: View {
    @Binding var transcript: String
    @State private var selection: PhotosPickerItem?
    @State private var lines = [ScannedLine]()
    @State private var note = ""
    @Environment(\.scenePhase) private var phase

    nonisolated private static func recognize(_ data: Data) async throws -> [String] {
        try Task.checkCancellation()
        let request = VNRecognizeTextRequest()
        request.recognitionLanguages = ["fr-FR", "en-US"]
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        try VNImageRequestHandler(data: data, options: [:]).perform([request])
        try Task.checkCancellation()
        var groups = [String]()
        var previous: CGRect?
        for observation in (request.results ?? []).sorted(by: { $0.boundingBox.midY > $1.boundingBox.midY }) {
            try Task.checkCancellation()
            let box = observation.boundingBox
            guard box.maxY < 0.93, box.minY > 0.055,
                  var text = observation.topCandidates(1).first?.string else { continue }
            // Suppress common timestamps and mask contact details before displaying the editable preview.
            if text.range(of: #"^\d{1,2}:\d{2}(\s*[AP]M)?$"#, options: .regularExpression) != nil { continue }
            for pattern in [#"(?i)[\w.+-]+@[\w.-]+\.\w+"#, #"\+?\d(?:[ .()-]*\d){7,}"#, #"(?i)https?://\S+"#] {
                text = text.replacingOccurrences(of: pattern, with: "[masqué]", options: .regularExpression)
            }
            if let last = previous, !groups.isEmpty,
               abs(box.minX - last.minX) < 0.022,
               abs(box.height - last.height) < last.height * 0.35,
               last.minY - box.maxY >= -0.003, last.minY - box.maxY < last.height * 0.65 {
                groups[groups.count - 1] += " " + text
            } else { groups.append(text) }
            previous = box
        }
        return groups
    }
    private var selected: [ScannedLine] { lines.filter { $0.author != nil } }
    private var valid: Bool {
        !selected.isEmpty && selected.filter { $0.author == .me }.count <= 3 &&
        selected.filter { $0.author == .other }.count <= 3 &&
        selected.allSatisfy { (1...1000).contains($0.text.trimmingCharacters(in: .whitespacesAndNewlines).count) && !$0.text.contains(where: \.isNewline) }
    }
    private func clear() {
        selection = nil
        lines = []
        note = ""
    }
    var body: some View {
        Section("Capture d’écran") {
            PhotosPicker(selection: $selection, matching: .images) {
                Label("Choisir une capture", systemImage: "photo")
            }
            Text("Lignes proches regroupées, coordonnées courantes masquées. Vérifie les groupes et retire les noms ou notifications restants. Uniquement les extraits avec auteur seront utilisés.").font(.caption)
            if !note.isEmpty { Text(note).font(.caption) }
            ForEach($lines) { $line in
                VStack(alignment: .leading) {
                    TextField("Message", text: $line.text, axis: .vertical)
                    if line.text.contains(" ") {
                        Button("Séparer en deux extraits") {
                            guard let index = lines.firstIndex(where: { $0.id == line.id }) else { return }
                            let words = line.text.split(separator: " ")
                            guard words.count > 1 else { return }
                            let cut = words.count / 2
                            lines.replaceSubrange(index...index, with: [
                                ScannedLine(text: words.prefix(cut).joined(separator: " ")),
                                ScannedLine(text: words.dropFirst(cut).joined(separator: " "))
                            ])
                        }.buttonStyle(.borderless)
                    }
                    Picker("Auteur", selection: $line.author) {
                        Text("Ignorer").tag(nil as Speaker?)
                        Text("Moi").tag(Speaker.me as Speaker?)
                        Text("Autre").tag(Speaker.other as Speaker?)
                    }.pickerStyle(.segmented)
                }
            }
            if !lines.isEmpty {
                Text("3 lignes par personne au maximum, 1 000 caractères par ligne.").font(.caption)
                Button("Remplacer le contexte avec les lignes choisies") {
                    guard valid else { return }
                    transcript = selected.compactMap { line in
                        line.author.map { $0.rawValue + ": " + line.text }
                    }.joined(separator: "\n")
                    clear()
                }.disabled(!valid)
                Button("Retirer la capture", role: .destructive) { clear() }
            }
        }
        .task(id: selection) {
            guard let selection else { return }
            lines = []
            note = "Lecture en cours…"
            do {
                guard let data = try await selection.loadTransferable(type: Data.self) else {
                    if !Task.isCancelled { note = "Image indisponible." }
                    return
                }
                let result = try await Self.recognize(data)
                guard !Task.isCancelled, self.selection == selection else { return }
                lines = result.map { ScannedLine(text: $0) }
                note = lines.isEmpty ? "Aucun texte reconnu." : "Vérifie l’ordre et l’auteur de chaque ligne."
            } catch {
                if !Task.isCancelled && self.selection == selection { note = "Lecture impossible. Essaie une capture recadrée." }
            }
        }
        .onChange(of: phase) { if phase == .background { clear() } }
        .onDisappear { clear() }
    }
}
#endif
