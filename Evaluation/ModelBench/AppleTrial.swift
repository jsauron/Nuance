import Foundation
import FoundationModels

// Offline macOS experiment. Neither labels nor the local detector enter the model.
@available(macOS 26.0, *)
@main
private enum AppleTrial {
    struct Item: Decodable {
        let id: Int
        let draft: String
        let received: String
    }

    struct Answer: Encodable {
        let id: Int
        var status: String
        var ms = 0.0
        var action = ""
        var evidence = ""
        var advice = ""
        var rewrite = ""
    }

    private static func schema() throws -> GenerationSchema {
        let action = DynamicGenerationSchema.Property(name: "action", schema: .init(name: "Action", anyOf: ["alert", "keep", "clarify"]))
        #if DECISION_ONLY
            let root = DynamicGenerationSchema(name: "Review", properties: [action])
        #else
            let root = DynamicGenerationSchema(name: "Review", properties: [
                action,
                .init(name: "evidence", schema: .init(type: String.self)),
                .init(name: "advice", schema: .init(type: String.self)),
                .init(name: "rewrite", schema: .init(type: String.self)),
            ])
        #endif
        return try GenerationSchema(root: root, dependencies: [])
    }

    private static func run(_ item: Item, instruction: String, schema: GenerationSchema) async -> Answer {
        let start = DispatchTime.now().uptimeNanoseconds
        var answer = Answer(id: item.id, status: "error")
        do {
            let json = JSONEncoder()
            json.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            let prompt = String(decoding: try json.encode(["draft": item.draft, "received": item.received]), as: UTF8.self)
            // One independent session per item, no transcript reuse.
            let session = LanguageModelSession(instructions: instruction)
            let response = try await session.respond(to: prompt, schema: schema,
                                                     options: GenerationOptions(sampling: .greedy, maximumResponseTokens: 240))
            let value = response.content
            answer.action = try value.value(String.self, forProperty: "action")
            #if !DECISION_ONLY
                answer.evidence = try value.value(String.self, forProperty: "evidence")
                answer.advice = try value.value(String.self, forProperty: "advice")
                answer.rewrite = try value.value(String.self, forProperty: "rewrite")
            #endif
            answer.status = "ok"
        } catch LanguageModelSession.GenerationError.guardrailViolation,
            LanguageModelSession.GenerationError.refusal {
            answer.status = "refusal"
        } catch {
            answer.status = "error"
        }
        answer.ms = Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6
        return answer
    }

    static func main() async throws {
        guard CommandLine.arguments.count == 1 else { exit(2) }
        let url = URL(fileURLWithPath: "Evaluation/ModelBench", isDirectory: true)
        let items = try JSONDecoder().decode([Item].self, from: Data(contentsOf: url.appendingPathComponent("inputs.json")))
        let instruction = try String(contentsOf: url.appendingPathComponent("instruction.txt"), encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        #if DECISION_ONLY
            let prompt = instruction.components(separatedBy: "\n").prefix(2).joined(separator: "\n")
        #else
            let prompt = instruction
        #endif
        let model = SystemLanguageModel.default
        let available = model.isAvailable && model.supportsLocale(Locale(identifier: "fr_FR"))
        let format = try schema()
        for item in items {
            let output = available ? await run(item, instruction: prompt, schema: format) : Answer(id: item.id, status: "unavailable")
            var line = try JSONEncoder().encode(output)
            line.append(10)
            FileHandle.standardOutput.write(line)
        }
    }
}
