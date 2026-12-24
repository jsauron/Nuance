import Foundation

// Persist only explicit enumerated choices. Never encode a ReviewContext here.
enum ContextPreferences {
    private static let key = "nuance.manualChoices.v1"
    private static let dateKey = "nuance.savedAt"
    static var expires: Bool {
        get { UserDefaults.standard.bool(forKey: "expireChoices") }
        set {
            UserDefaults.standard.set(newValue, forKey: "expireChoices")
            if newValue && UserDefaults.standard.object(forKey: dateKey) == nil {
                UserDefaults.standard.set(Date(), forKey: dateKey)
            }
            _ = saved
        }
    }
    static var saved: ReviewContext? {
        if expires {
            guard let date = UserDefaults.standard.object(forKey: dateKey) as? Date,
                  (0..<86400).contains(Date().timeIntervalSince(date)) else { forget(); return nil }
        }
        guard let pair = UserDefaults.standard.stringArray(forKey: key), pair.count == 2,
              let intent = Intention(rawValue: pair[1]) else { return nil }
        // A former “Autre” choice supplies no relationship. Keep the intention.
        guard let relation = pair[0] == "Autre" ? Relationship.unspecified : Relationship(rawValue: pair[0]) else { return nil }
        let choices = ReviewContext(relationship: relation, intention: intent)
        return choices.hasPreferences ? choices : nil
    }
    static func save(_ value: ReviewContext) {
        guard value.hasPreferences else { return }
        UserDefaults.standard.set(Date(), forKey: dateKey)
        UserDefaults.standard.set([value.relationship.rawValue, value.intention.rawValue], forKey: key)
    }
    static func forget() {
        UserDefaults.standard.removeObject(forKey: key)
        UserDefaults.standard.removeObject(forKey: dateKey)
    }
}
