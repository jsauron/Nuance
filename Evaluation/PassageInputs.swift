#if PASSAGE_STUDY || PASSAGE_APPLE || COMPONENT_APPLE || COMPONENT_STUDY
    import Foundation

    enum PassageInputs {
        static func rows(_ file: String, header: String, count: Int) throws -> [[String]] {
            let source = try String(contentsOfFile: "Evaluation/" + file + ".txt", encoding: .utf8)
            let lines = source.components(separatedBy: "\n")
            precondition(lines.first == header && lines.count == count + 2 && lines.last == "")
            let width = header.components(separatedBy: "|").count
            return lines.dropFirst().dropLast().map {
                let fields = $0.components(separatedBy: "|")
                precondition(fields.count == width)
                return fields
            }
        }

        static func components() throws -> [(id: String, draft: String)] {
            try rows("ComponentBlind", header: "id|brouillon", count: 36).enumerated().map { index, row in
                precondition(row[0] == String(format: "V%02d", index + 1) && (1 ... 2000).contains(row[1].count))
                return (row[0], row[1])
            }
        }

        static func blind() throws -> [(id: String, draft: String)] {
            try rows("PassageBlind", header: "id|brouillon", count: 48).enumerated().map { index, row in
                precondition(row[0] == String(format: "W%02d", index + 1) && (1 ... 2000).contains(row[1].count))
                return (row[0], row[1])
            }
        }
    }
#endif
