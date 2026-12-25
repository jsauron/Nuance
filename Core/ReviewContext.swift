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
        guard turns.indices.contains(index), (1...1000).contains(clean.count) else { return false }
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
