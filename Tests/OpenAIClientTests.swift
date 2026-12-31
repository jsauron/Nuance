import Foundation
import XCTest

final class OpenAIClientTests: XCTestCase {
    // Constructed in memory only. No socket, keychain or provider access.
    private let marker = ["sk", String(repeating: "offline_", count: 4)].joined(separator: "-")
    private let keep = #"{"action":"keep","rewrite":"","question":""}"#

    private func envelope(_ text: String, part: String = "output_text", model: String = OpenAIContract.model,
                          status: String = "completed", copies: Int = 1) throws -> Data {
        let item: [String: Any] = [
            "type": "message", "role": "assistant", "status": "completed",
            "content": [["type": part, "text": text]]
        ]
        return try JSONSerialization.data(withJSONObject: [
            "model": model, "status": status, "error": NSNull(), "output": Array(repeating: item, count: copies)
        ])
    }

    func testOnlyApprovedFieldsInStatelessRequest() throws {
        let options = ReviewContext(relationship: .friend, intention: .reserve, situation: "Note non transmise")
        let input = MacInput("Ma réponse fictive 😊", received: "On se voit ?", options: options)
        let request = try OpenAIContract.request(input, key: marker)
        XCTAssertEqual(request.url?.absoluteString, "https://api.openai.com/v1/responses")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer " + marker)
        XCTAssertFalse(request.httpShouldHandleCookies)
        let data = try XCTUnwrap(request.httpBody)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains(marker))
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(body.keys), ["model", "store", "service_tier", "reasoning", "max_output_tokens", "instructions", "input", "text"])
        XCTAssertEqual(body["store"] as? Bool, false)
        XCTAssertEqual(body["model"] as? String, "gpt-5.4-mini-2026-03-17")
        XCTAssertEqual(body["max_output_tokens"] as? Int, 240)
        let format = try XCTUnwrap((body["text"] as? [String: Any])?["format"] as? [String: Any])
        XCTAssertEqual(format["strict"] as? Bool, true)
        XCTAssertEqual((format["schema"] as? [String: Any])?["additionalProperties"] as? Bool, false)
        let encoded = try XCTUnwrap(body["input"] as? String)
        XCTAssertEqual(try JSONDecoder().decode([String: String].self, from: Data(encoded.utf8)),
                       ["draft": input.draft, "received": input.received, "relation": "Amitié", "intention": "Garder ma réserve"])
        XCTAssertThrowsError(try OpenAIContract.request(input, key: marker + "\r\n"))
        let invalid = MacInput("Bonjour", received: "Mon mot de passe", options: options)
        XCTAssertThrowsError(try OpenAIContract.request(invalid, key: marker))
    }

    func testValidatedReplyAndMalformedDecisions() throws {
        let choices = [keep, #"{"action":"pause","rewrite":"","question":""}"#,
                       #"{"action":"rewrite","rewrite":"J’ai dit \"oui\" 👩‍💻","question":""}"#,
                       #"{"action":"clarify","rewrite":"","question":"Tu veux confirmer ?"}"#]
        for text in choices {
            let reply = try OpenAIContract.reply(envelope(text), key: marker)
            XCTAssertNotNil(reply.action)
        }
        let invalid = [
            #"{"action":"keep","action":"pause","rewrite":"","question":""}"#,
            #"{"action":"keep","rewrite":"Non","question":""}"#,
            #"{"action":"clarify","rewrite":"","question":"Qui ? Où ?"}"#,
            #"{"action":"rewrite","rewrite":"\u202Eoui","question":""}"#,
            #"{"action":"keep","rewrite":"","question":"","tool":"send"}"#,
            #"{"action":"rewrite","rewrite":"\#(marker)","question":""}"#
        ]
        for text in invalid {
            XCTAssertThrowsError(try OpenAIContract.reply(envelope(text), key: marker))
        }
        for data in try [envelope(keep, part: "refusal"), envelope(keep, model: "other"), envelope(keep, copies: 2),
                         envelope(keep, status: "incomplete"), Data(repeating: 32, count: 65537), Data([255])] {
            XCTAssertThrowsError(try OpenAIContract.reply(data, key: marker))
        }
    }

    func testNoCacheAndNoRedirection() throws {
        let options = OpenAIClient.configuration()
        XCTAssertNil(options.urlCache)
        XCTAssertNil(options.urlCredentialStorage)
        XCTAssertNil(options.httpCookieStorage)
        let endpoint = try XCTUnwrap(URL(string: OpenAIContract.endpoint))
        for (code, error) in [(401, OpenAIError.invalidKey), (403, .permission), (429, .limit), (500, .unavailable)] {
            let response = try XCTUnwrap(HTTPURLResponse(url: endpoint, statusCode: code, httpVersion: nil, headerFields: nil))
            XCTAssertThrowsError(try OpenAIClient.check(response)) { XCTAssertEqual($0 as? OpenAIError, error) }
        }
        let oversized = try XCTUnwrap(HTTPURLResponse(url: endpoint, statusCode: 200, httpVersion: nil,
                                                      headerFields: ["Content-Length": "65537"]))
        XCTAssertThrowsError(try OpenAIClient.check(oversized))
        let redirect = try XCTUnwrap(HTTPURLResponse(url: endpoint, statusCode: 307, httpVersion: nil, headerFields: nil))
        let session = URLSession(configuration: options)
        defer { session.invalidateAndCancel() }
        let next = URLRequest(url: try XCTUnwrap(URL(string: "https://example.invalid/")))
        let called = expectation(description: "Redirect rejected")
        OpenAIClient.NoRedirect().urlSession(session, task: session.dataTask(with: endpoint),
                                             willPerformHTTPRedirection: redirect, newRequest: next) { result in
            XCTAssertNil(result)
            called.fulfill()
        }
        wait(for: [called], timeout: 1)
    }

    @MainActor
    func testStalePreviewBeforeDispatchAndLateReply() async throws {
        let data = try envelope(keep)
        for initiallyValid in [false, true] {
            var current = initiallyValid
            var calls = 0
            do {
                _ = try await OpenAIClient.approved(key: marker, valid: { current }) {
                    calls += 1
                    current = false
                    return data
                }
                XCTFail("A stale response must not reach the caller")
            } catch is CancellationError {}
            XCTAssertEqual(calls, initiallyValid ? 1 : 0)
        }
    }
}
