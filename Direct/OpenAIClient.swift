import Foundation

enum OpenAIError: Error, Equatable {
    case invalidKey, permission, limit, localLimit, unavailable, invalidReply

    var message: String {
        switch self {
        case .invalidKey: "Clé refusée. Vérifie ta clé dans Nuance."
        case .permission: "Cette clé doit autoriser l’API Responses et le modèle GPT-5.4 mini."
        case .localLimit: "Budget indisponible ou limite atteinte. Vérifie la consommation dans Nuance."
        case .limit: "Limite OpenAI atteinte. Vérifie ton crédit ou réessaie plus tard."
        case .unavailable: "OpenAI indisponible. Vérifie ta connexion ou réessaie plus tard."
        case .invalidReply: "Relecture impossible à vérifier. Ton texte est inchangé."
        }
    }
}

enum OpenAIClient {
    @MainActor
    static func review(_ input: MacInput, key: String, valid: @MainActor () -> Bool = { true }) async throws -> MacReply {
        guard PersonalKey.enabled else { throw OpenAIError.unavailable }
        guard !Task.isCancelled, valid() else { throw CancellationError() }
        let request = try OpenAIContract.request(input, key: key)
        let session = URLSession(configuration: configuration(), delegate: NoRedirect(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let ticket = try await PersonalKey.reserve()
        // This is the only point where we can prove no request has left the device.
        guard ticket.current(at: Date()), !Task.isCancelled, valid() else {
            await PersonalKey.settle(ticket, cost: 0)
            throw CancellationError()
        }
        return try await approved(key: key, valid: valid) {
            let (bytes, response) = try await session.bytes(for: request)
            try check(response)
            let data = try await collect(bytes)
            if let amount = ResponseCost.amount(for: data) {
                await PersonalKey.settle(ticket, cost: amount)
            }
            return data
        }
    }

    // Recheck the active preview immediately before dispatch and when the one response returns.
    @MainActor
    static func approved(key: String, valid: @MainActor () -> Bool,
                         send: @MainActor () async throws -> Data) async throws -> MacReply {
        guard !Task.isCancelled, valid() else { throw CancellationError() }
        let data: Data
        do {
            data = try await send()
        } catch {
            guard !Task.isCancelled, valid(), !(error is CancellationError) else { throw CancellationError() }
            throw error as? OpenAIError ?? .unavailable
        }
        guard !Task.isCancelled, valid() else { throw CancellationError() }
        return try OpenAIContract.reply(data, key: key)
    }

    static func configuration() -> URLSessionConfiguration {
        let options = URLSessionConfiguration.ephemeral
        options.urlCache = nil
        options.urlCredentialStorage = nil
        options.httpCookieStorage = nil
        options.httpShouldSetCookies = false
        options.waitsForConnectivity = false
        options.timeoutIntervalForResource = 10
        return options
    }

    static func check(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse, http.url?.absoluteString == OpenAIContract.endpoint else {
            throw OpenAIError.invalidReply
        }
        switch http.statusCode {
        case 401: throw OpenAIError.invalidKey
        case 403: throw OpenAIError.permission
        case 429: throw OpenAIError.limit
        case 200:
            guard http.expectedContentLength <= OpenAIContract.maximumBytes else { throw OpenAIError.invalidReply }
        default: throw OpenAIError.unavailable
        }
    }

    // Also cap decompressed responses without Content-Length. Never persist raw provider errors.
    private static func collect(_ bytes: URLSession.AsyncBytes) async throws -> Data {
        var data = Data()
        for try await byte in bytes {
            guard data.count < OpenAIContract.maximumBytes else { throw OpenAIError.invalidReply }
            data.append(byte)
        }
        return data
    }

    final class NoRedirect: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask,
                        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                        completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }
}
