import XCTest

@MainActor
private func verifyReplacement(in app: XCUIApplication, editor: XCUIElement) {
    let apply = app.buttons["NuanceProposal"].firstMatch
    XCTAssertTrue(apply.waitForExistence(timeout: 8), "No replacement action for the verified selection")
    XCTAssertEqual(apply.label, "Tu m’en veux ?")
    XCTAssertTrue(apply.isEnabled)
    XCTAssertTrue(apply.isHittable)
    XCTAssertGreaterThanOrEqual(apply.frame.height, 44)
    let keep = app.buttons["NuanceKeep"].firstMatch
    XCTAssertEqual(keep.label, "Garder mes mots")
    XCTAssertTrue(keep.isHittable)
    XCTAssertGreaterThanOrEqual(keep.frame.minY, apply.frame.maxY)
    apply.tap()
    let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "Avant Tu m’en veux ? Après"), object: editor)
    XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 6), .completed)
}

@MainActor
private func verifyReturn(in app: XCUIApplication, review: XCUIElement, first: XCUIElement, editor: XCUIElement) {
    // A third-party keyboard exposes its controls without an XCUI keyboard container.
    let baseline = review.frame.minY
    let visibleArea = CGRect(x: app.frame.minX, y: baseline, width: app.frame.width, height: app.frame.maxY - baseline)
    review.tap()
    let keep = app.buttons["NuanceKeep"].firstMatch
    XCTAssertTrue(keep.waitForExistence(timeout: 24))
    let advice = app.staticTexts["NuanceReviewText"].firstMatch
    XCTAssertTrue(advice.waitForExistence(timeout: 4))
    XCTAssertFalse(advice.label.isEmpty)
    XCTAssertGreaterThan(advice.frame.intersection(visibleArea).height, 24)
    XCTAssertEqual(keep.label, "Retour au clavier")
    XCTAssertFalse(app.buttons["NuanceProposal"].firstMatch.exists)
    XCTAssertGreaterThanOrEqual(keep.frame.minY, advice.frame.maxY)
    XCTAssertGreaterThanOrEqual(keep.frame.intersection(visibleArea).height, 44)
    XCTAssertTrue(keep.isHittable)
    keep.tap()
    XCTAssertTrue(first.waitForExistence(timeout: 4))
    XCTAssertEqual((editor.value as? String)?.lowercased(), "a")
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
private func checkKeyboardModel(in app: XCUIApplication, editor: XCUIElement) {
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
}

@MainActor
private func verifyAutomaticCue(in app: XCUIApplication, editor: XCUIElement, review: XCUIElement, letter: XCUIElement) {
    func expect(_ element: XCUIElement, _ condition: NSPredicate) {
        let match = XCTNSPredicateExpectation(predicate: condition, object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [match], timeout: 10), .completed)
    }
    let prefix = NSPredicate(format: "value == %@", "Tu m’en veu")
    let signal = NSPredicate(format: "value BEGINSWITH %@ AND value CONTAINS %@", "À relire", "Règles locales")
    let quiet = NSPredicate(format: "exists == true AND hittable == true AND (value == nil OR value == '')")
    let start = app.buttons["Indice"].firstMatch
    XCTAssertTrue(start.waitForExistence(timeout: 5))
    start.tap()
    expect(editor, prefix)
    expect(review, quiet)
    letter.tap()
    expect(editor, NSPredicate(format: "value == %@", "Tu m’en veux"))
    expect(review, signal)
    app.buttons["Effacer"].firstMatch.tap()
    expect(editor, prefix)
    expect(review, quiet)
    print("AUTOMATIC_CUE local on edit then cleared")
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
        let keep = app.buttons["Garder mes mots"].firstMatch
        XCTAssertTrue(keep.isHittable)
        XCTAssertGreaterThanOrEqual(keep.frame.minY, use.frame.maxY)
        use.tap()
        let undo = app.buttons["Annuler le remplacement"].firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        XCTAssertEqual(editor.value as? String, "Tu m’en veux ?")
        undo.tap()
        XCTAssertEqual(editor.value as? String, original)
        XCTAssertFalse(use.exists)
        app.buttons["Relire"].firstMatch.tap()
        XCTAssertTrue(keep.waitForExistence(timeout: 5))
        keep.tap()
        XCTAssertFalse(use.exists)
        XCTAssertFalse(app.staticTexts["NuanceHostHint"].exists)
        XCTAssertEqual(editor.value as? String, original)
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
        func visit(_ label: String) {
            let cell = settings.cells.containing(.staticText, identifier: label).firstMatch
            let match = NSPredicate(format: "label ==[c] %@", label)
            let target = cell.waitForExistence(timeout: 2) ? cell : settings.descendants(matching: .any).matching(match).firstMatch
            _ = target.waitForExistence(timeout: 4)
            for _ in 0 ..< 4 {
                if target.exists && target.isHittable { break }
                settings.swipeUp()
            }
            XCTAssertTrue(target.exists, "Missing settings row: " + label)
            target.tap()
        }
        // Navigate only on return. Settings can discard its background navigation stack.
        XCTAssertTrue(settings.cells.firstMatch.waitForExistence(timeout: 6))
        XCTAssertEqual(app.state, .notRunning)
        print("HOST_COLD_LAUNCH")
        app.launch()
        let trial = app.buttons["Essayer Nuance"]
        XCTAssertTrue(trial.waitForExistence(timeout: 5))
        settings.activate()
        visit("General")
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
                        guard reopenEmptyEditor(editor, app: app, trial: trial, layout: layout) else { return }
                        _ = globe.waitForExistence(timeout: 5)
                        if ready() { break }
                    }
                    print("LAYOUT_RETRY", layout)
                }
                var tappedAt: TimeInterval?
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
                            tappedAt = requestLayout(option, layout: layout, attempt: attempt)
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
                waitForLayout(layout, attempt: attempt, tappedAt: tappedAt, ready: ready)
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
        verifyReturn(in: app, review: review, first: first, editor: editor)
        checkKeyboardModel(in: app, editor: editor)
        verifyAutomaticCue(in: app, editor: editor, review: review, letter: letter("x"))
        let fixture = app.buttons["Sélection test"].firstMatch
        XCTAssertTrue(fixture.waitForExistence(timeout: 5))
        fixture.tap()
        XCTAssertTrue(review.waitForExistence(timeout: 10))
        XCTAssertEqual(editor.value as? String, "Avant Tu m’en veux ? Promis ? Après")
        verifyContext(in: app, first: first, editor: editor)
        review.tap()
        verifyReplacement(in: app, editor: editor)
    }
}
