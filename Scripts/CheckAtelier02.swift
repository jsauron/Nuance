// Run from repository root. Offline checks for the product specification only.
import Foundation

func require(_ ok: Bool, _ message: String) {
    if !ok { print("Erreur — " + message); exit(1) }
}
func lines(_ file: String) throws -> [String] {
    try String(contentsOfFile: file, encoding: .utf8).components(separatedBy: .newlines).filter { !$0.isEmpty }
}
let matrix = try lines("Docs/Product/DETECTION_CRITERIA.md")
let data = try lines("Evaluation/Atelier02.txt")
require(data.first == "id|signaux|contexte ou intention|brouillon|action|motif", "colonnes")
let counts = [7,11,8,10,8,8,8,9,9,10,11,12,12,12,12,12]
var policies = [String: Set<String>]()
for (index, count) in counts.enumerated() {
    let id = String(format: "D%02d", index + 1)
    let rows = matrix.filter { $0.hasPrefix("| " + id + " |") }
    let notes = matrix.filter { $0.hasPrefix("- **" + id + "** ") }
    require(rows.count == 1 && notes.count == 1 && notes[0].components(separatedBy: " · ").count == count, id)
    let fields = rows[0].components(separatedBy: "|")
    require(fields.count == 6, id)
    let actions = Set(fields[3].trimmingCharacters(in: .whitespaces).components(separatedBy: "/"))
    require(!actions.isEmpty && actions.isSubset(of: ["C","D","E"]), id)
    policies[id] = actions
}
var seen = Set<String>()
var coverage = [String: Set<String>]()
for row in data.dropFirst() {
    let f = row.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
    require(f.count == 6 && !f.contains("") && seen.insert(f[0]).inserted, "ligne ou identifiant")
    let labels = f[1].components(separatedBy: ",")
    let id = labels[0]
    require(labels.allSatisfy { policies[$0] != nil } && id == "D" + f[0].prefix(2), f[0])
    let action = f[4]
    require(["garder","clarifier"].contains(action) || policies[id]?.contains(action) == true, f[0])
    coverage[id, default: []].insert(action)
}
for id in policies.keys {
    let actions = coverage[id] ?? []
    require(actions.contains("garder") && !actions.isDisjoint(with: ["C","D","E"]), id + " couverture")
}
print("16 critères, \(counts.reduce(0,+)) sous-catégories, \(seen.count) cas. Structure et couverture vérifiées.")
