#if targetEnvironment(simulator) && NUANCE_GALLERY
    import XCTest

    final class HomeGallery: XCTestCase {
        @MainActor
        func testScreens() throws {
            try XCTSkipUnless(ProcessInfo.processInfo.environment["NUANCE_EPHEMERAL_SIM"] == "1", "Disposable simulator only")
            continueAfterFailure = false
            for appearance in ["light", "dark"] {
                let app = XCUIApplication()
                app.launchArguments = ["-NuanceAppearance", appearance, "-nuanceGuideCompleted", "NO"]
                app.launch()
                defer { app.terminate() }

                let message = app.staticTexts["ExampleMessage"]
                XCTAssertTrue(message.waitForExistence(timeout: 10))
                XCTAssertTrue(message.label.hasPrefix("Désolée"))
                XCTAssertTrue(app.buttons["ExampleAction"].exists)
                let start = app.buttons["Activer le clavier"]
                XCTAssertTrue(start.exists)
                capture("home-\(appearance)", in: app)
                keySetup(appearance, in: app)

                for (screen, prefix) in [("amitie", "Je suis épuisée"), ("crush", "J’ai écouté")] {
                    app.buttons["Exemple suivant"].tap()
                    XCTAssertTrue(message.label.hasPrefix(prefix))
                    capture("\(screen)-\(appearance)", in: app)
                }

                if !start.isHittable { app.swipeUp() }
                start.tap()
                XCTAssertTrue(app.buttons["Terminé"].waitForExistence(timeout: 5))
                XCTAssertTrue(app.buttons["Ouvrir les réglages de Nuance"].exists)
                capture("guide-\(appearance)", in: app)
                // A launch override masks writes to AppStorage. Capture the second state
                // without changing the fresh install used by testHomeExamplesAndGuide.
                app.terminate()
                app.launchArguments = ["-NuanceAppearance", appearance, "-nuanceGuideCompleted", "YES", "-NuanceHostFixture"]
                app.launch()
                let trial = app.buttons["Essayer Nuance"]
                XCTAssertTrue(trial.waitForExistence(timeout: 5))
                if !trial.isHittable { app.swipeUp() }
                trial.tap()
                let review = app.buttons["Relire"].firstMatch
                XCTAssertTrue(review.waitForExistence(timeout: 5))
                review.tap()
                XCTAssertTrue(app.buttons["NuanceHostProposal"].waitForExistence(timeout: 8))
                capture("trial-\(appearance)", in: app)
                app.buttons["NuanceHostProposal"].tap()
                let undo = app.buttons["Annuler le remplacement"].firstMatch
                XCTAssertTrue(undo.waitForExistence(timeout: 5))
                XCTAssertEqual(app.textViews.firstMatch.value as? String, "Tu m’en veux ?")
                capture("trial-applied-\(appearance)", in: app)
                undo.tap()
                XCTAssertEqual(app.textViews.firstMatch.value as? String, "Tu m’en veux ? Promis ?")
                contextTrial(appearance, in: app)
            }
        }

        @MainActor
        private func keySetup(_ appearance: String, in app: XCUIApplication) {
            let settings = app.buttons["NuancePrivacy"]
            XCTAssertTrue(settings.waitForExistence(timeout: 5))
            XCTAssertEqual(settings.label, "OpenAI et confidentialité")
            reveal(settings, in: app)
            settings.tap()
            let entry = app.secureTextFields["NuanceKeyEntry"]
            XCTAssertTrue(entry.waitForExistence(timeout: 5))
            let save = app.buttons["NuanceKeySave"]
            XCTAssertTrue(save.waitForExistence(timeout: 5))
            XCTAssertFalse(save.isEnabled)
            XCTAssertFalse(app.buttons["NuanceKeyTest"].exists)
            let automation = app.switches["NuanceAutomaticOpenAI"].firstMatch
            XCTAssertTrue(automation.waitForExistence(timeout: 5))
            XCTAssertFalse(automation.isEnabled)
            XCTAssertEqual(automation.value as? String, "0")
            let usage = app.staticTexts["NuanceUsageCalls"].firstMatch
            XCTAssertTrue(usage.waitForExistence(timeout: 5))
            XCTAssertTrue(usage.label.hasPrefix("0 sur "))
            // The gallery only captures the empty form, with no typing or API call.
            capture("key-\(appearance)", in: app)
            app.buttons["Fermer"].firstMatch.tap()
            XCTAssertTrue(entry.waitForNonExistence(timeout: 5))
        }

        // SwiftUI Form creates offscreen rows lazily. Scroll the sheet by a bounded
        // distance and stop when the actual control is hittable, never tap by position.
        @MainActor
        private func reveal(_ button: XCUIElement, in app: XCUIApplication) {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.78))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.28))
            for _ in 0 ..< 3 {
                if button.exists, button.isHittable { break }
                start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.2)
            }
            XCTAssertTrue(button.waitForExistence(timeout: 5))
            XCTAssertTrue(button.isHittable)
        }

        @MainActor
        private func contextTrial(_ appearance: String, in app: XCUIApplication) {
            app.terminate()
            app.launchArguments = ["-NuanceAppearance", appearance, "-nuanceGuideCompleted", "YES", "-NuanceTrialContextFixture"]
            app.launch()
            let trial = app.buttons["Essayer Nuance"]
            XCTAssertTrue(trial.waitForExistence(timeout: 10))
            if !trial.isHittable { app.swipeUp() }
            trial.tap()
            let review = app.buttons["Relire"].firstMatch
            XCTAssertTrue(review.waitForExistence(timeout: 5))
            XCTAssertFalse(review.isEnabled)
            let apply = app.buttons["Appliquer le contexte"]
            reveal(apply, in: app)
            capture("trial-preview-\(appearance)", in: app)
            apply.tap()
            let context = app.buttons["NuanceTrialContext"]
            XCTAssertTrue(context.waitForExistence(timeout: 5))
            XCTAssertTrue(review.isEnabled)
            let copy = app.buttons["Copier le contexte pour le clavier"]
            XCTAssertTrue(copy.exists)
            capture("trial-confirmed-\(appearance)", in: app)

            context.tap()
            maskFirstTurn(appearance, in: app)
            let clear = app.buttons["NuanceTrialClear"]
            reveal(clear, in: app)
            XCTAssertEqual(clear.label, "Effacer l’extrait")
            XCTAssertTrue(clear.isEnabled)
            clear.tap()
            XCTAssertFalse(clear.exists)
            XCTAssertFalse(review.isEnabled)
            XCTAssertFalse(copy.exists)
            let cancel = app.buttons["Annuler"]
            reveal(cancel, in: app)
            cancel.tap()
            XCTAssertTrue(copy.waitForExistence(timeout: 5))
            XCTAssertTrue(review.isEnabled)
        }

        @MainActor
        private func maskFirstTurn(_ appearance: String, in app: XCUIApplication) {
            let turn = app.buttons["NuanceTrialTurn-0"]
            reveal(turn, in: app)
            turn.tap()
            let mask = app.buttons["NuanceTrialMask-0"]
            reveal(mask, in: app)
            mask.tap()
            let excluded = app.buttons["NuanceTrialMasked-0"]
            XCTAssertTrue(excluded.waitForExistence(timeout: 5))
            XCTAssertFalse(excluded.label.contains("Jeudi"))
            XCTAssertTrue(app.buttons["NuanceTrialTurn-1"].exists)
            capture("trial-masked-\(appearance)", in: app)
        }

        @MainActor
        private func capture(_ screen: String, in app: XCUIApplication) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "NuanceUX-\(screen)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }
#endif
