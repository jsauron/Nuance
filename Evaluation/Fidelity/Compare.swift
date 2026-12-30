import Foundation

// Private stdin/stdout pipe to compare.py. This adapter belongs to the lab only.
@main
private enum Compare {
    static func permits(_ row: [String: String]) -> Bool {
        guard row.count == 3, let draft = row["draft"], let candidate = row["candidate"],
              let received = row["received"] else { exit(2) }
        let turns = received.isEmpty ? [] : [Turn(speaker: .other, text: received)]
        let details = ReviewContext()
        if ReviewGuard.permitsProposal(candidate, draft: draft, details: details, turns: turns) {
            return true
        }
        #if DETAIL_CANDIDATE
            return DetailCandidate.permitsProposal(candidate, draft: draft, details: details, turns: turns)
        #else
            return false
        #endif
    }

    static func main() {
        let input = FileHandle.standardInput.readDataToEndOfFile()
        guard let rows = try? JSONDecoder().decode([[String: String]].self, from: input),
              !rows.isEmpty, let output = try? JSONEncoder().encode(rows.map(permits)) else { exit(2) }
        FileHandle.standardOutput.write(output)
    }
}
