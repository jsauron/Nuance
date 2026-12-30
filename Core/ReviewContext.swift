import Foundation

enum Speaker: String, Codable { case me = "Moi", other = "Autre" }
struct Turn: Equatable, Codable {
    let speaker: Speaker
    let text: String
}
enum Relationship: String, Codable, CaseIterable {
    case unspecified = "Relation"
    case new = "Début de relation"
    case partner = "Couple"
    case former = "Ex"
    case friend = "Amitié"
    case work = "Travail"
}
enum Intention: String, Codable, CaseIterable {
    case unspecified = "Intention"
    case interestAndReserve = "Intérêt et réserve"
    case interest = "Montrer mon intérêt"
    case reserve = "Garder ma réserve"
    case boundary = "Poser une limite"
    case clarify = "Clarifier"
    case feeling = "Dire mon ressenti"
}
struct ReviewContext: Equatable, Codable {
    var relationship = Relationship.unspecified
    var intention = Intention.unspecified
    var situation = ""
    static let limit = 2000
    static func appending(_ input: String, to previous: String) -> String? {
        let clean = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let combined = previous.isEmpty ? clean : previous + "\n" + clean
        return clean.isEmpty || combined.count > limit ? nil : combined
    }
    var isEmpty: Bool { self == ReviewContext() }
    var hasPreferences: Bool { relationship != .unspecified || intention != .unspecified }
    var label: String {
        [relationship == .unspecified ? nil : relationship.rawValue,
         intention == .unspecified ? nil : intention.rawValue].compactMap { $0 }.joined(separator: " · ")
    }
}

struct ContextBuffer {
    private(set) var turns: [Turn] = []
    mutating func add(_ text: String, as speaker: Speaker) {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count <= 1000, !cleaned.isEmpty else { return }
        turns.append(Turn(speaker: speaker, text: cleaned))
        if turns.filter({ $0.speaker == speaker }).count > 3,
           let index = turns.firstIndex(where: { $0.speaker == speaker }) {
            turns.remove(at: index)
        }
    }
    mutating func edit(_ index: Int, text: String) -> Bool {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard turns.indices.contains(index), (1 ... 1000).contains(clean.count) else { return false }
        turns[index] = Turn(speaker: turns[index].speaker, text: clean)
        return true
    }
    mutating func clear() { turns.removeAll() }
    mutating func remove(_ index: Int) {
        guard turns.indices.contains(index) else { return }
        turns.remove(at: index)
    }
    mutating func swapAuthor(_ index: Int) -> Bool {
        guard turns.indices.contains(index) else { return false }
        let turn = turns[index]
        let target: Speaker = turn.speaker == .me ? .other : .me
        guard turns.filter({ $0.speaker == target }).count < 3 else { return false }
        turns[index] = Turn(speaker: target, text: turn.text)
        return true
    }
    mutating func importLabeled(_ block: String) {
        // Explicit labeled lines only; ignore unlabeled standalone lines.
        for line in block.split(whereSeparator: \.isNewline) {
            let parts = line.split(separator: ":", maxSplits: 1)
            guard parts.count == 2 else { continue }
            let label = parts[0].trimmingCharacters(in: .whitespaces).lowercased()
            if label == "moi" { add(String(parts[1]), as: .me) }
            else if label == "autre" { add(String(parts[1]), as: .other) }
        }
    }
}

extension ContextBuffer {
    var summary: String {
        let mine = turns.filter { $0.speaker == .me }.count
        return turns.isEmpty ? "Sans contexte" : "\(mine) Moi · \(turns.count - mine) Autre"
    }
    mutating func consume() -> [Turn] {
        defer { clear() }
        return turns
    }
}

// Sleeping or reapplying choices cannot extend a session past its absolute limit.
struct ContextLifetime {
    typealias Instant = ContinuousClock.Instant
    private let limit: Instant
    private(set) var deadline: Instant

    init(at start: Instant) {
        limit = start.advanced(by: .seconds(600))
        deadline = start.advanced(by: .seconds(120))
    }

    mutating func allows(_ now: Instant, interaction: Bool = false) -> Bool {
        guard now < deadline else { return false }
        if interaction { deadline = min(limit, now.advanced(by: .seconds(120))) }
        return true
    }
}

/// A temporary, editable preview. Only the user may confirm the proposed speakers.
struct ContextExchange {
    struct Line {
        let speaker: Speaker?
        let text: String

        init(_ source: String) {
            let labels: [(String, Speaker)] = [
                ("Moi", .me), ("Message reçu", .other), ("Autre", .other)
            ]
            let parts = source.split(maxSplits: 1, omittingEmptySubsequences: false) { $0 == ":" || $0 == "·" }
            if parts.count == 2,
               let label = labels.first(where: { parts[0].trimmingCharacters(in: .whitespaces) == $0.0 }),
               !parts[1].trimmingCharacters(in: .whitespaces).isEmpty {
                speaker = label.1
                text = parts[1].trimmingCharacters(in: .whitespaces)
            } else {
                speaker = nil
                text = source
            }
        }

        static func encoded(_ text: String, by author: Speaker?) -> String {
            guard let author else { return text }
            return (author == .me ? "Moi · " : "Message reçu · ") + text
        }
    }

    let source: [String]
    let lines: [Line]
    let isBlock: Bool

    init(_ text: String) {
        let parts = text.split(whereSeparator: \.isNewline).map(String.init)
        let block = parts.count > 6
        isBlock = block
        source = block ? [text] : parts
        lines = block ? [] : parts.map(Line.init)
    }

    /// Never silently discard an early line when ContextBuffer reaches its limit.
    static func confirmedTurns(in text: String) -> [Turn] {
        guard text.count <= ReviewContext.limit else { return [] }
        let exchange = ContextExchange(text)
        var buffer = ContextBuffer()
        for line in exchange.lines {
            guard let author = line.speaker else { return [] }
            buffer.add(line.text, as: author)
        }
        guard buffer.turns.count == exchange.lines.count else { return [] }
        return buffer.consume()
    }

    // Use one representation per excerpt, both for model input and for the card.
    static func reviewInput(_ choices: ReviewContext) -> (options: ReviewContext, turns: [Turn]) {
        let turns = confirmedTurns(in: choices.situation)
        var options = choices
        if !turns.isEmpty { options.situation = "" }
        return (options, turns)
    }
}

/// The host owns the draft. This state only holds the active choices and their
/// reversible preview. A capture may update its original preview exactly once.
struct TrialContextSession {
    private(set) var active = ReviewContext()
    private(set) var preview: ReviewContext?
    private(set) var editorID = UUID()
    private(set) var revision = UUID()
    private var lifetime: ContextLifetime?
    var deadline: ContextLifetime.Instant? { lifetime?.deadline }

    mutating func allows(_ now: ContextLifetime.Instant, interaction: Bool = false) -> Bool {
        guard lifetime?.allows(now, interaction: interaction) == false else { return true }
        self = Self()
        return false
    }

    mutating func open(at now: ContextLifetime.Instant) {
        guard allows(now, interaction: true) else { return }
        if lifetime == nil { lifetime = ContextLifetime(at: now) }
        preview = active
        editorID = UUID()
        revision = UUID()
    }

    mutating func edit(_ choices: ReviewContext, at now: ContextLifetime.Instant) {
        guard allows(now, interaction: true), preview != nil else { return }
        preview = choices
        revision = UUID()
    }

    // The trial owns a single editor. Clear on erasure or an apparent bulk
    // replacement. An initial or final punctuation mark alone is not continuity.
    mutating func draftEdited(from previous: String, to next: String) {
        guard lifetime != nil else { return }
        let old = previous.trimmingCharacters(in: .whitespacesAndNewlines)
        let new = next.trimmingCharacters(in: .whitespacesAndNewlines)
        if !old.isEmpty, new.isEmpty || !Self.continues(old, as: new) {
            self = Self()
        } else {
            invalidateCapture()
        }
    }

    private static func continues(_ old: String, as new: String) -> Bool {
        if new.hasPrefix(old) { return true }
        let prefix = zip(old, new).prefix(while: ==).count
        let suffix = zip(old.dropFirst(prefix).reversed(), new.dropFirst(prefix).reversed()).prefix(while: ==).count
        let shared = prefix + suffix
        return shared > 0 && shared * 2 >= max(old.count, new.count)
    }

    mutating func invalidateCapture() {
        if preview != nil { revision = UUID() }
    }

    mutating func appendCapture(_ text: String, revision: UUID, at now: ContextLifetime.Instant) -> Bool {
        guard self.revision == revision, allows(now), let preview,
              let combined = ReviewContext.appending(text, to: preview.situation) else { return false }
        self.preview?.situation = combined
        self.revision = UUID()
        return true
    }

    mutating func close(apply: Bool, at now: ContextLifetime.Instant) {
        guard allows(now, interaction: true), let preview else { return }
        if apply {
            guard preview.situation.count <= ReviewContext.limit else { return }
            active = preview
        }
        self.preview = nil
        if active.isEmpty { lifetime = nil }
        revision = UUID()
    }

    /// A preview (including an OCR result) must never reach a model directly.
    mutating func takeReview(at now: ContextLifetime.Instant) -> (options: ReviewContext, turns: [Turn])? {
        guard allows(now, interaction: true), preview == nil else { return nil }
        let input = ContextExchange.reviewInput(active)
        active.situation = ""
        revision = UUID()
        return input
    }
}
