import Foundation
import Security

// The relay credential is random, short-lived and valid only for a single
// pinned server. It cannot be used with the OpenAI API.
struct MacPair: Equatable {
    let address: String
    let expires: Int
    let pin: String
    let token: String
    var label: String { pin.prefix(8).uppercased() }

    init?(_ code: String, now: Date = Date()) {
        guard code.utf8.count < 200 else { return nil }
        let fields = code.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        guard fields.count == 5, fields[0] == "nuance-mac",
              Self.privateAddress(fields[1]), let end = Int(fields[2]),
              end > Int(now.timeIntervalSince1970), end <= Int(now.timeIntervalSince1970) + 14520,
              Self.isDigest(fields[3]), Self.isDigest(fields[4]) else { return nil }
        address = fields[1]
        expires = end
        pin = fields[3]
        token = fields[4]
    }

    private static func isDigest(_ text: String) -> Bool {
        text.utf8.count == 64 && text.utf8.allSatisfy { (48 ... 57).contains($0) || (97 ... 102).contains($0) }
    }

    private static func privateAddress(_ text: String) -> Bool {
        let octets = text.split(separator: ".", omittingEmptySubsequences: false).compactMap { UInt8($0) }
        guard octets.count == 4, octets.map({ String($0) }).joined(separator: ".") == text else { return false }
        return octets[0] == 10 || (octets[0] == 192 && octets[1] == 168) ||
            (octets[0] == 172 && (16 ... 31).contains(octets[1]))
    }
}

enum MacAccess {
    static var enabled: Bool { Bundle.main.object(forInfoDictionaryKey: "NuanceRemoteTrial") as? Bool == true }

    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "Nuance.MacPair",
         kSecAttrAccount as String: "trial",
         kSecAttrSynchronizable as String: false]
    }

    @discardableResult
    static func forget() -> Bool {
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }

    static func save(_ code: String) -> Bool {
        guard enabled, MacPair(code) != nil else { return false }
        var attributes = query
        attributes[kSecValueData as String] = Data(code.utf8)
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        guard forget() else { return false }
        return SecItemAdd(attributes as CFDictionary, nil) == errSecSuccess
    }

    static func read() -> MacPair? {
        guard enabled else { return nil }
        var search = query
        search[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(search as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        guard let pair = MacPair(String(decoding: data, as: UTF8.self)) else { forget(); return nil }
        return pair
    }
}
