import Foundation

extension ContextExchange {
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
