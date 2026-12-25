#if targetEnvironment(simulator) && NUANCE_GALLERY
    import UIKit
    import XCTest

    final class KeyboardGallery: XCTestCase {
        @MainActor
        func testScreens() throws {
            try XCTSkipUnless(ProcessInfo.processInfo.environment["NUANCE_EPHEMERAL_SIM"] == "1")
            XCTAssertNotNil(UIImage(named: "Mark", in: Bundle(for: NuanceButton.self), compatibleWith: nil))
            for theme in ["light", "dark"] {
                for screen in ["typing", "suggestion", "review", "pause", "card", "context", "compact"] {
                    let controller = KeyboardViewController()
                    controller.traitOverrides.userInterfaceStyle = theme == "light" ? .light : .dark
                    controller.traitOverrides.preferredContentSizeCategory = .large
                    let view = try XCTUnwrap(controller.view)
                    let size = screen == "compact" ? CGSize(width: 320, height: 216) : CGSize(width: 393, height: 270)
                    view.frame = CGRect(origin: .zero, size: size)
                    view.setNeedsLayout()
                    view.layoutIfNeeded()
                    controller.prepareGallery(screen)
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
                    add(attachment)
                }
            }
        }
    }
#endif
