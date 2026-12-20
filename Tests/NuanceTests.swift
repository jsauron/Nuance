import XCTest
final class NuanceTests: XCTestCase {
    func testLastThreePerSpeakerPreserveOrder() {
        var c = ContextBuffer()
        c.add("a", as: .me); c.add("b", as: .other); c.add("c", as: .me)
        c.add("d", as: .me); c.add("e", as: .other); c.add("f", as: .me)
        XCTAssertEqual(c.turns.map(\.text), ["b", "c", "d", "e", "f"])
        c.clear(); XCTAssertTrue(c.turns.isEmpty)
    }
    func testExplicitLabelsOnly() {
        var c = ContextBuffer()
        c.importLabeled("Moi: salut\nAutre: bonjour\nunknown: ignore\nMoi: merci")
        XCTAssertEqual(c.turns.map(\.speaker), [.me, .other, .me])
    }
    func testCueAndFallback() {
        XCTAssertNotNil(NuanceEngine.cue("J’ai peur que tu me juges"))
        XCTAssertNil(NuanceEngine.cue("Merci, à demain !"))
        XCTAssertTrue(NuanceEngine.fallback("Merci, à demain !").rewrite.isEmpty)
    }
}
