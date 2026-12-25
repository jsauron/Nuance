import Foundation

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

    private let source: [String]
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

    func changingSpeaker(at index: Int) -> String? {
        guard lines.indices.contains(index) else { return nil }
        let next: Speaker? = switch lines[index].speaker {
        case nil: .me
        case .me: .other
        case .other: nil
        }
        return replacing(index, with: Line.encoded(lines[index].text, by: next))
    }

    func removing(_ index: Int) -> String? {
        replacing(index, with: "")
    }

    func editing(_ index: Int?, text: String) -> String? {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let index else { return ReviewContext.appending(clean, to: source.joined(separator: "\n")) }
        guard source.indices.contains(index), !clean.isEmpty else { return nil }
        if isBlock { return clean.count <= ReviewContext.limit ? clean : nil }
        guard !clean.contains(where: \.isNewline) else { return nil }
        return replacing(index, with: Line.encoded(clean, by: lines[index].speaker))
    }

    private func replacing(_ index: Int, with text: String) -> String? {
        guard source.indices.contains(index) else { return nil }
        var updated = source
        if text.isEmpty { updated.remove(at: index) } else { updated[index] = text }
        let edited = updated.joined(separator: "\n")
        return edited.count <= ReviewContext.limit ? edited : nil
    }
}
