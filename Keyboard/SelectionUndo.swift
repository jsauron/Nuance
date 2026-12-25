import Foundation

// Created only after a confirmed host echo. No document traversal or inferred deletion.
struct SelectionUndo {
    private let expected: DraftSnapshot
    private let original: String
    private let expires: TimeInterval

    init?(selection: DraftSnapshot, insertion: String, confirmed: DraftSnapshot, now: TimeInterval) {
        guard selection.confirmsInsertion(confirmed, of: insertion), let text = selection.selected else { return nil }
        let expected = DraftSnapshot(document: selection.document, selected: insertion,
                                     before: selection.before, after: selection.after)
        guard expected.canReplace(expected, with: text) else { return nil }
        self.expected = expected
        original = text
        expires = now + 10
    }

    func mayKeep(_ current: DraftSnapshot, now: TimeInterval) -> Bool {
        now < expires && expected.sameComposition(as: current)
    }

    func restoration(_ current: DraftSnapshot, now: TimeInterval) -> String? {
        guard now < expires, expected.canReplace(current, with: original) else { return nil }
        return original
    }
}
