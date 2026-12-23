import Foundation

func require(_ valid: Bool, _ message: String) {
    if !valid { print("Atelier 04 — " + message); exit(1) }
}
func rows(_ path: String, _ count: Int, _ prefix: String = "") throws -> [[String]] {
    let text = try String(contentsOfFile: path, encoding: .utf8)
    return text.components(separatedBy: .newlines).filter {
        !$0.isEmpty && !$0.hasPrefix("#") && $0.hasPrefix(prefix)
    }.map { line in
        let body = prefix.isEmpty ? line : String(line.dropFirst().dropLast())
        let fields = body.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        require(fields.count == count && !fields.contains(""), path + " " + line)
        return fields
    }
}
func codes(_ letter: String, _ n: Int) -> [String] {
    (1...n).map { String(format: letter + "%02d", $0) }
}
let d = codes("D", 16), g = codes("G", 18), r = codes("R", 12), e = codes("E", 15)
let i = (0...6).map { "I" + String($0) }
let product = "Docs/Product/", ai = "Docs/AI/"
let spec = try String(contentsOfFile: product + "REWRITING.md", encoding: .utf8)
require(spec.components(separatedBy: .newlines).filter { $0.hasPrefix("## R") }.map { String($0.dropFirst(3).prefix(3)) } == r, "R01–R12")
let matrix = try rows(product + "REWRITE_MATRIX.md", 8, "| D")
let base = try rows(product + "DETECTION_CRITERIA.md", 4, "| D0") + rows(product + "DETECTION_CRITERIA.md", 4, "| D1")
require(matrix.map { $0[0] } == d && base.map { $0[0] } == d, "D01–D16")
let generators = try rows(ai + "CANDIDATE_GENERATION.md", 2, "| G")
let exclusions = try rows(ai + "SEMANTIC_FIDELITY.md", 2, "| E")
let interventions = try rows(product + "INTERVENTION_POLICY.md", 3, "| I")
require(generators.map { $0[0] } == g && exclusions.map { $0[0] } == e && interventions.map { $0[0] } == i, "G/E/I")
let examples = try rows("Evaluation/Atelier04.txt", 8)
require(Set(examples.map { $0[0] }).count == examples.count, "identifiants dupliqués")
for (index, expected) in [d,g,r,i].enumerated() {
    require(Set(examples.map { $0[index+1] }) == Set(expected), "couverture " + expected[0])
}
for index in d.indices {
    let m = matrix[index]
    require(m[1] == base[index][2] && examples.contains { Array($0.dropFirst()) == [m[0]] + Array(m.dropFirst(2)) }, d[index])
}
let pairs = try rows("Evaluation/RewriteContrastCases.txt", 4)
let grouped = Dictionary(grouping: pairs, by: { $0[0] })
require(grouped.count >= 4 && grouped.values.allSatisfy { p in
    p.count == 2 && p[0][1] == p[1][1] && p[0][2] != p[1][2] && p[0][3] != p[1][3]
}, "contrastes")
let mutations = try rows("Evaluation/SemanticFidelityCases.txt", 3)
let silent = try rows("Evaluation/AbstentionCases.txt", 3)
require(Set(mutations.map { $0[0] }) == Set(e + ["OK"]) && Set(silent.map { $0[1] }) == Set(i), "fidélité et abstention")
let table = try rows(ai + "CANDIDATE_RANKING.md", 6, "| ")
let values = table.dropFirst().map { $0.dropFirst().compactMap { Int($0) } }
require(values.count == 12 && values.allSatisfy { $0.count == 5 && $0.allSatisfy { (0...100).contains($0) } }, "dimensions")
require(values.reduce(0) { $0 + $1[0] } == 100, "pondération")
let results = (1...4).map { k in values.reduce(0) { $0 + $1[0] * $1[k] } }
require(results == [6420,8235,9420,8880], "exemple pondéré")
print("Atelier 04 — couverture documentaire valide,", examples.count + pairs.count + mutations.count + silent.count, "cas fictifs, scores", results)
