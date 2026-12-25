import Foundation
import NaturalLanguage

// One clock per manual review. The computation can finish before the timer
// task is resumed, so check the deadline again at the point of presentation.
struct ReviewWindow {
    let start = ContinuousClock.now
    var deadline: ContinuousClock.Instant { start.advanced(by: .milliseconds(2500)) }
    var elapsed: TimeInterval {
        let duration = start.duration(to: .now).components
        return Double(duration.seconds) + Double(duration.attoseconds) / 1e18
    }

    func resolve(_ result: Advice, local: Advice, now: ContinuousClock.Instant = .now) -> Advice {
        now < deadline ? result : local.afterRejectedResponse("Délai IA dépassé")
    }
}

enum Typing {
    static let azerty = ["azertyuiop", "qsdfghjklm", "wxcvbn’"]
    static let qwerty = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
    static let localPause = 85
    static let modelPause = 550
    static let automaticBudget = 1500
    static func detectLanguage(_ sample: String, preference: String) async -> String {
        guard !Task.isCancelled else { return "fr_FR" }
        return language(sample, preference: preference)
    }
    static func language(_ sample: String, preference: String) -> String {
        if ["fr_FR", "en_US"].contains(preference) { return preference }
        let tail = String(sample.suffix(180))
        if tail.filter({ $0.isLetter }).count >= 7 {
            let recognizer = NLLanguageRecognizer()
            recognizer.languageConstraints = [.french, .english]
            recognizer.processString(tail)
            if recognizer.dominantLanguage == .english { return "en_US" }
            if recognizer.dominantLanguage == .french { return "fr_FR" }
        }
        return Locale.preferredLanguages.first?.hasPrefix("en") == true ? "en_US" : "fr_FR"
    }
    static func wordPrefix(_ before: String) -> String? {
        // A long field need not be scanned to find a short trailing word.
        let tail = before.suffix(33)
        let word = tail.reversed().prefix(while: { $0.isLetter })
        guard (2...32).contains(word.count), word.count < 32 || tail.count > word.count else { return nil }
        return String(word.reversed())
    }

    // Insert only a suffix. An accent change inside the prefix is a correction
    // and requires explicit selection, even if the checker offers it here.
    static func completionSuffix(for word: String, candidate: String) -> String? {
        guard !word.isEmpty, candidate.count > word.count,
              candidate.allSatisfy({ $0.isLetter }),
              candidate.prefix(word.count).lowercased() == word.lowercased() else { return nil }
        return String(candidate.dropFirst(word.count))
    }

    static func startsSentence(_ before: String?) -> Bool {
        guard let before else { return false }
        if before.isEmpty || before.last?.isNewline == true { return true }
        guard before.last?.isWhitespace == true else { return false }
        return before.reversed().first(where: { !$0.isWhitespace }).map { ".!?…".contains($0) } ?? false
    }
    static func punctuation(_ value: String, before: String, language: String) -> String {
        guard language == "fr_FR", ["?", "!", ";", ":"].contains(value),
              let last = before.last, last.isLetter,
              let token = before.split(whereSeparator: { $0.isWhitespace }).last,
              !token.contains("/"), !token.contains("@"), !token.contains("."),
              !["http","https","mailto"].contains(token.lowercased()) else { return value }
        return (value == ":" ? "\u{00A0}" : "\u{202F}") + value
    }
    static func canFinish(_ previous: DraftSnapshot, _ current: DraftSnapshot) -> Bool {
        guard !previous.hasSelection, !current.hasSelection, previous.document == current.document,
              let before = previous.before, let last = before.last, last.isLetter || last.isNumber,
              previous.after == "", current.after == "", let now = current.before else { return false }
        return now.utf8.elementsEqual((before + " ").utf8)
    }
}
