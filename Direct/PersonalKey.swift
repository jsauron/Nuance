import Foundation
import Security

/// Only the signed personal beta grants the app and the two extensions the
/// same default access group. Neither the key nor the prompt is a preference.
enum PersonalKey {
    static let enabled = Bundle.main.object(forInfoDictionaryKey: "NuanceRemoteTrial") as? Bool == true
    static let testDraft = "On se retrouve demain ?"
    static var isConfigured: Bool { revision != nil }

    static func ready(_ fullAccess: Bool) -> Bool {
        enabled && fullAccess && isConfigured
    }

    static func valid(_ value: String) -> Bool {
        value.hasPrefix("sk-") && (24 ... 512).contains(value.utf8.count) &&
            value.utf8.allSatisfy { byte in
                (48 ... 57).contains(byte) || (65 ... 90).contains(byte) ||
                    (97 ... 122).contains(byte) || byte == 45 || byte == 95
            }
    }

    static var revision: UUID? {
        guard enabled, let item = Vault.attributes(.credential),
              let label = item[kSecAttrLabel as String] as? String else { return nil }
        return UUID(uuidString: label)
    }

    static func save(_ value: String) -> Bool {
        guard enabled, valid(value) else { return false }
        let id = UUID()
        let stored = Vault.write(.credential, bytes: Data(value.utf8), label: id, replacing: revision)
        return stored && revision == id
    }

    static func remove() -> Bool {
        guard enabled else { return false }
        let status = SecItemDelete(Vault.query(.credential) as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }

    @MainActor
    static func testConnection() async throws {
        guard let current = revision else { throw OpenAIError.invalidKey }
        _ = try await request(MacInput(testDraft, received: "", options: .init()), revision: current) { true }
    }

    // The only two callers are explicit confirmation of the immutable preview
    // and the app's fixed, fictional connection test.
    @MainActor
    static func request(_ input: MacInput, revision expected: UUID,
                        current: @escaping @MainActor () -> Bool) async throws -> MacReply {
        try Task.checkCancellation()
        guard enabled, current(), input.allowed else { throw CancellationError() }
        guard let bytes = Vault.data(.credential, matching: expected),
              let key = String(data: bytes, encoding: .utf8), valid(key) else { throw OpenAIError.invalidKey }
        guard current(), revision == expected else { throw CancellationError() }
        guard Vault.reserve() else { throw OpenAIError.localLimit }
        return try await OpenAIClient.review(input, key: key) {
            current() && revision == expected && !Task.isCancelled
        }
    }
}

private enum Vault {
    enum Item: String { case credential, budget }

    static func query(_ item: Item) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "Nuance.Personal.OpenAI",
         kSecAttrAccount as String: item.rawValue,
         kSecAttrSynchronizable as String: false]
    }

    static func attributes(_ item: Item) -> [String: Any]? {
        var search = query(item)
        search[kSecReturnAttributes as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(search as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? [String: Any]
    }

    static func data(_ item: Item, matching label: UUID) -> Data? {
        var search = query(item)
        search[kSecAttrLabel as String] = label.uuidString
        search[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(search as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    // Conditional update. If a different process already reserved a call or
    // the user removed or changed the key, fail closed instead of retrying.
    static func write(_ item: Item, bytes: Data, label: UUID, replacing previous: UUID?) -> Bool {
        var search = query(item)
        let values: [String: Any] = [
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecAttrLabel as String: label.uuidString,
            kSecValueData as String: bytes
        ]
        if let previous {
            search[kSecAttrLabel as String] = previous.uuidString
            return SecItemUpdate(search as CFDictionary, values as CFDictionary) == errSecSuccess
        }
        search.merge(values) { _, value in value }
        return SecItemAdd(search as CFDictionary, nil) == errSecSuccess
    }

    static func reserve() -> Bool {
        let existing = attributes(.budget)?[kSecAttrLabel as String] as? String
        let previous = existing.flatMap(UUID.init(uuidString:))
        var budget = TrialBudget()
        if let previous {
            guard let bytes = data(.budget, matching: previous),
                  let saved = try? JSONDecoder().decode(TrialBudget.self, from: bytes) else { return false }
            budget = saved
        }
        guard budget.reserve(at: Date()), let data = try? JSONEncoder().encode(budget) else { return false }
        return write(.budget, bytes: data, label: UUID(), replacing: previous)
    }
}

/// Numeric counters only. Shared across connection tests, both keyboards
/// and key changes. These local limits do not cap usage outside this app.
struct TrialBudget: Codable {
    private var month = 0
    private var count = 0
    private var slots: [Date] = []

    mutating func reserve(at now: Date) -> Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let period = 12 * calendar.component(.year, from: now) + calendar.component(.month, from: now)
        guard period >= month, (0 ... 100).contains(count), slots.count <= 5 else { return false }
        slots.removeAll { $0 <= now }
        if period > month {
            month = period
            count = 0
        }
        guard count < 100, slots.count < 5 else { return false }
        count += 1
        slots.append(now.addingTimeInterval(60))
        return true
    }
}
