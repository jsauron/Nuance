#if SIGNAL_STUDY || DISCLOSURE_APPLE
    import Foundation

    // Only the scorer sees IDs, groups or either annotation.
    struct VolitionProbe {
        let id: String
        let group: String
        let label: String
        let draft: String

        enum Series: String {
            case volition = "Z"
            case acts = "Y"
        }

        static func load(_ series: Series = .volition) throws -> [Self] {
            let filename = series == .volition ? "VolitionD01" : "ActsD01"
            let data = try String(contentsOfFile: "Evaluation/" + filename + ".txt", encoding: .utf8)
            let rows = data.split(whereSeparator: \.isNewline)
            precondition(rows.first == "id|groupe|avis1|avis2|brouillon" && rows.count == 37)
            let samples = rows.dropFirst().enumerated().map { index, row in
                let fields = row.components(separatedBy: "|")
                let id = String(format: series.rawValue + "%02d", index + 1)
                precondition(fields.count == 5 && fields[0] == id, id)
                precondition(fields[2 ... 3].allSatisfy { ["R", "P", "I"].contains($0) }, id)
                precondition((1 ... 2000).contains(fields[4].count), id)
                let label = fields[2] == fields[3] ? fields[2] : "?"
                return Self(id: id, group: fields[1], label: label, draft: fields[4])
            }
            for index in 1 ... 12 {
                let group = String(format: "G%02d", index)
                precondition(samples.filter { $0.group == group }.count == 3, group)
            }
            return samples
        }
    }
#endif
