import Foundation

// Offline experiment only. Never log drafts or train on keyboard input.
@main
struct Performance06 {
    typealias Vector = [String: Double]
    struct Example {
        let group: Int
        let draft: String
        let alert: Bool
    }
    static func normalized(_ vector: Vector) -> Vector {
        let length = max(1e-8, sqrt(vector.values.reduce(0) { $0 + $1 * $1 }))
        return vector.mapValues { $0 / length }
    }
    static func features(_ draft: String) -> Vector {
        let chars = Array(" " + draft.lowercased().replacingOccurrences(of: "'", with: "’") + " ")
        var counts = Vector()
        for i in 0..<max(0, chars.count - 2) {
            counts[String(chars[i...i+2]), default: 0] += 1
        }
        return normalized(counts)
    }
    static func classify(_ draft: String, centers: [Vector]) -> Bool {
        features(draft).reduce(0.0) { sum, pair in
            sum + pair.value * ((centers[1][pair.key] ?? 0) - (centers[0][pair.key] ?? 0))
        } > 0
    }
    static func benchmark() throws {
        let data = try String(contentsOfFile: "Evaluation/Scenarios.txt", encoding: .utf8)
        var rows = [Example]()
        var group = 0
        for line in data.split(whereSeparator: { $0.isNewline }) {
            if line.hasPrefix("#") { group += 1; continue }
            let parts = line.components(separatedBy: "|")
            precondition(parts.count == 3 && ["0","I","P","C","R"].contains(parts[0]))
            rows.append(Example(group: group, draft: parts[2], alert: parts[0] != "0"))
        }
        precondition(group == 10 && rows.count == 200)
        var times = [UInt64]()
        var counts = Array(repeating: [0,0,0,0], count: 4)
        for heldOut in 1...group {
            let test = rows.filter { $0.group == heldOut }
            let excluded = Set(test.map { $0.draft.lowercased() })
            var centers = [Vector(), Vector()]
            for row in rows where row.group != heldOut && !excluded.contains(row.draft.lowercased()) {
                for (key, value) in features(row.draft) {
                    centers[row.alert ? 1 : 0][key, default: 0] += value
                }
            }
            centers = centers.map(normalized)
            for row in test {
                let rules = ReadingCue.local(row.draft).0 != .neutral
                let start = DispatchTime.now().uptimeNanoseconds
                let model = classify(row.draft, centers: centers)
                times.append(DispatchTime.now().uptimeNanoseconds - start)
                for (i, decision) in [rules, model, rules || model, rules && model].enumerated() {
                    counts[i][(row.alert ? 0 : 2) + (decision ? 0 : 1)] += 1
                }
            }
        }
        precondition(times.count == rows.count)
        print("P07 · VP / FN / FP / VN")
        for (name, matrix) in zip(["Swift", "Trigrammes", "OU", "ET"], counts) {
            print(name, matrix)
        }
        print("Trigrammes p95 (µs)", Double(times.sorted()[189]) / 1000)
    }

    static func simulate() {
        let text = Array("Je voulais juste te dire que je serai disponible demain, si tu veux on peut en parler.")
        for speed in [65, 120, 235] {
            var history = [Int]()
            var fixed = 0, adaptive = 0, appleFixed = 0, appleAdaptive = 0
            for (i, char) in text.enumerated() {
                let base = speed + [0,12,-9,7,-14][i % 5] + (char == " " ? 36 : 0)
                let gap = i == text.count - 1 ? Int.max : (char == "," ? 430 : base)
                let recent = history.suffix(7).sorted()
                let median = recent.count < 4 ? 100 : recent[recent.count / 2]
                let pause = " ,.".contains(char) ? 60 : min(300, max(100, Int((Double(median)*1.4).rounded())))
                if gap >= 85 { fixed += 1 }
                if gap >= pause { adaptive += 1 }
                if gap >= 550 { appleFixed += 1 }
                if gap >= min(650, max(350, 3 * median)) { appleAdaptive += 1 }
                if gap < 400 { history.append(gap) }
            }
            print("P04 · rythme (ms), local fixe/adaptatif, IA fixe/adaptatif", speed, fixed, adaptive, appleFixed, appleAdaptive)
        }
    }
    static func main() throws {
        simulate()
        try benchmark()
    }
}
