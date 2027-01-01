import UIKit
import XCTest

final class AutoBannerTests: XCTestCase {
    @MainActor
    func testUnselectedPreviewUsesResolvedKeyboardPalette() throws {
        let strip = KeyboardStrip()
        strip.frame = CGRect(x: 0, y: 0, width: 393, height: 52)
        strip.autoEnabled = true
        strip.showAuto("Avec plaisir.")
        strip.layoutIfNeeded()
        let label = try XCTUnwrap(strip.autoProposal.subviews.compactMap { $0 as? UILabel }
            .first { $0.text == "Avec plaisir." })
        for style in [UIUserInterfaceStyle.dark, .light, .dark] {
            let traits = UITraitCollection(userInterfaceStyle: style)
            strip.applyPalette(traits)
            strip.autoProposal.layoutIfNeeded()
            let opposite = UITraitCollection(userInterfaceStyle: style == .dark ? .light : .dark)
            let color = try XCTUnwrap(label.textColor).resolvedColor(with: opposite)
            XCTAssertEqual(color, GlassKey.accentText.resolvedColor(with: traits))
        }
    }

    @MainActor
    func testDormantModeAndSuspendClearProposal() {
        let strip = KeyboardStrip()
        strip.frame = CGRect(x: 0, y: 0, width: 383, height: 52)
        strip.showAuto("Ça me va.", ready: true)
        XCTAssertTrue(strip.autoPause.isHidden)
        XCTAssertTrue(strip.autoProposal.isHidden)
        XCTAssertTrue(strip.autoNeedsExpansion)
        strip.autoEnabled = true
        strip.layoutIfNeeded()
        strip.status.text = "À relire"
        strip.showAuto("Ça me va.")
        XCTAssertTrue(strip.status.isHidden)
        strip.status.text = "Suggestion"
        strip.showWords([UIButton(type: .system)])
        XCTAssertTrue(strip.status.isHidden)
        XCTAssertTrue(strip.suggestions.isHidden)
        XCTAssertFalse(strip.autoNeedsExpansion)
        XCTAssertFalse(strip.autoCanReplace)
        XCTAssertEqual(strip.autoProposal.accessibilityHint, "Affiche la proposition OpenAI complète")
        strip.showAuto("Ça me va.", ready: true)
        XCTAssertTrue(strip.autoCanReplace)
        XCTAssertFalse(strip.autoNeedsExpansion)
        XCTAssertEqual(strip.autoProposal.accessibilityHint, "Remplace la sélection par cette proposition OpenAI")
        strip.autoPause.addAction(UIAction { [weak strip] _ in strip?.autoEnabled = false }, for: .touchUpInside)
        strip.autoPause.sendActions(for: .touchUpInside)
        XCTAssertTrue(strip.autoPause.isHidden)
        XCTAssertTrue(strip.autoProposal.isHidden)
        XCTAssertFalse(strip.autoCanReplace)
        XCTAssertNil(strip.autoProposal.accessibilityLabel)
        XCTAssertFalse(strip.status.isHidden)
    }

    @MainActor
    func testPredictiveControlsAndPreviewFitWithoutMovingKeys() {
        let strip = KeyboardStrip()
        strip.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
        strip.autoEnabled = true
        for width: CGFloat in [310, 430, 834] {
            strip.frame = CGRect(x: 0, y: 0, width: width, height: 46)
            strip.layoutIfNeeded()
            let word = UIButton(type: .system)
            word.setTitle("Oui", for: .normal)
            strip.showWords([word])
            strip.layoutIfNeeded()
            XCTAssertFalse(strip.suggestions.isHidden)
            XCTAssertGreaterThanOrEqual(word.bounds.width, 44)
            let baseline = strip.autoPause.frame
            XCTAssertGreaterThanOrEqual(baseline.width, 44)
            XCTAssertGreaterThanOrEqual(baseline.height, 44)
            strip.showAuto(String(repeating: "Un exemple. ", count: 30), ready: true)
            strip.layoutIfNeeded()
            XCTAssertEqual(strip.autoPause.frame, baseline)
            XCTAssertGreaterThanOrEqual(strip.autoProposal.bounds.height, 44)
            XCTAssertTrue(strip.autoNeedsExpansion)
            XCTAssertFalse(strip.autoCanReplace)
            XCTAssertEqual(strip.autoProposal.accessibilityHint, "Affiche la proposition OpenAI complète")
            strip.showAuto("Oui.", ready: true)
            XCTAssertFalse(strip.autoNeedsExpansion)
            strip.showAuto(nil)
            XCTAssertTrue(strip.autoProposal.isHidden)
        }
    }

    @MainActor
    func testSwitchingProposalOrReadinessDuringPressRejectsEvenQueuedRelease() {
        let strip = KeyboardStrip()
        strip.frame = CGRect(x: 0, y: 0, width: 383, height: 52)
        strip.autoEnabled = true
        let proposal = strip.autoProposal
        var taps = 0
        proposal.onTap = { taps += 1 }
        strip.showAuto("Oui.", ready: true)
        strip.layoutIfNeeded()
        XCTAssertTrue(strip.autoCanReplace)
        proposal.sendActions(for: .touchDown)
        strip.showAuto("Non.", ready: true)
        strip.showAuto("Oui.", ready: true)
        proposal.sendActions(for: .touchUpInside)
        XCTAssertEqual(taps, 0)
        proposal.sendActions(for: .touchDown)
        strip.showAuto("Oui.", ready: false)
        XCTAssertFalse(strip.autoCanReplace)
        proposal.sendActions(for: .touchUpInside)
        XCTAssertEqual(taps, 0)
        proposal.sendActions(for: .touchDown)
        strip.showAuto("Oui.", ready: false)
        proposal.sendActions(for: .touchUpInside)
        XCTAssertEqual(taps, 1)
        XCTAssertTrue(proposal.accessibilityActivate())
        XCTAssertEqual(taps, 2)
        proposal.sendActions(for: .touchDown)
        strip.autoEnabled = false
        proposal.sendActions(for: .touchUpInside)
        XCTAssertFalse(proposal.accessibilityActivate())
        XCTAssertFalse(strip.autoCanReplace)
        XCTAssertEqual(taps, 2)
    }

    @MainActor
    func testUndoAndPanelTakePrecedence() {
        let strip = KeyboardStrip()
        strip.autoEnabled = true
        strip.showAuto("Exemple")
        strip.mode(panel: true)
        XCTAssertTrue(strip.autoProposal.isHidden)
        strip.mode(panel: false)
        strip.showAuto("Exemple")
        strip.showUndo()
        strip.showAuto("Exemple")
        XCTAssertTrue(strip.autoProposal.isHidden)
        XCTAssertFalse(strip.undo.isHidden)
    }
}
