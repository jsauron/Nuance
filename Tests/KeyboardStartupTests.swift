import XCTest
import UIKit

final class GlassKeyStartupTests: XCTestCase {
    @MainActor
    func testUtilitySymbolsAlwaysDrawAboveGlass() throws {
        for symbol in ["shift", "delete.left", "globe", "face.smiling"] {
            let button = GlassKey("Commande", style: .utility, symbol: symbol)
            button.frame = CGRect(x: 0, y: 0, width: 48, height: 44)
            button.layoutIfNeeded()
            let icon = try XCTUnwrap(button.symbolView)
            XCTAssertNotNil(icon.image)
            XCTAssertEqual(icon.frame, button.bounds)
            XCTAssertFalse(icon.isUserInteractionEnabled)
            let glass = try XCTUnwrap(button.layer.sublayers?.first { $0 is CAGradientLayer })
            XCTAssertGreaterThan(icon.layer.zPosition, glass.zPosition)
            let layers = try XCTUnwrap(button.layer.sublayers)
            let symbolIndex = try XCTUnwrap(layers.firstIndex(of: icon.layer))
            XCTAssertGreaterThan(symbolIndex, try XCTUnwrap(layers.firstIndex(of: glass)))
            XCTAssertTrue(button.isEnabled)
            XCTAssertEqual(button.tintAdjustmentMode, .normal)
        }
    }

    @MainActor
    func testOnlyNonLetterKeysBuildAMaskedRim() throws {
        for style in [GlassKey.Style.letter, .utility, .pill, .primary, .enter] {
            let key = GlassKey("A", style: style)
            XCTAssertEqual(key.hasRim, style != .letter)
            for width in [CGFloat(28), 44] {
                key.frame = CGRect(x: 0, y: 0, width: width, height: 40)
                key.setNeedsLayout()
                key.layoutIfNeeded()
                let gradients = try XCTUnwrap(key.layer.sublayers).compactMap { $0 as? CAGradientLayer }
                XCTAssertEqual(gradients.count, style == .letter ? 1 : 2)
                XCTAssertEqual(gradients.first?.frame, key.bounds)
                XCTAssertNotNil(key.layer.shadowPath)
                if style != .letter {
                    let mask = try XCTUnwrap(gradients.last?.mask as? CAShapeLayer)
                    XCTAssertEqual(mask.frame, key.bounds)
                    XCTAssertNotNil(mask.path)
                }
            }
        }
    }
}

@MainActor
private func find(_ name: String, _ parent: UIView) -> UIView? {
    if parent.accessibilityLabel == name || parent.accessibilityIdentifier == name { return parent }
    for child in parent.subviews {
        if let result = find(name, child) { return result }
    }
    return nil
}

final class KeyboardStripTests: XCTestCase {
    @MainActor
    func testCuesAndCompletionsKeepGridStableAtLargeTextSizes() throws {
        let controller = KeyboardViewController()
        controller.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
        controller.traitOverrides.accessibilityContrast = .high
        controller.loadViewIfNeeded()
        let view = controller.view!
        let review = try XCTUnwrap(find("Nuance", view) as? NuanceButton)
        let status = try XCTUnwrap(find("NuanceStatus", view) as? UILabel)
        let grid = try XCTUnwrap(find("NuanceKeyGrid", view))
        let cases: [(ReadingCue, String)] = [
            (.reserve, "À relire"), (.shorten, "Suggestion"), (.clarify, "À relire"), (.pause, "Pause")
        ]
        for size in [CGSize(width: 320, height: 216), CGSize(width: 440, height: 302), CGSize(width: 844, height: 180)] {
            view.frame = CGRect(origin: .zero, size: size)
            view.setNeedsLayout()
            view.layoutIfNeeded()
            let baseline = grid.convert(grid.bounds, to: view)
            for (cue, title) in cases {
                try verifySuggestionWithCue(cue, title: title, in: controller, gridFrame: baseline)
                controller.displayCue(nil, indicator: .neutral, source: "Règles locales", sample: "")
                view.layoutIfNeeded()
                XCTAssertEqual(review.signal, .neutral)
                XCTAssertNil(review.accessibilityValue)
                XCTAssertTrue(status.isHidden)
                XCTAssertEqual(grid.convert(grid.bounds, to: view), baseline)
            }
        }
        controller.displayCue("Relire ?", indicator: .reserve, source: "IA Apple", sample: "Exemple")
        XCTAssertFalse(status.isHidden)
        XCTAssertEqual(status.text, "Relire ?")
        XCTAssertTrue(review.accessibilityValue?.contains("IA Apple") == true)
        controller.viewWillDisappear(false)
        XCTAssertNil(review.accessibilityValue)
        controller.viewWillAppear(false)
        view.layoutIfNeeded()
        XCTAssertEqual((grid as? UIStackView)?.arrangedSubviews.count, 4)
        XCTAssertNotNil(find("a", grid))
        XCTAssertTrue(status.isHidden)
    }

    @MainActor
    private func verifySuggestionWithCue(_ cue: ReadingCue, title: String, in controller: KeyboardViewController,
                                         gridFrame baseline: CGRect) throws {
        let view = controller.view!
        let review = try XCTUnwrap(find("Nuance", view) as? NuanceButton)
        let status = try XCTUnwrap(find("NuanceStatus", view) as? UILabel)
        let words = try XCTUnwrap(find("NuanceSuggestions", view) as? UIStackView)
        let grid = try XCTUnwrap(find("NuanceKeyGrid", view))
        let option = UIButton(type: .system)
        option.setTitle("Oui", for: .normal)
        var accepted = 0
        option.addAction(UIAction { _ in accepted += 1 }, for: .touchUpInside)
        controller.displaySuggestions([option])
        view.layoutIfNeeded()
        XCTAssertFalse(words.isHidden)
        XCTAssertGreaterThanOrEqual(option.bounds.width, 44)
        XCTAssertGreaterThanOrEqual(option.bounds.height, 44)
        XCTAssertEqual(grid.convert(grid.bounds, to: view), baseline)
        controller.displayCue("Une pause ?", indicator: cue, source: "Règles locales", sample: "Exemple")
        view.layoutIfNeeded()
        XCTAssertFalse(words.isHidden)
        XCTAssertTrue(status.isHidden)
        XCTAssertEqual(review.signal, cue)
        let caption = try XCTUnwrap(find("NuanceSignalCaption", view) as? UILabel)
        XCTAssertEqual(caption.isHidden ? nil : caption.text, title)
        let edge = review.convert(CGPoint(x: review.bounds.maxX - 1, y: 11), to: view)
        XCTAssertTrue(view.hitTest(edge, with: nil) === review)
        XCTAssertTrue(review.title(for: .normal)?.isEmpty ?? true)
        XCTAssertTrue(review.accessibilityValue?.contains(title) == true)
        XCTAssertTrue(review.accessibilityValue?.contains("Une pause ?") == true)
        XCTAssertTrue(review.accessibilityValue?.contains("Règles locales") == true)
        XCTAssertTrue(option.isEnabled)
        XCTAssertTrue(option.isDescendant(of: words))
        let center = option.convert(CGPoint(x: option.bounds.midX, y: option.bounds.midY), to: view)
        let hit = try XCTUnwrap(view.hitTest(center, with: nil) as? UIButton)
        XCTAssertTrue(hit === option)
        hit.sendActions(for: .touchUpInside)
        XCTAssertEqual(accepted, 1)
        XCTAssertEqual(grid.convert(grid.bounds, to: view), baseline)
        controller.displaySuggestions([])
        view.layoutIfNeeded()
        XCTAssertTrue(words.isHidden)
        XCTAssertTrue(caption.isHidden)
        XCTAssertFalse(status.isHidden)
        XCTAssertEqual(status.text, "Une pause ?")
        XCTAssertEqual(review.signal, cue)
        XCTAssertEqual(grid.convert(grid.bounds, to: view), baseline)
    }
}

final class KeyboardStartupTests: XCTestCase {
    @MainActor
    func testOnlyQuoteTextPresentInTheDraft() {
        let draft = "Promis ? 🌙 À demain."
        XCTAssertEqual(KeyboardViewController.passage("Question · « promis ? »", in: draft), "Promis ?")
        XCTAssertEqual(KeyboardViewController.passage("🌙 À demain", in: draft), "🌙 À demain")
        XCTAssertNil(KeyboardViewController.passage("« Message absent »", in: draft))
        XCTAssertNil(KeyboardViewController.passage(draft, in: draft))
        XCTAssertFalse(Relationship.allCases.map(\.rawValue).contains("Autre"))
    }

    @MainActor
    func testFastOverlappingTouchesAreCommittedOnceInOrder() throws {
        let keyboard = KeyboardViewController()
        keyboard.loadViewIfNeeded()
        func find(_ parent: UIView) -> UIView? {
            if parent.accessibilityIdentifier == "NuanceKeyGrid" { return parent }
            return parent.subviews.lazy.compactMap { find($0) }.first
        }
        let grid = try XCTUnwrap(find(keyboard.view))
        var output = ""
        let a = keyboard.typingKey("a", hold: true) { output += "a" }
        let e = keyboard.typingKey("e", hold: true) { output += "e" }
        let t = keyboard.typingKey("t", hold: false) { output += "t" }
        for key in [a, e, t] { grid.addSubview(key) }
        for _ in 0 ..< 40 {
            a.sendActions(for: .touchDown)
            e.sendActions(for: .touchDown)
            a.sendActions(for: .touchUpOutside)
            t.sendActions(for: .touchDown)
            e.sendActions(for: .touchUpInside)
            t.sendActions(for: .touchUpInside)
        }
        XCTAssertEqual(output, String(repeating: "aet", count: 40))
        a.sendActions(for: .touchDown)
        a.sendActions(for: .touchCancel)
        e.sendActions(for: .touchDown)
        e.sendActions(for: .touchUpInside)
        XCTAssertEqual(output, String(repeating: "aet", count: 40) + "e")

        output = ""
        let space = keyboard.typingKey("espace", hold: true) { output += " " }
        grid.addSubview(space)
        var durations = [Double]()
        for _ in 0 ..< 100 {
            let start = ProcessInfo.processInfo.systemUptime
            e.sendActions(for: .touchDown)
            space.sendActions(for: .touchDown)
            e.sendActions(for: .touchCancel)
            a.sendActions(for: .touchDown)
            space.sendActions(for: .touchUpOutside)
            a.sendActions(for: .touchUpInside)
            a.sendActions(for: .touchDown)
            a.sendActions(for: .touchUpInside)
            durations.append((ProcessInfo.processInfo.systemUptime - start) * 1000)
        }
        XCTAssertEqual(output, String(repeating: "e aa", count: 100))
        durations.sort()
        print("SYNTHETIC_FOUR_KEYS_MS p50", durations[49], "p95", durations[94])
        output = ""
        a.sendActions(for: .touchDown)
        XCTAssertTrue(t.accessibilityActivate())
        a.sendActions(for: .touchUpInside)
        XCTAssertEqual(output, "at")
        output = ""
        e.sendActions(for: .touchDown)
        keyboard.viewWillDisappear(false)
        e.sendActions(for: .touchUpInside)
        XCTAssertEqual(output, "")
    }

    @MainActor
    func testKeyboardLoadsBeforeAHostTextFieldIsAttached() {
        let keyboard = KeyboardViewController()
        keyboard.loadViewIfNeeded()
        let view = keyboard.view!
        view.frame = CGRect(x: 0, y: 0, width: 375, height: 310)
        view.layoutIfNeeded()
        func visible(_ view: UIView) -> [String] {
            if view.isHidden { return [] }
            if let button = view as? UIButton {
                XCTAssertGreaterThan(button.bounds.height, 10)
                return [button.accessibilityLabel ?? ""]
            }
            return view.subviews.flatMap { visible($0) }
        }
        let controls = visible(view)
        for label in ["Nuance", "Contexte", "Réglages", "a", "z", "espace", "Changer de clavier"] {
            XCTAssertTrue(controls.contains(label), label)
        }
        XCTAssertFalse(controls.contains("Clavier"))
    }

    @MainActor
    private func verifyLogo(in view: UIView) throws {
        let logo = try XCTUnwrap(find("Nuance", view) as? NuanceButton)
        XCTAssertFalse(logo.isHidden)
        XCTAssertTrue(view.bounds.contains(logo.convert(logo.bounds, to: view)))
        XCTAssertGreaterThanOrEqual(logo.bounds.width, 44)
        XCTAssertGreaterThanOrEqual(logo.bounds.height, 44)
    }

    @MainActor
    func testKeyboardFitsHostAndChangesPalette() throws {
        let keyboard = KeyboardViewController()
        keyboard.loadViewIfNeeded()
        let view = keyboard.view!
        func keys(_ parent: UIView) -> [GlassKey] {
            if parent.isHidden { return [] }
            if let button = parent as? GlassKey { return [button] }
            return parent.subviews.flatMap { keys($0) }
        }
        func tap(_ label: String) throws {
            let key = try XCTUnwrap(keys(view).first { $0.accessibilityLabel == label })
            key.sendActions(for: .touchUpInside)
        }
        for size in [CGSize(width: 320, height: 216), CGSize(width: 393, height: 260),
                     CGSize(width: 440, height: 302), CGSize(width: 844, height: 180)] {
            view.frame = CGRect(origin: .zero, size: size)
            for style in [UIUserInterfaceStyle.light, .dark] {
                keyboard.overrideUserInterfaceStyle = style
                for (page, action) in ["123", "#+=", "123", "ABC", "Émojis", "ABC"].enumerated() {
                    view.setNeedsLayout()
                    view.layoutIfNeeded()
                    let visible = keys(view)
                    try verifyLogo(in: view)
                    for key in visible {
                        let rect = key.convert(key.bounds, to: view)
                        XCTAssertTrue(view.bounds.contains(rect), "Outside keyboard: \(rect)")
                        XCTAssertGreaterThanOrEqual(rect.height, 20)
                    }
                    let enter = try XCTUnwrap(visible.first { $0.accessibilityLabel == "Retour" })
                    XCTAssertEqual(enter.title(for: .normal), "↵")
                    if page == 0 {
                        let grid = try XCTUnwrap(visible.first { $0.accessibilityLabel == "a" }?.superview?.superview as? UIStackView)
                        let rows = grid.arrangedSubviews.prefix(3).compactMap { $0 as? UIStackView }
                        let pitch = rows[0].arrangedSubviews[1].frame.midX - rows[0].arrangedSubviews[0].frame.midX
                        XCTAssertEqual(rows[2].arrangedSubviews[2].frame.midX - rows[2].arrangedSubviews[1].frame.midX, pitch, accuracy: 1)
                        let top = rows[0].arrangedSubviews
                        let bottom = rows[2].arrangedSubviews
                        for (left, right) in zip(top, top.dropFirst()) {
                            let gap = right.frame.minX - left.frame.maxX
                            XCTAssertGreaterThan(gap, 0)
                            for (fraction, expected) in [(CGFloat(0.2), left), (CGFloat(0.8), right)] {
                                let point = rows[0].convert(CGPoint(x: left.frame.maxX + gap * fraction,
                                                                    y: left.frame.midY), to: grid)
                                XCTAssertTrue(grid.hitTest(point, with: nil) === expected)
                            }
                        }
                        let delete = try XCTUnwrap(bottom.last)
                        let besideDelete = rows[2].convert(CGPoint(x: delete.frame.minX - 1, y: delete.frame.midY), to: grid)
                        XCTAssertFalse(grid.hitTest(besideDelete, with: nil) === delete)
                        XCTAssertEqual((top[1].frame.midX + top[2].frame.midX) / 2, bottom[1].frame.midX, accuracy: 1)
                        XCTAssertEqual(bottom[7].frame.midX - bottom[6].frame.midX, pitch, accuracy: 1)
                        XCTAssertEqual((bottom[7] as? GlassKey)?.title(for: .normal), "’")
                        XCTAssertEqual(rows.map { row in row.arrangedSubviews.compactMap { ($0 as? GlassKey)?.accessibilityLabel }.filter { $0.count == 1 }.joined() }, ["azertyuiop", "qsdfghjklm", "wxcvbn’"])
                    }
                    if page == 5 { XCTAssertTrue(visible.contains { $0.accessibilityLabel == "😊" }) }
                    if (1 ... 3).contains(page) {
                        let question = try XCTUnwrap(visible.first { $0.accessibilityLabel == "?" })
                        XCTAssertEqual(question.convert(question.bounds, to: view).midX, view.bounds.midX, accuracy: 1)
                    }
                    try tap(action)
                }
            }
        }
        let a = try XCTUnwrap(keys(view).first { $0.accessibilityLabel == "a" })
        let ink = try XCTUnwrap(a.titleColor(for: .normal))
        XCTAssertNotEqual(ink.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)),
                          ink.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark)))
    }

}

extension KeyboardStartupTests {
    @MainActor
    func testIdleLetterGridSurvivesSwitchWithoutKeepingShiftOrNumbers() throws {
        let controller = KeyboardViewController()
        controller.loadViewIfNeeded()
        func key(_ label: String) throws -> GlassKey {
            func find(_ view: UIView) -> GlassKey? {
                if let key = view as? GlassKey, key.accessibilityLabel == label { return key }
                for child in view.subviews {
                    if let result = find(child) { return result }
                }
                return nil
            }
            return try XCTUnwrap(find(controller.view))
        }
        let first = try key("a")
        try key("Majuscule").sendActions(for: .touchUpInside)
        XCTAssertEqual(first.title(for: .normal), "A")
        // Changing the host document can reset typing without a disappearance.
        controller.stopTypingEffects()
        XCTAssertEqual(first.title(for: .normal), "a")
        XCTAssertEqual(first.accessibilityLabel, "a")
        try key("Majuscule").sendActions(for: .touchUpInside)
        XCTAssertEqual(first.title(for: .normal), "A")
        controller.viewWillDisappear(false)
        controller.viewWillAppear(false)
        XCTAssertTrue(try key("a") === first)
        XCTAssertEqual(first.title(for: .normal), "a")
        try key("123").sendActions(for: .touchUpInside)
        let digit = try key("1")
        controller.viewWillDisappear(false)
        XCTAssertFalse(digit.isDescendant(of: controller.view))
        controller.viewWillAppear(false)
        XCTAssertEqual(try key("a").title(for: .normal), "a")
    }

    @MainActor
    func testContextCannotCollapseKeyboard() throws {
        let controller = KeyboardViewController()
        controller.loadViewIfNeeded()
        let view = controller.view!
        XCTAssertNil(find("NuanceReviewPanel", view))
        XCTAssertNil(find("NuanceProposal", view))
        var firstPanel: UIView?
        for size in [CGSize(width: 393, height: 260), CGSize(width: 440, height: 302), CGSize(width: 844, height: 180)] {
            view.frame = CGRect(origin: .zero, size: size)
            view.layoutIfNeeded()
            let grid = try XCTUnwrap(find("NuanceKeyGrid", view))
            let initial = grid.bounds.height
            let open = try XCTUnwrap(find("NuanceHistory", view) as? UIButton)
            XCTAssertEqual(open.accessibilityLabel, "Contexte")
            open.sendActions(for: .touchUpInside)
            view.layoutIfNeeded()
            let panel = try XCTUnwrap(find("NuanceReviewPanel", view))
            if let firstPanel { XCTAssertTrue(firstPanel === panel) }
            firstPanel = panel
            XCTAssertNotNil(find("NuanceContextPanel", panel))
            XCTAssertNotNil(find("Annuler", panel))
            XCTAssertNotNil(find("Coller une capture", panel))
            XCTAssertNotNil(find("Coller le texte", panel))
            XCTAssertNil(find("+ Reçu", panel))
            let apply = try XCTUnwrap(find("NuanceApplyContext", panel) as? UIButton)
            XCTAssertEqual(apply.accessibilityLabel, "Appliquer le contexte")
            XCTAssertFalse(apply.isEnabled)
            XCTAssertTrue(grid.isHidden)
            XCTAssertFalse(grid.subviews.isEmpty)
            XCTAssertGreaterThan(panel.bounds.height, 90)
            XCTAssertEqual(panel.bounds.height, initial, accuracy: 1)
            let close = try XCTUnwrap(find("Clavier", view) as? UIButton)
            XCTAssertFalse(close.isHidden)
            close.sendActions(for: .touchUpInside)
            view.layoutIfNeeded()
            XCTAssertFalse(grid.isHidden)
            XCTAssertTrue(close.isHidden)
            XCTAssertNil(find("NuanceContextPanel", view))
        }
    }
}
