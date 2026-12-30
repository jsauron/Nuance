extension ContextLifetime {
    static func canCarryPrivateText(from earlier: DraftSnapshot?, to current: DraftSnapshot) -> Bool {
        guard let earlier, earlier.before != nil, earlier.after != nil,
              current.before != nil, current.after != nil else { return false }
        return earlier.sameComposition(as: current)
    }
}
