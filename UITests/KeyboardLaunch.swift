import XCTest

@MainActor
private func closeKeyboardSettings(_ settings: XCUIApplication) {
    // End the Settings automation session before testing the two cold launches.
    settings.terminate()
    XCTAssertEqual(settings.state, .notRunning)
    print("KEYBOARD_SETTINGS_CLOSED")
}

private var uptimeMS: Int { Int(ProcessInfo.processInfo.systemUptime * 1000) }

@MainActor
private func requestLayout(_ option: XCUIElement, layout: String, attempt: Int) {
    let began = uptimeMS
    print("SWITCH_TAP", layout, attempt, began)
    option.tap()
    print("LAYOUT_REQUESTED", layout, attempt, "tap_ms", uptimeMS - began)
}

@MainActor
private func isSelected(_ layout: String, review: XCUIElement, globe: XCUIElement,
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
private func waitForLayout(_ layout: String, attempt: Int, ready: () -> Bool) {
    let start = ProcessInfo.processInfo.systemUptime
    let deadline = start + 25
    while !ready() && ProcessInfo.processInfo.systemUptime < deadline {
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.3))
    }
    let elapsed = ProcessInfo.processInfo.systemUptime - start
    print("LAYOUT_WAIT_MS", layout, attempt, Int(elapsed * 1000))
}

@MainActor
private func verifyModelStatus(in app: XCUIApplication) {
    let identifier = "NuanceModelStatus"
    XCTAssertTrue(app.staticTexts[identifier].firstMatch.waitForExistence(timeout: 8))
    let terminal = NSPredicate(
        format: "identifier == %@ AND label BEGINSWITH %@ AND NOT (label CONTAINS %@)",
        identifier, "IA Apple · ", "Test dans le clavier")
    let result = app.staticTexts.matching(terminal).firstMatch
    XCTAssertTrue(result.waitForExistence(timeout: 32))
    let label = result.label
    XCTAssertTrue(label.hasPrefix("IA Apple · "))
    XCTAssertFalse(label.contains("Test dans le clavier"))
    XCTAssertFalse(label.dropFirst("IA Apple · ".count).isEmpty)
    print("MODEL_PROBE_SIM", label)
}

@MainActor
private func verifyContext(in app: XCUIApplication, first: XCUIElement, editor: XCUIElement) {
    func choose(_ identifier: String, _ choice: String) {
        let menu = app.buttons[identifier].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        menu.tap()
        let option = app.buttons[choice].firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 5))
        option.tap()
        XCTAssertEqual(menu.value as? String, choice)
    }
    let context = app.buttons["NuanceHistory"].firstMatch
    XCTAssertEqual(context.label, "Contexte")
    context.tap()
    choose("NuanceRelationship", "Amitié")
    choose("NuanceIntention", "Garder ma réserve")
    let commit = app.buttons["NuanceApplyContext"].firstMatch
    XCTAssertTrue(commit.waitForExistence(timeout: 5))
    XCTAssertEqual(commit.label, "Appliquer le contexte")
    XCTAssertTrue(commit.isEnabled && commit.isHittable)
    commit.tap()
    XCTAssertTrue(first.waitForExistence(timeout: 5))
    XCTAssertEqual(context.value as? String, "Amitié · Garder ma réserve")
    context.tap()
    choose("NuanceRelationship", "Travail")
    let cancel = app.buttons["Annuler"].firstMatch
    XCTAssertTrue(cancel.waitForExistence(timeout: 5))
    cancel.tap()
    XCTAssertTrue(first.waitForExistence(timeout: 5))
    XCTAssertEqual(context.value as? String, "Amitié · Garder ma réserve")
    XCTAssertEqual(editor.value as? String, "Avant Tu m’en veux ? Promis ? Après")
}

final class KeyboardLaunch: XCTestCase {
    @MainActor
    func testHomeExamplesAndGuide() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NUANCE_EPHEMERAL_SIM"] == "1")
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let action = app.buttons["ExampleAction"]
        let message = app.staticTexts["ExampleMessage"]
        XCTAssertTrue(action.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Emotionally Intelligent Keyboard"].exists)
        for prefix in ["Désolée", "Je suis épuisée", "J’ai écouté"] {
            let initial = message.label
            XCTAssertTrue(initial.hasPrefix(prefix))
            let proposal = action.label
            action.tap()
            XCTAssertEqual(message.label, proposal)
            action.tap()
            XCTAssertEqual(message.label, initial)
            action.tap()
            if prefix == "Désolée" {
                message.swipeLeft()
            } else {
                app.buttons["Exemple suivant"].tap()
            }
        }
        XCTAssertTrue(message.label.hasPrefix("Désolée"))
        let start = app.buttons["Activer le clavier"]
        XCTAssertTrue(start.exists)
        start.tap()
        app.buttons["Fermer"].tap()
        XCTAssertTrue(start.waitForExistence(timeout: 4))
        start.tap()
        let done = app.buttons["Terminé"]
        XCTAssertTrue(done.waitForExistence(timeout: 4))
        if !done.isHittable { app.swipeUp() }
        done.tap()
        XCTAssertTrue(app.buttons["Essayer Nuance"].waitForExistence(timeout: 4))
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["Guide d’activation"].waitForExistence(timeout: 8))
        let guide = app.buttons["Guide d’activation"]
        XCTAssertTrue(guide.isHittable)
        guide.tap()
        XCTAssertTrue(app.buttons["Ouvrir les réglages de Nuance"].waitForExistence(timeout: 12))
        let reopened = app.buttons["Terminé"]
        if !reopened.isHittable { app.swipeUp() }
        XCTAssertTrue(reopened.waitForExistence(timeout: 5))
        XCTAssertTrue(reopened.isHittable)
    }

    @MainActor
    func testHostApplyAndUndo() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NUANCE_EPHEMERAL_SIM"] == "1", "Disposable simulator only")
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-NuanceHostFixture", "-nuanceGuideCompleted", "YES"]
        app.launch()
        let trial = app.buttons["Essayer Nuance"]
        XCTAssertTrue(trial.waitForExistence(timeout: 10))
        trial.tap()
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        let original = "Tu m’en veux ? Promis ?"
        XCTAssertEqual(editor.value as? String, original)
        app.buttons["Relire"].firstMatch.tap()
        let use = app.buttons["NuanceHostProposal"].firstMatch
        XCTAssertTrue(use.waitForExistence(timeout: 5))
        XCTAssertEqual(use.label, "Tu m’en veux ?")
        use.tap()
        let undo = app.buttons["Annuler le remplacement"].firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        XCTAssertEqual(editor.value as? String, "Tu m’en veux ?")
        undo.tap()
        XCTAssertEqual(editor.value as? String, original)
        XCTAssertFalse(use.exists)
    }

    @MainActor
    func testEnableAndTypeOnFreshSimulator() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NUANCE_EPHEMERAL_SIM"] == "1",
                          "Only on the disposable CI simulator")
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-NuanceReplacementFixture", "-nuanceGuideCompleted", "YES"]
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()
        func find(_ label: String) -> XCUIElement {
            settings.descendants(matching: .any).matching(NSPredicate(format: "label ==[c] %@", label)).firstMatch
        }
        func visit(_ label: String) {
            let cell = settings.cells.containing(.staticText, identifier: label).firstMatch
            let target = cell.waitForExistence(timeout: 2) ? cell : find(label)
            _ = target.waitForExistence(timeout: 4)
            for _ in 0 ..< 4 {
                if target.exists && target.isHittable { break }
                settings.swipeUp()
            }
            XCTAssertTrue(target.exists, "Missing settings row: " + label)
            target.tap()
        }
        // Settings must be responsive and Nuance must have launched once
        // before iOS enumerates its two third-party keyboards.
        visit("General")
        XCTAssertEqual(app.state, .notRunning)
        print("HOST_COLD_LAUNCH")
        app.launch()
        let trial = app.buttons["Essayer Nuance"]
        XCTAssertTrue(trial.waitForExistence(timeout: 5))
        settings.activate()
        visit("Keyboard")
        let keyboardsRow = settings.cells.containing(NSPredicate(format: "label BEGINSWITH 'Keyboards'")).firstMatch
        if keyboardsRow.waitForExistence(timeout: 4) { keyboardsRow.tap() }
        else { visit("Keyboards") }
        let add = settings.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH[c] 'Add New Keyboard' OR label == 'Add Keyboard'")).firstMatch
        if !add.waitForExistence(timeout: 5) { XCTFail(String(settings.debugDescription.prefix(3500))); return }
        add.tap()
        let nuance = settings.cells.containing(NSPredicate(format: "label BEGINSWITH[c] 'Nuance'")).firstMatch
        if nuance.waitForExistence(timeout: 3) { nuance.tap() }
        else { visit("Nuance") }
        let azerty = settings.switches.matching(NSPredicate(format: "label CONTAINS[c] 'AZERTY'")).firstMatch
        if azerty.waitForExistence(timeout: 3) {
            let qwerty = settings.switches.matching(NSPredicate(format: "label CONTAINS[c] 'QWERTY'")).firstMatch
            for toggle in [azerty, qwerty] {
                XCTAssertTrue(toggle.waitForExistence(timeout: 3))
                let enabled = NSPredicate(format: "value == '1'")
                for attempt in 0 ..< 3 {
                    if enabled.evaluate(with: toggle) { break }
                    XCTAssertTrue(toggle.isHittable)
                    if attempt == 0 {
                        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5)).tap()
                    } else {
                        // Settings can drop the first touch during its push transition.
                        // Retry only when the switch is still explicitly off.
                        guard toggle.value as? String == "0" else { break }
                        if attempt == 1 {
                            toggle.tap()
                        } else {
                            // Settings can expose the entire row as a switch. Drag
                            // the thumb on its trailing edge in the English simulator.
                            let width = max(toggle.frame.width, 1)
                            let thumb = toggle.coordinate(withNormalizedOffset:
                                CGVector(dx: max(0.2, 1 - 44 / width), dy: 0.5))
                            thumb.press(forDuration: 0.2, thenDragTo:
                                thumb.withOffset(CGVector(dx: 30, dy: 0)))
                        }
                    }
                    let ready = XCTNSPredicateExpectation(predicate: enabled, object: toggle)
                    if XCTWaiter.wait(for: [ready], timeout: 8) == .completed { break }
                }
                XCTAssertEqual(toggle.value as? String, "1", "Keyboard must be enabled in Settings")
            }
            let done = settings.buttons["Done"].firstMatch
            XCTAssertTrue(done.isEnabled)
            done.tap()
            XCTAssertTrue(azerty.waitForNonExistence(timeout: 6))
        }
        XCTAssertTrue(add.waitForExistence(timeout: 6))
        XCTAssertTrue(settings.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'Nuance'")).firstMatch.waitForExistence(timeout: 4))
        print("UI_STATE", settings.debugDescription.split(separator: "\n").filter { $0.contains("Nuance") })
        closeKeyboardSettings(settings)
        app.activate()
        XCTAssertTrue(trial.waitForExistence(timeout: 5))
        trial.tap()
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        editor.tap()
        let review = app.buttons["Nuance"].firstMatch
        let globe = app.buttons.matching(NSPredicate(format:
            "label CONTAINS[c] 'next keyboard' OR label CONTAINS[c] 'switch keyboard' OR identifier == 'NextKeyboard'")).firstMatch
        func letter(_ key: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label ==[c] %@", key)).firstMatch
        }
        func select(_ layout: String) {
            let first = letter(layout == "AZERTY" ? "a" : "q")
            let other = letter(layout == "AZERTY" ? "q" : "a")
            func selected() -> Bool {
                isSelected(layout, review: review, globe: globe, first: first, other: other)
            }
            func ready() -> Bool {
                review.exists && review.isHittable && first.exists && other.exists &&
                    first.isHittable && first.frame.midY < other.frame.midY
            }
            // iOS may keep the requested mode selected while the input surface
            // is detached. Never cycle away from it or reset nonempty text.
            for attempt in 1 ... 2 {
                if ready() { break }
                if attempt == 2 {
                    print("LAYOUT_BEFORE_RECOVERY", layout, "mode", selected(), "globe", globe.exists,
                          "review", review.exists, "first", first.exists, "other", other.exists)
                    if selected() || !globe.exists {
                        guard editor.exists, editor.value as? String == "" else {
                            XCTFail("Cannot reopen a nonempty or inaccessible fixture")
                            return
                        }
                        print("LAYOUT_REOPEN", layout)
                        app.buttons["Fermer"].tap()
                        XCTAssertTrue(editor.waitForNonExistence(timeout: 8))
                        XCTAssertTrue(trial.waitForExistence(timeout: 8))
                        trial.tap()
                        XCTAssertTrue(editor.waitForExistence(timeout: 8))
                        editor.tap()
                        _ = globe.waitForExistence(timeout: 5)
                        if ready() { break }
                    }
                    print("LAYOUT_RETRY", layout)
                }
                if !ready() && !selected() {
                    let switcher = globe.waitForExistence(timeout: 5) ? globe : app.buttons["Emoji"].firstMatch
                    guard switcher.waitForExistence(timeout: 3), switcher.isHittable else {
                        XCTFail("Missing keyboard switcher for " + layout)
                        return
                    }
                    if !selected() && !ready() {
                        switcher.press(forDuration: 1)
                        let option = app.descendants(matching: .any).matching(NSPredicate(format:
                            "label CONTAINS[c] 'Nuance' AND label CONTAINS[c] %@", layout)).firstMatch
                        if option.waitForExistence(timeout: 5), option.isHittable {
                            requestLayout(option, layout: layout, attempt: attempt)
                        } else if !ready() && !selected() {
                            // A cold simulator can finish the press after the menu closes.
                            // Retry only after confirming a different active keyboard.
                            print("LAYOUT_MENU_MISSING", layout, attempt)
                            if attempt == 1 { continue }
                            XCTFail("Missing Nuance menu item for " + layout)
                            return
                        }
                    }
                }
                waitForLayout(layout, attempt: attempt, ready: ready)
            }
            guard ready() else {
                print("LAYOUT_STATE", layout, "globe", globe.exists, "systemKeys", app.keyboards.firstMatch.exists,
                      "review", review.exists, "first", first.exists, "other", other.exists)
                if selected() {
                    XCTFail("iOS selected Nuance but controls or rows did not appear: " + layout)
                } else if !globe.exists || globe.value == nil {
                    XCTFail("Cannot verify the active input mode: " + layout)
                } else {
                    XCTFail("Another input mode is active: " + layout)
                }
                return
            }
            print("LAYOUT_READY", layout, uptimeMS)
        }
        func verifyText(_ expected: String) {
            let inserted = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value ==[c] %@", expected), object: editor)
            XCTAssertEqual(XCTWaiter.wait(for: [inserted], timeout: 12), .completed)
            XCTAssertEqual((editor.value as? String)?.lowercased(), expected)
        }
        select("QWERTY")
        letter("q").tap()
        verifyText("q")
        print("SWITCH_CONFIRMED QWERTY", uptimeMS)
        app.buttons["Effacer"].firstMatch.tap()
        verifyText("")
        select("AZERTY")
        let first = letter("a")
        first.tap()
        verifyText("a")
        print("SWITCH_CONFIRMED AZERTY", uptimeMS)
        // A third-party keyboard exposes its controls without an XCUI keyboard container.
        let baseline = review.frame.minY
        let visibleArea = CGRect(x: app.frame.minX, y: baseline, width: app.frame.width, height: app.frame.maxY - baseline)
        review.tap()
        let keep = app.buttons["Garder mes mots"].firstMatch
        XCTAssertTrue(keep.waitForExistence(timeout: 24))
        let advice = app.staticTexts["NuanceReviewText"].firstMatch
        XCTAssertTrue(advice.waitForExistence(timeout: 4))
        XCTAssertFalse(advice.label.isEmpty)
        XCTAssertGreaterThan(advice.frame.intersection(visibleArea).height, 24)
        XCTAssertLessThanOrEqual(keep.frame.minY, baseline + 12)
        XCTAssertTrue(keep.isHittable)
        keep.tap()
        XCTAssertTrue(first.waitForExistence(timeout: 4))
        XCTAssertEqual((editor.value as? String)?.lowercased(), "a")
        let gear = app.buttons["Réglages"].firstMatch
        XCTAssertTrue(gear.waitForExistence(timeout: 5))
        gear.tap()
        let diagnostic = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Tester l’IA du clavier'")).firstMatch
        XCTAssertTrue(diagnostic.waitForExistence(timeout: 6))
        diagnostic.tap()
        verifyModelStatus(in: app)
        XCTAssertEqual((editor.value as? String)?.lowercased(), "a")
        let back = app.buttons["Retour au clavier"].firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.tap()
        let fixture = app.buttons["Sélection test"].firstMatch
        XCTAssertTrue(fixture.waitForExistence(timeout: 5))
        fixture.tap()
        XCTAssertTrue(review.waitForExistence(timeout: 10))
        XCTAssertEqual(editor.value as? String, "Avant Tu m’en veux ? Promis ? Après")
        verifyContext(in: app, first: first, editor: editor)
        review.tap()
        let apply = app.buttons["NuanceProposal"].firstMatch
        guard apply.waitForExistence(timeout: 8) else {
            XCTFail("No replacement action: " + String(app.debugDescription.suffix(2100)))
            return
        }
        XCTAssertEqual(apply.label, "Tu m’en veux ?")
        XCTAssertTrue(apply.isEnabled)
        apply.tap()
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "Avant Tu m’en veux ? Après"), object: editor)
        XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 6), .completed)
    }
}
