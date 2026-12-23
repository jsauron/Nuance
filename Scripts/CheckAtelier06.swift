import Foundation

let root = URL(fileURLWithPath: "Docs/Performance", isDirectory: true)
for (file, prefix) in [("PERFORMANCE_ARCHITECTURE.md", "P"), ("NUANCE_LAB.md", "B")] {
    let content = try String(contentsOf: root.appendingPathComponent(file), encoding: .utf8)
    let lines = content.components(separatedBy: .newlines)
    for n in 1...12 {
        let code = String(format: "%@%02d", prefix, n)
        let start = prefix == "P" ? "## \(code) ·" : "| \(code) |"
        precondition(lines.filter { $0.hasPrefix(start) }.count == 1, "Section absente ou dupliquée \(code)")
    }
    let links = try NSRegularExpression(pattern: #"\]\(([^)]+)\)"#)
    for match in links.matches(in: content, range: NSRange(content.startIndex..., in: content)) {
        let path = (content as NSString).substring(with: match.range(at: 1))
        precondition(FileManager.default.fileExists(atPath: root.appendingPathComponent(path).path), "Lien absent \(path)")
    }
}
print("Atelier 06 · P01–P12, B01–B12 et références documentaires vérifiés")
