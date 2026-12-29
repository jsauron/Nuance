import Foundation

struct DraftSnapshot: Equatable {
    let document: UUID
    let selected: String?
    let before: String?
    let after: String?
    var hasSelection: Bool { selected?.isEmpty == false }
    var draft: String {
        if let selected, !selected.isEmpty { return selected }
        return (before ?? "") + (after ?? "")
    }
    // Swift String equality normalizes Unicode. Editing requires byte-for-byte identity.
    static func == (lhs: Self, rhs: Self) -> Bool {
        func identical(_ a: String?, _ b: String?) -> Bool {
            switch (a,b) {
            case (nil,nil): return true
            case let (a?,b?): return a.utf8.elementsEqual(b.utf8)
            default: return false
            }
        }
        return lhs.document == rhs.document && identical(lhs.selected, rhs.selected) &&
            identical(lhs.before, rhs.before) && identical(lhs.after, rhs.after)
    }
    // Selection handles move through intermediate ranges. Keep the card only
    // while all visible bytes still match. This never authorizes an edit.
    func sameComposition(as current: Self) -> Bool {
        guard document == current.document else { return false }
        if self == current { return true }
        guard let oldLeft = before, let oldRight = after,
              let newLeft = current.before, let newRight = current.after else { return false }
        return (oldLeft + (selected ?? "") + oldRight).utf8.elementsEqual(
            (newLeft + (current.selected ?? "") + newRight).utf8)
    }
    func sameVisibleDraft(as current: Self) -> Bool {
        guard !hasSelection, document == current.document, before != nil, after != nil,
              let left = current.before, let right = current.after else { return false }
        return draft.utf8.elementsEqual((left + (current.selected ?? "") + right).utf8)
    }
    func confirmsInsertion(_ current: Self, of value: String) -> Bool {
        guard canReplace(self, with: value), document == current.document,
              !current.hasSelection, let left = current.before, let right = current.after,
              let before, let after else { return false }
        return (before + value).utf8.elementsEqual(left.utf8) && right.utf8.elementsEqual(after.utf8)
    }
    func acceptsSelection(_ current: Self, replacement: String) -> Bool {
        guard !hasSelection, before != nil, after != nil,
              document == current.document, let selected = current.selected,
              current.before == "", current.after == "",
              selected.utf8.elementsEqual(draft.utf8) else { return false }
        return current.canReplace(current, with: replacement)
    }
    func canReplace(_ current: Self, with value: String) -> Bool {
        guard let selected, before != nil, after != nil, self == current,
              !selected.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              selected.count <= 2000, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !value.contains(where: \.isNewline), value != selected else { return false }
        return true
    }
}
