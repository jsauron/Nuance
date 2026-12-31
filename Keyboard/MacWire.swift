import CryptoKit
import Foundation
import Network
import Security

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
        Self.fits(draft, received, relation, intention) && RemotePrivacy.allows(draft: draft, received: received)
    }

    static func fits(_ draft: String, _ received: String, _ relation: String, _ intention: String) -> Bool {
        let fields = ["draft": draft, "received": received, "relation": relation, "intention": intention]
        guard fields.values.reduce(0, { $0 + $1.utf8.count }) <= 3200,
              let data = try? JSONEncoder().encode(fields) else { return false }
        // Fixed overhead of the UUID, bearer, three field names and final LF.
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

// One TLS connection per user gesture. No redirects, HTTP proxy, cookies,
// background traffic, durable cache or transparent request retry.
@MainActor
final class MacWire {
    private struct Request: Encodable {
        let id: String
        let token: String
        let input: MacInput
    }

    private let connection: NWConnection
    private let id = UUID().uuidString
    private let deadline = ContinuousClock.now.advanced(by: .seconds(12))
    private var timer: Task<Void, Never>?
    private var buffer = Data()
    private var completion: ((MacReply?) -> Void)?
    private var pending: (() -> Request?)?

    init(pair: MacPair) {
        let options = NWProtocolTLS.Options()
        let pin = pair.pin
        sec_protocol_options_set_min_tls_protocol_version(options.securityProtocolOptions, .TLSv13)
        sec_protocol_options_set_verify_block(options.securityProtocolOptions, { _, trust, finish in
            let reference = sec_trust_copy_ref(trust).takeRetainedValue()
            guard let chain = SecTrustCopyCertificateChain(reference) as? [SecCertificate],
                  let leaf = chain.first else { finish(false); return }
            let digest = SHA256.hash(data: SecCertificateCopyData(leaf) as Data)
            finish(digest.map { String(format: "%02x", $0) }.joined() == pin)
        }, .global(qos: .userInitiated))
        let parameters = NWParameters(tls: options)
        #if os(iOS)
            parameters.requiredInterfaceType = .wifi
        #endif
        connection = NWConnection(host: NWEndpoint.Host(pair.address), port: 48937, using: parameters)
    }

    func start(pair: MacPair, input: MacInput, valid: @escaping () -> Bool,
               completion: @escaping (MacReply?) -> Void) {
        guard self.completion == nil, input.allowed, valid() else { completion(nil); return }
        self.completion = completion
        let identifier = id
        pending = {
            guard valid(), pair.expires > Int(Date().timeIntervalSince1970) else { return nil }
            return Request(id: identifier, token: pair.token, input: input)
        }
        timer = Task { [weak self, deadline] in
            do { try await Task.sleep(until: deadline, clock: .continuous) } catch { return }
            self?.finish(nil)
        }
        connection.stateUpdateHandler = { [weak self] state in
            Task { @MainActor in
                switch state {
                case .ready: self?.writeOnce()
                case .failed, .cancelled: self?.finish(nil)
                default: break
                }
            }
        }
        connection.start(queue: .main)
    }

    func cancel() {
        completion = nil
        pending = nil
        timer?.cancel()
        connection.stateUpdateHandler = nil
        connection.cancel()
        buffer.removeAll()
    }

    private func writeOnce() {
        guard let makeRequest = pending else { return }
        pending = nil
        guard ContinuousClock.now < deadline, let request = makeRequest(),
              var frame = try? JSONEncoder().encode(request), frame.count < 4096 else { finish(nil); return }
        frame.append(10)
        connection.send(content: frame, completion: .contentProcessed { [weak self] error in
            Task { @MainActor in
                if error == nil { self?.read() } else { self?.finish(nil) }
            }
        })
    }

    private func read() {
        guard completion != nil else { return }
        connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] data, _, end, error in
            Task { @MainActor in
                guard let self, self.completion != nil, error == nil, let data, !data.isEmpty else {
                    self?.finish(nil)
                    return
                }
                self.buffer.append(data)
                guard self.buffer.count <= 4096 else { self.finish(nil); return }
                if self.buffer.last == 10 {
                    let answer = try? JSONDecoder().decode(MacReply.self, from: self.buffer)
                    self.finish(answer?.id == self.id ? answer : nil)
                } else if end { self.finish(nil) }
                else { self.read() }
            }
        }
    }

    private func finish(_ reply: MacReply?) {
        let deliver = completion
        cancel()
        deliver?(ContinuousClock.now < deadline ? reply : nil)
    }
}
