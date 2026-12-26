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
        func testScreens() throws {
            try XCTSkipUnless(ProcessInfo.processInfo.environment["NUANCE_EPHEMERAL_SIM"] == "1")
            XCTAssertNotNil(UIImage(named: "Mark", in: Bundle(for: NuanceButton.self), compatibleWith: nil))
            for theme in ["light", "dark"] {
                for screen in ["typing", "suggestion", "review", "pause", "card", "context", "compact",
                               "unselected", "ambiguous", "undo", "import", "relations", "intentions",
                               "keep", "smallcard", "longcard", "axcard"] {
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
                        controller.prepareGallery(screen)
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
