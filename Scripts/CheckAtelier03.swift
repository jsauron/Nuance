import Foundation

func check(_ condition: Bool, _ reason: String) {
    if !condition { print("Atelier 03 — " + reason); exit(1) }
}
func lines(_ path: String) throws -> [String] {
    try String(contentsOfFile: path, encoding: .utf8).components(separatedBy: .newlines).filter { !$0.isEmpty }
}
func cells(_ row: String) -> [String] {
    row.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
}
func codes(_ prefix: String, _ n: Int) -> [String] {
    (1...n).map { String(format: prefix + "%02d", $0) }
}
let criteria = codes("D", 16)
let contexts = codes("C", 12)
let product = "Docs/Product/"
let base = try lines(product + "DETECTION_CRITERIA.md").filter { $0.range(of: "^\\| D[0-9]{2} ", options: .regularExpression) != nil }.map(cells)
let matrixDoc = try lines(product + "CONTEXT_MATRIX.md")
let matrix = matrixDoc.filter { $0.range(of: "^\\| D[0-9]{2} ", options: .regularExpression) != nil }.map(cells)
let context = try lines(product + "CONTEXT.md")
let plan = try lines("Docs/AI/CONTEXT_EVALUATION.md")
let cases = try lines("Evaluation/Atelier03.txt")
check(context.filter { $0.hasPrefix("## C") }.map { String($0.dropFirst(3).prefix(3)) } == contexts, "C01–C12")
for id in codes("R",18) + codes("I",20) {
    check(context.contains { $0.hasPrefix("|") && $0.contains(id + " ") }, id)
}
check(base.count == 16 && matrix.count == 16, "16 critères requis")
for (i,id) in criteria.enumerated() {
    let row = matrix[i]
    check(row.count == 7 && row[1] == id && base[i].count == 6 && base[i][1] == id, id)
    if id == "D09" { check(Array(row[2...5]) == ["C/E","C/E","C/E","B/E"], "D09 réassurance") }
    let pause = base[i][3].contains("E")
    for value in row[2...5] {
        check(["B","C","D","B/E","C/E","C/D/E"].contains(value) && value.contains("E") == pause, id + " réserve ou pause")
        if i >= 11 || id == "D06" || id == "D10" {
            check(value == base[i][3], id + " protection invariante")
        }
    }
}
let expected = ["garder":["-"], "clarifier":["-"], "alléger":["B","C","D"], "pause":["E"],
                "isoler":["-"], "invalider":["-"], "local":["-"]]
var seen = Set<String>(), covered = Set<String>()
var perContext = [String:Int]()
check(cases.first == "id|critères|contexte fictif|brouillon ou événement|action|réserve|invariant", "en-tête")
for line in cases.dropFirst() {
    let f = cells(line)
    check(f.count == 7 && !f.contains(""), "format des annotations")
    let key = String(f[0].prefix(3))
    check(contexts.contains(key) && seen.insert(f[0]).inserted && expected[f[4]]?.contains(f[5]) == true, f[0])
    perContext[key,default:0] += 1
    for signal in f[1].components(separatedBy: ",") {
        if key == "C12" && signal == "-" { continue }
        check(criteria.contains(signal), "signal " + signal)
        covered.insert(signal)
    }
}
check(covered == Set(criteria) && contexts.allSatisfy { perContext[$0, default:0] >= 2 }, "couverture")
for row in matrixDoc.filter({ $0.hasPrefix("|") }) {
    for token in row.components(separatedBy: CharacterSet.alphanumerics.inverted) where token.range(of:"^C[0-9]{2}[a-z]$",options:.regularExpression) != nil {
        check(seen.contains(token), "cas absent " + token)
    }
}
for (title,count) in [("import",200),("sécurité",150)] {
    let section = plan.drop(while: { !$0.hasPrefix("| Famille " + title) }).prefix(while: { $0.hasPrefix("|") })
    let values = section.dropFirst(2).compactMap { cells($0).count == 4 ? Int(cells($0)[2]) : nil }
    check(values.count == 10 && values.reduce(0,+) == count, title)
}
print("C01–C12, R01–R18, I01–I20, 64 cellules, \(seen.count) cas annotés et budgets 200/150 vérifiés")
