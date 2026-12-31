import Foundation

struct MacInput: Codable, Equatable {
    let draft: String
    let received: String
    let relation: String
    let intention: String

    init(_ draft: String, received: String, options: ReviewContext) {
        self.draft = draft
        self.received = received
        relation = options.relationship == .unspecified ? "" : options.relationship.rawValue
        intention = options.intention == .unspecified ? "" : options.intention.rawValue
    }

    var allowed: Bool {
        (relation.isEmpty || Relationship(rawValue: relation) != nil) &&
            (intention.isEmpty || Intention(rawValue: intention) != nil) &&
            Self.fits(draft, received, relation, intention) && RemotePrivacy.allows(draft: draft, received: received)
    }

    static func fits(_ draft: String, _ received: String, _ relation: String, _ intention: String) -> Bool {
        let fields = ["draft": draft, "received": received, "relation": relation, "intention": intention]
        guard fields.values.reduce(0, { $0 + $1.utf8.count }) <= 3200,
              let data = try? JSONEncoder().encode(fields) else { return false }
        // Preserve the input budget used to qualify the structured response.
        return data.count + 132 <= 4096
    }
}

struct MacReply: Decodable {
    let id: String
    let action: String?
    let rewrite: String?
    let question: String?
    let error: String?
}
