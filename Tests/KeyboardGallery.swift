#if targetEnvironment(simulator) && NUANCE_GALLERY
    import UIKit
    import XCTest

    final class KeyboardGallery: XCTestCase {
        private let contexts = [
            "exchange": "Message reçu · « On se voit jeudi ? »\nMoi · Oui, vers midi.",
            "masked": "Moi · Je pars de l’atelier.\nMessage reçu · À tout à l’heure !",
            "mixed": "Message reçu · Vers midi ?\nD’accord.",
            "verified": "Message reçu · Tu préfères jeudi ?",
            "overflow": (1 ... 7).map { "Moi · Étape \($0)" }.joined(separator: "\n"),
            "correction": "Moi · Je peux passer\nMoi · jeudi matin.",
            "smallcontext": ""
        ]

        @MainActor
        private func find(_ id: String, in parent: UIView) -> UIView? {
            if parent.accessibilityIdentifier == id { return parent }
            for child in parent.subviews {
                if let target = find(id, in: child) { return target }
            }
            return nil
        }

        @MainActor
        private func tap(_ id: String, in view: UIView) {
            guard let button = find(id, in: view) as? UIButton, button.isEnabled else {
                XCTFail("Missing or disabled control \(id)")
                return
            }
            var ancestor = button.superview
            while let parent = ancestor {
                if let scroll = parent as? UIScrollView {
                    scroll.scrollRectToVisible(button.convert(button.bounds, to: scroll), animated: false)
                    break
                }
                ancestor = parent.superview
            }
            button.sendActions(for: .touchUpInside)
            view.layoutIfNeeded()
        }

        @MainActor
        private func exerciseContext(_ screen: String, in view: UIView) {
            if screen == "relations" { tap("NuanceRelationship", in: view) }
            if screen == "intentions" { tap("NuanceIntention", in: view) }
            guard contexts[screen] != nil else { return }
            func enabled(_ id: String) -> Bool? { (find(id, in: view) as? UIButton)?.isEnabled }
            let apply = "NuanceApplyContext"
            XCTAssertEqual(enabled(apply), screen == "smallcontext")
            if screen == "smallcontext" {
                XCTAssertEqual(enabled("NuanceContextWrite"), true)
                XCTAssertEqual(enabled("NuanceRelationship"), true)
                XCTAssertEqual(enabled("NuanceIntention"), true)
            } else {
                let invalid = screen == "overflow" || screen == "mixed"
                XCTAssertEqual(find("NuanceContextIssue", in: view) != nil, invalid)
                XCTAssertEqual(enabled("NuanceVerifyContext"), !invalid)
            }
            if screen == "exchange" {
                XCTAssertEqual(find("NuanceContextSpeaker0", in: view)?.accessibilityLabel?.contains("Citation"), true)
                XCTAssertEqual(enabled("NuanceContextSpeaker1"), true)
                guard let first = find("NuanceContextSpeaker0", in: view),
                      let footer = find(apply, in: view) else { XCTFail("Missing preview"); return }
                let bounds = first.convert(first.bounds, to: view)
                XCTAssertGreaterThanOrEqual(bounds.height, 44)
                XCTAssertLessThanOrEqual(bounds.maxY, footer.convert(footer.bounds, to: view).minY)
            }
            if screen == "verified" || screen == "masked" {
                tap("NuanceVerifyContext", in: view)
                XCTAssertEqual(enabled(apply), true)
            }
            if screen == "masked" {
                tap("NuanceContextOptions0", in: view)
                tap("NuanceContextMask0", in: view)
                XCTAssertEqual(enabled("NuanceContextSpeaker0"), false)
                XCTAssertEqual(enabled("NuanceContextSpeaker1"), true)
                XCTAssertEqual(enabled(apply), false)
            }
            if screen == "correction" {
                tap("NuanceContextOptions1", in: view)
                XCTAssertEqual(enabled("NuanceContextMerge1"), true)
                XCTAssertEqual(enabled("NuanceContextUp1"), true)
                XCTAssertEqual(enabled("NuanceContextDown1"), false)
            }
            guard let footer = find(apply, in: view) else { XCTFail("Missing footer"); return }
            XCTAssertGreaterThanOrEqual(footer.bounds.height, 44)
            XCTAssertTrue(view.bounds.contains(footer.convert(footer.bounds, to: view)))
        }

        @MainActor
        private func previewAuto(_ screen: String, controller: KeyboardViewController, words: [UIButton]) {
            guard let view = controller.view,
                  let strip = find("NuanceAutoPause", in: view)?.superview as? KeyboardStrip else {
                XCTFail("Missing keyboard strip")
                return
            }
            strip.autoEnabled = true
            view.layoutIfNeeded()
            controller.prepareGallery("typing", sample: nil, options: .init(), suggestions: words)
            if screen == "auto-on" {
                XCTAssertFalse(strip.suggestions.isHidden)
                return
            }
            let long = screen == "auto-long"
            let sample = long ? "Si je sors avant dix-huit heures, je te confirme le rendez-vous de demain." : "J’ai adoré hier soir."
            strip.showSignal(.shorten)
            strip.showAuto(sample, ready: screen != "auto-preview")
            view.layoutIfNeeded()
            XCTAssertFalse(strip.autoProposal.isHidden)
            XCTAssertEqual(strip.autoNeedsExpansion, long)
        }

        @MainActor
        private func prepare(_ screen: String, controller: KeyboardViewController) {
            if screen.hasPrefix("mac-") {
                controller.prepareMacGallery(question: screen == "mac-question")
                return
            }
            let draft: String?
            switch screen {
            case "observation": draft = "Je regarde ton profil cinq fois par jour."
            case "limit": draft = "Je refuse de publier tes messages."
            case "keep": draft = "On se retrouve à midi."
            case "longcard": draft = "Je voulais juste te dire que si Zoé confirme, je pourrai livrer jeudi."
            case "invitation", "confidence": draft = "J’aimerais te revoir vendredi. Je pense à toi chaque jour."
            case "pausecard": draft = "Tu es ignoble. Ça m’a fait mal."
            case "card", "modified", "unselected", "ambiguous", "undo", "smallcard", "axcard", "why", "partial":
                draft = "Tu m’en veux ? Promis ?"
            default: draft = nil
            }
            let options = ReviewContext(relationship: .friend, intention: screen == "confidence" ? .feeling : .reserve,
                                        situation: contexts[screen] ?? "")
            let suggestions = ["demain", "demande", "demi"].map { word in
                let button = UIButton(type: .system)
                button.setTitle(word, for: .normal)
                button.tintColor = .label
                return button
            }
            if screen.hasPrefix("auto-") {
                previewAuto(screen, controller: controller, words: suggestions)
                return
            }
            controller.prepareGallery(screen, sample: draft, options: options, suggestions: suggestions)
        }

        @MainActor
        func testScreens() throws {
            try XCTSkipUnless(ProcessInfo.processInfo.environment["NUANCE_EPHEMERAL_SIM"] == "1")
            XCTAssertNotNil(UIImage(named: "Mark", in: Bundle(for: NuanceButton.self), compatibleWith: nil))
            for theme in ["light", "dark"] {
                for screen in ["auto-on", "auto-preview", "auto-selected", "auto-long",
                               "mac-result", "mac-question", "typing", "suggestion", "review", "pause", "card", "context", "compact",
                               "unselected", "ambiguous", "undo", "import", "relations", "intentions",
                               "keep", "smallcard", "longcard", "axcard", "why", "partial", "invitation", "confidence",
                               "pausecard", "modified", "unconfirmed", "observation", "limit"] + contexts.keys.sorted() {
                    let style = UITraitCollection(userInterfaceStyle: theme == "light" ? .light : .dark)
                    style.performAsCurrent {
                        let controller = KeyboardViewController()
                        controller.traitOverrides.userInterfaceStyle = theme == "light" ? .light : .dark
                        controller.traitOverrides.preferredContentSizeCategory = .large
                        guard let view = controller.view else { XCTFail("No keyboard"); return }
                        view.overrideUserInterfaceStyle = style.userInterfaceStyle
                        let small = ["compact", "smallcard", "axcard", "smallcontext", "auto-long"].contains(screen)
                        let size = small ? CGSize(width: 320, height: 216) : CGSize(width: 393, height: 270)
                        view.frame = CGRect(origin: .zero, size: size)
                        view.setNeedsLayout()
                        view.layoutIfNeeded()
                        self.prepare(screen, controller: controller)
                        if screen == "axcard" {
                            controller.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
                        }
                        view.setNeedsLayout()
                        view.layoutIfNeeded()
                        self.exerciseContext(screen, in: view)
                        let format = UIGraphicsImageRendererFormat()
                        format.scale = 2
                        let data = UIGraphicsImageRenderer(size: size, format: format).pngData { output in
                            view.layer.render(in: output.cgContext)
                        }
                        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.png")
                        attachment.name = "NuanceUX-\(screen)-\(theme)"
                        attachment.lifetime = .keepAlways
                        self.add(attachment)
                    }
                }
            }
        }
    }
#endif
