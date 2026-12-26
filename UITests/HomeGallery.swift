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
            }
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
