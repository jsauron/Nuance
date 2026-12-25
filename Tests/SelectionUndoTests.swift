import XCTest

final class SelectionUndoTests: XCTestCase {
    func testOnlyConfirmedAndReselectedTextCanBeRestored() throws {
        let id = UUID()
        func field(_ left: String?, _ selection: String?, _ right: String? = " !") -> DraftSnapshot {
            DraftSnapshot(document: id, selected: selection, before: left, after: right)
        }
        let start = field("Avant ", "Promis ? 🫶")
        let caret = field("Avant Café", nil)
        let marked = field("Avant ", "Café")
        XCTAssertNil(SelectionUndo(selection: start, insertion: "Café", confirmed: start, now: 0))
        let undo = try XCTUnwrap(SelectionUndo(selection: start, insertion: "Café", confirmed: caret, now: 0))
        XCTAssertTrue(undo.mayKeep(caret, now: 1))
        XCTAssertNil(undo.restoration(caret, now: 1))
        XCTAssertEqual(undo.restoration(marked, now: 9.99), "Promis ? 🫶")
        XCTAssertNil(undo.restoration(marked, now: 10))
        XCTAssertFalse(undo.mayKeep(marked, now: 10))
        for changed in [field("Avant ", "Cafe\u{301}"), field("Avant C", "afé"), field("Après ", "Café"),
                        field("Avant ", "Café", nil), field(nil, "Café"), field("Avant ", "Café", " ?"),
                        DraftSnapshot(document: UUID(), selected: "Café", before: "Avant ", after: " !")] {
            XCTAssertNil(undo.restoration(changed, now: 1))
        }
        XCTAssertFalse(undo.mayKeep(field("Avant Café.", nil), now: 1))
    }
}
