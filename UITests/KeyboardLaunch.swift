import XCTest

final class KeyboardLaunch: XCTestCase {
    @MainActor
    func testEnableAndTypeOnFreshSimulator() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NUANCE_EPHEMERAL_SIM"] == "1",
                          "Only on the disposable CI simulator")
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()
        func find(_ label: String) -> XCUIElement {
            settings.descendants(matching: .any).matching(NSPredicate(format: "label ==[c] %@", label)).firstMatch
        }
        func visit(_ label: String) {
            let target = find(label)
            _ = target.waitForExistence(timeout: 4)
            for _ in 0..<4 {
                if target.exists && target.isHittable { break }
                settings.swipeUp()
            }
            XCTAssertTrue(target.exists, "Missing settings row: " + label)
            target.tap()
        }
        visit("General")
        visit("Keyboard")
        visit("Keyboards")
        let add = settings.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Add New Keyboard'")).firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()
        visit("Nuance")
        XCTAssertTrue(add.waitForExistence(timeout: 6))
        XCTAssertTrue(find("Nuance").waitForExistence(timeout: 4))
        app.activate()
        let trial = app.buttons["Essayer le clavier"]
        XCTAssertTrue(trial.waitForExistence(timeout: 5))
        trial.tap()
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        editor.tap()
        let keys = app.keyboards.firstMatch
        XCTAssertTrue(keys.waitForExistence(timeout: 5))
        let review = keys.buttons["Nuance"]
        for _ in 0..<4 {
            if review.waitForExistence(timeout: 2) { break }
            let globe = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'next keyboard' OR label CONTAINS[c] 'switch keyboard' OR identifier == 'NextKeyboard'")).firstMatch
            guard globe.exists else { break }
            globe.tap()
        }
        XCTAssertTrue(review.waitForExistence(timeout: 5), "Nuance toolbar unavailable")
        keys.buttons["a"].tap()
        XCTAssertEqual(editor.value as? String, "a")
    }
}
