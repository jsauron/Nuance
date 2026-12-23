import Foundation

func require(_ valid: Bool, _ reason: String) {
    if !valid { fatalError(reason) }
}

let architecture = "Docs/Architecture/SYSTEM_ARCHITECTURE.md"
for path in [architecture, "Docs/AI/MODEL_EVALUATION.md", "Docs/Product/VISION.md"] {
    let url = URL(fileURLWithPath: path)
    let content = try String(contentsOf: url, encoding: .utf8)
    let pattern = try NSRegularExpression(pattern: #"\]\(([^)]+)\)"#)
    for match in pattern.matches(in: content, range: NSRange(content.startIndex..., in: content)) {
        let link = (content as NSString).substring(with: match.range(at: 1))
        let target = url.deletingLastPathComponent().appendingPathComponent(link).standardizedFileURL
        require(FileManager.default.fileExists(atPath: target.path), "Lien absent dans \(path) → \(link)")
    }
    if path == architecture {
        for index in 1...12 {
            let id = String(format: "T%02d", index)
            require(content.contains("| \(id) |") || content.contains("## \(id) ·"), "Décision absente \(id)")
        }
    }
}
for path in ["Keyboard/Info.plist", "Qwerty/Info.plist"] {
    let data = try Data(contentsOf: URL(fileURLWithPath: path))
    let dict = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
    let ext = dict?["NSExtension"] as? [String: Any]
    let attributes = ext?["NSExtensionAttributes"] as? [String: Any]
    require(attributes?["RequestsOpenAccess"] as? Bool == false, "Vérifier accès complet dans \(path)")
}
print("Atelier 05 · 12 décisions présentes, références locales et permissions des deux extensions vérifiées")
