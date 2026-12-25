import XCTest

@MainActor
func closeKeyboardSettings(_ settings: XCUIApplication) {
    // End the Settings automation session before testing the two cold launches.
    settings.terminate()
    XCTAssertEqual(settings.state, .notRunning)
    print("KEYBOARD_SETTINGS_CLOSED")
}

var uptimeMS: Int { Int(ProcessInfo.processInfo.systemUptime * 1000) }

@MainActor
func requestLayout(_ option: XCUIElement, layout: String, attempt: Int) -> TimeInterval {
    let began = ProcessInfo.processInfo.systemUptime
    let milliseconds = Int(began * 1000)
    print("SWITCH_TAP", layout, attempt, milliseconds)
    option.tap()
    print("LAYOUT_REQUESTED", layout, attempt, "tap_ms", uptimeMS - milliseconds)
    return began
}

@MainActor
func isSelected(_ layout: String, review: XCUIElement, globe: XCUIElement,
                        first: XCUIElement, other: XCUIElement) -> Bool {
    // The globe can describe another layout. Once the extension is
    // visible, use the same physical row order as the typing check.
    if review.exists, first.exists, other.exists {
        let expectedY = first.frame.midY
        let alternateY = other.frame.midY
        if expectedY != alternateY { return expectedY < alternateY }
    }
    guard globe.exists, let value = globe.value as? String else { return false }
    return value.contains("Nuance") && value.contains(layout)
}

@MainActor
func waitForLayout(_ layout: String, attempt: Int, tappedAt: TimeInterval?, ready: () -> Bool) {
    let start = ProcessInfo.processInfo.systemUptime
    let deadline = start + 25
    // Repeated snapshots traverse the host and the remote keyboard. Give the
    // cold attachment a quiet interval within the existing 25 s budget.
    if let tappedAt {
        let until = min(deadline, tappedAt + 6)
        while ProcessInfo.processInfo.systemUptime < until {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
    }
    while !ready() && ProcessInfo.processInfo.systemUptime < deadline {
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.3))
    }
    let elapsed = ProcessInfo.processInfo.systemUptime - start
    print("LAYOUT_WAIT_MS", layout, attempt, Int(elapsed * 1000))
}

@MainActor
func reopenEmptyEditor(_ editor: XCUIElement, app: XCUIApplication, trial: XCUIElement, layout: String) -> Bool {
    guard editor.exists, editor.value as? String == "" else {
        XCTFail("Cannot reopen a nonempty or inaccessible fixture")
        return false
    }
    print("LAYOUT_REOPEN", layout)
    app.buttons["Fermer"].tap()
    XCTAssertTrue(editor.waitForNonExistence(timeout: 8))
    XCTAssertTrue(trial.waitForExistence(timeout: 8))
    trial.tap()
    XCTAssertTrue(editor.waitForExistence(timeout: 8))
    editor.tap()
    return true
}
