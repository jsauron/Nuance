import UIKit
import XCTest

final class RemotePreviewTests: XCTestCase {
    private let draft = "Oui, ça me ferait plaisir de te revoir 😊"
    private let received = "On se voit jeudi ?"
    private let blocked = "Mon mot de passe est à changer."

    func testSensitiveAndObscuredInputsRemainLocal() {
        for text in [blocked, "", "  \n", "Un IBAN", "code de vérification", "3 9 2 7", "１２３４",
                     "12–34", "clé API", "Copie nuance-mac", "XNUANCE–MAC", "pa\u{200D}ssword", "abc\u{202E}", "ma fille", "Il a 15 ans",
                     "rdv à l’hôpital", "mon dossier confidentiel", "une photo intime", "nom@example.invalid",
                     "https://example.invalid/", "25 boulevard du Vent", "Carte bancaire"] {
            XCTAssertFalse(RemotePrivacy.allows(text))
            XCTAssertFalse(RemotePrivacy.allows(draft: draft, received: text.isEmpty ? " " : text))
        }
        XCTAssertTrue(RemotePrivacy.allows("Je te dirai demain.\nLe rendez-vous est à 19h30. 👩‍🚀"))
        XCTAssertTrue(RemotePrivacy.allows(draft: draft, received: received))
    }

    func testBoundedInputWithoutTruncation() {
        let limit = String(repeating: "ça ", count: 333) + "!"
        let bytes = String(repeating: "😊", count: 512)
        XCTAssertTrue(RemotePrivacy.allows(limit))
        XCTAssertFalse(RemotePrivacy.allows(limit + "!"))
        XCTAssertTrue(RemotePrivacy.allows(bytes))
        XCTAssertFalse(RemotePrivacy.allows(bytes + "!"))
        XCTAssertFalse(RemotePrivacy.allows(draft: bytes, received: limit))
    }

    @MainActor
    private func find(_ id: String, in view: UIView) -> UIView? {
        if view.accessibilityIdentifier == id { return view }
        for child in view.subviews {
            if let match = find(id, in: child) { return match }
        }
        return nil
    }

    @MainActor
    private func tap(_ name: String, in view: RemotePreview) throws {
        let target = try XCTUnwrap(find("NuanceRemote" + name, in: view) as? UIButton)
        target.sendActions(for: .touchUpInside)
        view.layoutIfNeeded()
    }

    @MainActor
    func testSingleConfirmationWithOptionalContext() throws {
        for taps in 0 ... 2 {
            var calls: [String] = []
            let view = RemotePreview(draft: draft, received: received, relation: "Amitié", intention: "Garder ma réserve",
                                     onConfirm: { calls.append($0) }, onCancel: { XCTFail("Unexpected cancellation") })
            view.frame = CGRect(x: 0, y: 0, width: 383, height: 260)
            view.layoutIfNeeded()
            let text = try XCTUnwrap(find("NuanceRemoteDraft", in: view) as? UILabel)
            XCTAssertEqual(text.text, draft)
            let reply = try XCTUnwrap(find("NuanceRemoteReceived", in: view) as? UILabel)
            XCTAssertEqual(reply.text, received)
            XCTAssertEqual(reply.superview?.isHidden, true)
            for _ in 0 ..< taps { try tap("Include", in: view) }
            XCTAssertEqual(reply.superview?.isHidden, taps != 1)
            XCTAssertEqual(calls, [])
            try tap("Confirm", in: view)
            try tap("Confirm", in: view)
            try tap("Cancel", in: view)
            XCTAssertEqual(calls, [taps == 1 ? received : ""])
        }
    }

    @MainActor
    func testReceivedMessageHasReadingSpaceBeforeConsent() throws {
        let view = RemotePreview(draft: draft, received: received, relation: "", intention: "",
                                 onConfirm: { _ in XCTFail("No submission during preview") }, onCancel: {})
        view.frame = CGRect(x: 0, y: 0, width: 320, height: 216)
        view.layoutIfNeeded()
        let reply = try XCTUnwrap(find("NuanceRemoteReceived", in: view) as? UILabel)
        let note = try XCTUnwrap(find("NuanceRemoteDisclosure", in: view))
        for _ in 0 ..< 2 {
            try tap("Include", in: view)
            let rect = reply.convert(reply.bounds, to: view)
            XCTAssertGreaterThanOrEqual(rect.height, reply.font.lineHeight.rounded(.down))
            XCTAssertTrue(view.bounds.intersects(rect))
            XCTAssertLessThanOrEqual(rect.maxY, note.convert(note.bounds, to: view).minY)
            try tap("Include", in: view)
            XCTAssertEqual(reply.superview?.isHidden, true)
        }
    }

    @MainActor
    func testClippedOrOverlappingReplyCancelsSubmission() throws {
        for clipped in [true, false] {
            var cancelled = 0
            let view = RemotePreview(draft: draft, received: received, relation: "", intention: "",
                                     onConfirm: { _ in XCTFail("Unreviewable text") }, onCancel: { cancelled += 1 })
            view.frame = CGRect(x: 0, y: 0, width: 320, height: 216)
            view.layoutIfNeeded()
            try tap("Include", in: view)
            let reply = try XCTUnwrap(find("NuanceRemoteReceived", in: view))
            let note = try XCTUnwrap(find("NuanceRemoteDisclosure", in: view))
            if clipped { reply.bounds.size.height = 1 }
            else { note.frame.origin.y = 0 }
            try tap("Confirm", in: view)
            XCTAssertEqual(cancelled, 1)
        }
    }

    @MainActor
    func testCancellationAndSensitiveInputsCannotBeSubmitted() throws {
        var cancelled = 0
        let view = RemotePreview(draft: draft, received: blocked, relation: "", intention: "",
                                 onConfirm: { _ in XCTFail("Unexpected confirmation") }, onCancel: { cancelled += 1 })
        XCTAssertNil(find("NuanceRemoteInclude", in: view))
        XCTAssertNil(find("NuanceRemoteReceived", in: view))
        try tap("Cancel", in: view)
        try tap("Confirm", in: view)
        try tap("Cancel", in: view)
        XCTAssertEqual(cancelled, 1)
        for pair in [(blocked, ""), (draft, "texte libre")] {
            let rejected = RemotePreview(draft: pair.0, received: received, relation: pair.1, intention: "",
                                         onConfirm: { _ in XCTFail("Unexpected confirmation") }, onCancel: {})
            XCTAssertNil(find("NuanceRemoteConfirm", in: rejected))
            XCTAssertNotNil(find("NuanceRemoteBlocked", in: rejected))
            XCTAssertNotNil(find("NuanceRemoteCancel", in: rejected))
        }
    }

    @MainActor
    func testDetachedViewCannotSubmitAnEarlierSession() throws {
        let parent = UIView()
        let old = RemotePreview(draft: draft, received: "Jeudi à midi ?", relation: "", intention: "",
                                onConfirm: { _ in XCTFail("Expired confirmation") }, onCancel: { XCTFail("Expired cancellation") })
        parent.addSubview(old)
        try tap("Include", in: old)
        old.removeFromSuperview()
        var calls: [String] = []
        let new = RemotePreview(draft: draft, received: "Et vendredi ?", relation: "", intention: "",
                                onConfirm: { calls.append($0) }, onCancel: {})
        parent.addSubview(new)
        try tap("Confirm", in: old)
        try tap("Cancel", in: old)
        try tap("Confirm", in: new)
        XCTAssertEqual(calls, [""])
    }

    @MainActor
    func testLongPreviewAndActionsFitCompactWidth() throws {
        let message = String(repeating: "On se voit ? ", count: 45)
        let view = RemotePreview(draft: message, received: received, relation: "", intention: "",
                                 onConfirm: { _ in }, onCancel: {})
        view.frame = CGRect(x: 0, y: 0, width: 310, height: 170)
        view.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
        view.layoutIfNeeded()
        let scroll = try XCTUnwrap(view.subviews.first as? UIScrollView)
        let text = try XCTUnwrap(find("NuanceRemoteDraft", in: view) as? UILabel)
        XCTAssertEqual(text.text, message)
        XCTAssertEqual(text.numberOfLines, 0)
        XCTAssertGreaterThan(scroll.contentSize.height, view.bounds.height)
        for id in ["Cancel", "Confirm", "Include"] {
            let control = try XCTUnwrap(find("NuanceRemote" + id, in: view))
            XCTAssertGreaterThanOrEqual(control.bounds.height, 44)
            XCTAssertLessThanOrEqual(control.convert(control.bounds, to: view).maxX, view.bounds.maxX)
        }
    }

    #if targetEnvironment(simulator) && NUANCE_GALLERY
        @MainActor
        private func revealReply(in view: RemotePreview) {
            guard let button = find("NuanceRemoteInclude", in: view) as? UIButton,
                  let footer = find("NuanceRemoteConfirm", in: view),
                  let scroll = view.subviews.first as? UIScrollView else {
                XCTFail("Missing preview controls")
                return
            }
            button.sendActions(for: .touchUpInside)
            view.layoutIfNeeded()
            scroll.scrollRectToVisible(footer.convert(footer.bounds, to: scroll), animated: false)
        }

        @MainActor
        func testScreens() throws {
            try XCTSkipUnless(ProcessInfo.processInfo.environment["NUANCE_EPHEMERAL_SIM"] == "1")
            for theme in ["light", "dark"] {
                let style = UITraitCollection(userInterfaceStyle: theme == "light" ? .light : .dark)
                for screen in ["remote", "remote-share", "remote-blocked"] {
                    style.performAsCurrent {
                        let view = RemotePreview(draft: screen == "remote-blocked" ? blocked : draft,
                                                 received: received, relation: "Amitié", intention: "Garder ma réserve",
                                                 onConfirm: { _ in XCTFail("Unexpected confirmation") }, onCancel: {})
                        let controller = UIViewController()
                        controller.traitOverrides.userInterfaceStyle = style.userInterfaceStyle
                        controller.traitOverrides.preferredContentSizeCategory = .large
                        let size = CGSize(width: 383, height: 260)
                        controller.view.frame = CGRect(origin: .zero, size: size)
                        controller.view.overrideUserInterfaceStyle = style.userInterfaceStyle
                        controller.view.addSubview(view)
                        // Hostless XCTest never makes this hierarchy a key window.
                        // Propagate the appearance synchronously before capturing its layers.
                        view.traitOverrides.userInterfaceStyle = style.userInterfaceStyle
                        controller.updateTraitsIfNeeded()
                        view.updateTraitsIfNeeded()
                        view.backgroundColor = .secondarySystemBackground
                        view.frame = controller.view.bounds
                        controller.view.layoutIfNeeded()
                        view.layoutIfNeeded()
                        XCTAssertEqual(view.traitCollection.userInterfaceStyle, style.userInterfaceStyle)
                        if screen == "remote-share" { self.revealReply(in: view) }
                        let format = UIGraphicsImageRendererFormat()
                        format.scale = 2
                        let data = UIGraphicsImageRenderer(size: size, format: format).pngData { output in
                            controller.view.layer.render(in: output.cgContext)
                        }
                        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.png")
                        attachment.name = "NuanceUX-\(screen)-\(theme)"
                        attachment.lifetime = .keepAlways
                        self.add(attachment)
                    }
                }
            }
        }
    #endif
}
