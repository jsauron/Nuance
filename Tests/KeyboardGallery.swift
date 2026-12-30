#if targetEnvironment(simulator) && NUANCE_GALLERY
    import UIKit
    import XCTest

    final class KeyboardGallery: XCTestCase {
        @MainActor
        private func openList(_ screen: String, in view: UIView) {
            guard ["relations", "intentions"].contains(screen) else { return }
            let id = screen == "relations" ? "NuanceRelationship" : "NuanceIntention"
            func find(_ parent: UIView) -> UIButton? {
                if parent.accessibilityIdentifier == id { return parent as? UIButton }
                for child in parent.subviews {
                    if let target = find(child) { return target }
                }
                return nil
            }
            guard let picker = find(view) else { XCTFail("Missing choice"); return }
            picker.sendActions(for: .touchUpInside)
        }

        @MainActor
        private func prepare(_ screen: String, controller: KeyboardViewController) {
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
            let options = ReviewContext(relationship: .friend, intention: screen == "confidence" ? .feeling : .reserve)
            let suggestions = ["demain", "demande", "demi"].map { word in
                let button = UIButton(type: .system)
                button.setTitle(word, for: .normal)
                button.tintColor = .label
                return button
            }
            controller.prepareGallery(screen, sample: draft, options: options, suggestions: suggestions)
        }

        @MainActor
        func testScreens() throws {
            try XCTSkipUnless(ProcessInfo.processInfo.environment["NUANCE_EPHEMERAL_SIM"] == "1")
            XCTAssertNotNil(UIImage(named: "Mark", in: Bundle(for: NuanceButton.self), compatibleWith: nil))
            for theme in ["light", "dark"] {
                for screen in ["typing", "suggestion", "review", "pause", "card", "context", "compact",
                               "unselected", "ambiguous", "undo", "import", "relations", "intentions",
                               "keep", "smallcard", "longcard", "axcard", "why", "partial", "invitation", "confidence", "pausecard", "modified", "unconfirmed", "observation", "limit"] {
                    let style = UITraitCollection(userInterfaceStyle: theme == "light" ? .light : .dark)
                    style.performAsCurrent {
                        let controller = KeyboardViewController()
                        controller.traitOverrides.userInterfaceStyle = theme == "light" ? .light : .dark
                        controller.traitOverrides.preferredContentSizeCategory = .large
                        guard let view = controller.view else { XCTFail("No keyboard"); return }
                        view.overrideUserInterfaceStyle = style.userInterfaceStyle
                        let small = ["compact", "smallcard", "axcard"].contains(screen)
                        let size = small ? CGSize(width: 320, height: 216) : CGSize(width: 393, height: 270)
                        view.frame = CGRect(origin: .zero, size: size)
                        view.setNeedsLayout()
                        view.layoutIfNeeded()
                        self.prepare(screen, controller: controller)
                        if screen == "axcard" {
                            controller.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
                        }
                        self.openList(screen, in: view)
                        view.setNeedsLayout()
                        view.layoutIfNeeded()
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
