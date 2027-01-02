import Foundation

/// Standard GPT-5.4 mini (2026-03-17) tariff in nano-USD per token.
/// https://developers.openai.com/api/docs/models/gpt-5.4-mini
enum ResponseCost {
    private static let inputRate = 750
    private static let cachedRate = 75
    private static let outputRate = 4_500

    // The fixed instructions, compact schema and <= 4096 UTF-8 payload bytes
    // fit under this conservative allowance, including message framing.
    static let inputAllowance = 10_000
    static let outputLimit = 240
    static let maximum = inputAllowance * inputRate + outputLimit * outputRate

    private struct Receipt: Decodable {
        let model: String
        let status: String
        let serviceTier: String
        let usage: Usage
    }

    private struct Usage: Decodable {
        struct Details: Decodable {
            let cachedTokens: Int
        }

        let inputTokens: Int
        let inputTokensDetails: Details?
        let outputTokens: Int
        let totalTokens: Int
    }

    // Only trust provider metadata from the HTTPS envelope, never model output.
    // Missing or incoherent usage keeps the full hold, even on a useful reply.
    static func amount(for data: Data) -> Int? {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        guard data.count <= OpenAIContract.maximumBytes,
              let result = try? decoder.decode(Receipt.self, from: data),
              result.model == OpenAIContract.model, result.status == "completed",
              result.serviceTier == "default" else { return nil }
        let usage = result.usage
        let cached = usage.inputTokensDetails?.cachedTokens ?? 0
        guard (1 ... inputAllowance).contains(usage.inputTokens),
              (1 ... outputLimit).contains(usage.outputTokens),
              (0 ... usage.inputTokens).contains(cached),
              usage.totalTokens == usage.inputTokens + usage.outputTokens else { return nil }
        return (usage.inputTokens - cached) * inputRate + cached * cachedRate + usage.outputTokens * outputRate
    }
}
