import UIKit
import XCTest

final class ReviewPanelTests: XCTestCase {
    private let draft = "Tu m’en veux ? Promis ?"
    private let first = "M’en veux-tu ?"

    @MainActor
    func testLocalRewritesSurvivePanelValidationButStillRequireAnUnchangedSelection() {
        for draft in ["J’aimerais te revoir vendredi. Je pense à toi chaque jour.", "Tu es ignoble. Ça m’a fait mal."] {
            let panel = ReviewPanel()
            let advice = NuanceEngine.fallback(draft)
            let proposal = panel.display(advice, alternative: nil, draft: draft, options: .init(), passage: nil)
            XCTAssertFalse(proposal.isEmpty)
            XCTAssertEqual(proposal, advice.rewrite)
            XCTAssertFalse(panel.proposal.isHidden)
            XCTAssertFalse(panel.proposal.isEnabled)
            let selection = DraftSnapshot(document: UUID(), selected: draft, before: "", after: "")
            let edited = DraftSnapshot(document: selection.document, selected: draft + "…", before: "", after: "")
            XCTAssertFalse(selection.canReplace(edited, with: proposal))
            XCTAssertTrue(selection.canReplace(selection, with: proposal))
            panel.enableReplacement()
            XCTAssertTrue(panel.proposal.isEnabled)
            XCTAssertEqual(panel.proposal.accessibilityLabel, proposal)
        }
    }

    @MainActor
    func testStatusDoesNotLookLikeSuccessfulReplacementWhileWaitingForHost() throws {
        let logo = NuanceButton()
        let badge = try XCTUnwrap(find("NuanceSignalBadge", in: logo))
        logo.markForReview(.neutral, showsBadge: false)
        XCTAssertTrue(badge.isHidden)
        logo.markForReview(.neutral)
        XCTAssertFalse(badge.isHidden)
        logo.setTitle("Retour au clavier", for: .normal)
        logo.markForReview(.neutral)
        XCTAssertTrue(badge.isHidden)
    }

    @MainActor
    func testCompletionAfterLocalSignalKeepsCaptionAndTouchTarget() throws {
        let strip = KeyboardStrip()
        strip.frame = CGRect(x: 0, y: 0, width: 310, height: 46)
        strip.layoutIfNeeded()
        let typed = "Tu abuses vraiment"
        let (signal, _) = ReadingCue.local(typed)
        XCTAssertEqual(signal, .pause)
        strip.showSignal(signal)
        let word = UIButton(type: .system)
        word.setTitle("Demain", for: .normal)
        word.titleLabel?.font = .systemFont(ofSize: 18)
        strip.showWords([word])
        strip.layoutIfNeeded()
        let caption = try XCTUnwrap(find("NuanceSignalCaption", in: strip) as? UILabel)
        XCTAssertFalse(caption.isHidden)
        XCTAssertEqual(caption.text, "Pause")
        XCTAssertFalse(caption.isUserInteractionEnabled)
        for mode in [UIUserInterfaceStyle.dark, .light] {
            let traits = UITraitCollection(userInterfaceStyle: mode)
            strip.applyPalette(traits)
            XCTAssertEqual(caption.textColor, signal.ink.resolvedColor(with: traits))
        }
        let title = try XCTUnwrap(word.titleLabel)
        XCTAssertGreaterThanOrEqual(title.convert(title.bounds, to: strip).minY, caption.convert(caption.bounds, to: strip).maxY)
        XCTAssertGreaterThanOrEqual(word.bounds.height, 44)
        strip.showSignal(.neutral)
        XCTAssertTrue(caption.isHidden)
        XCTAssertTrue(title.transform.isIdentity)
        XCTAssertEqual(word.contentVerticalAlignment, .center)
    }

    private func sample(_ rewrite: String, counsel: String = "Une seule question suffit. La seconde insiste.",
                        action: Advice.Action = .review, origin: Advice.Origin = .apple) -> Advice {
        Advice(exposure: "Indéterminée", signal: "Promis ?", explanation: counsel, rewrite: rewrite, action: action, origin: origin)
    }

    @MainActor
    private func find(_ name: String, in view: UIView) -> UIView? {
        if view.accessibilityIdentifier == name { return view }
        for child in view.subviews {
            if let match = find(name, in: child) { return match }
        }
        return nil
    }

    @MainActor
    func testLocalAdviceAndSelectionAreAccessibleWithoutReplacing() throws {
        let panel = ReviewPanel()
        let options = ReviewContext(relationship: .friend, intention: .reserve)
        let local = NuanceEngine.fallback(draft, details: options)
        let result = panel.display(local, alternative: nil, draft: draft, options: options, passage: "Promis ?")
        XCTAssertEqual(result, "Tu m’en veux ?")
        XCTAssertEqual(panel.proposal.accessibilityIdentifier, "NuanceProposal")
        XCTAssertEqual(panel.proposal.accessibilityLabel, result)
        XCTAssertFalse(panel.proposal.isHidden)
        XCTAssertFalse(panel.proposal.isEnabled)
        let source = try XCTUnwrap(find("NuanceReviewSource", in: panel.scroll) as? UILabel)
        XCTAssertEqual(source.text, "Règles locales · sans IA")
        let hint = try XCTUnwrap(find("NuanceSelectionHint", in: panel.scroll) as? UILabel)
        panel.requireSelection(ambiguous: false)
        XCTAssertFalse(hint.isHidden)
        XCTAssertEqual(hint.text, "Sélectionne le passage à remplacer.")
        XCTAssertFalse(panel.proposal.isEnabled)
        XCTAssertNil(panel.proposal.accessibilityHint)
        panel.requireSelection(ambiguous: false, partial: true)
        XCTAssertEqual(hint.text, "Sélectionne tout le passage relu.")
        XCTAssertFalse(panel.proposal.isEnabled)
        panel.requireSelection(ambiguous: true)
        XCTAssertEqual(hint.text, "Sélectionne un extrait plus court puis touche Nuance.")
        XCTAssertFalse(panel.proposal.isEnabled)
        panel.enableReplacement()
        XCTAssertTrue(hint.isHidden)
        XCTAssertTrue(panel.proposal.isEnabled)
        XCTAssertEqual(panel.proposal.accessibilityHint, "Remplacer la sélection par cette phrase")
    }

    @MainActor
    func testNoActionForPunctuationOrAnExplicitKeepDecision() throws {
        let panel = ReviewPanel()
        for advice in [sample("tu m’en veux ? promis !"), sample(first, counsel: "Garde tes mots.", action: .keep)] {
            let result = panel.display(advice, alternative: NuanceEngine.fallback(draft),
                                       draft: draft, options: .init(), passage: nil)
            XCTAssertTrue(result.isEmpty)
            XCTAssertTrue(panel.proposal.isHidden)
            XCTAssertFalse(panel.proposal.isEnabled)
            XCTAssertFalse(panel.detail.text?.isEmpty ?? true)
            XCTAssertTrue(try XCTUnwrap(find("NuanceVariant", in: panel.scroll)).isHidden)
        }
    }

    @MainActor
    func testUndoTitleTracksExactReselectionAndExpiry() throws {
        let strip = KeyboardStrip()
        let id = UUID()
        let selection = DraftSnapshot(document: id, selected: draft, before: "🍊", after: " !")
        let echo = DraftSnapshot(document: id, selected: nil, before: "🍊" + first, after: " !")
        let active = DraftSnapshot(document: id, selected: first, before: "🍊", after: " !")
        let state = try XCTUnwrap(SelectionUndo(selection: selection, insertion: first, confirmed: echo, now: 0))
        strip.showUndo()
        XCTAssertTrue(strip.refreshUndo(state, current: echo, now: 1))
        XCTAssertEqual(strip.undo.currentTitle, "✓ Remplacé · Annuler")
        XCTAssertTrue(strip.refreshUndo(state, current: active, now: 2))
        XCTAssertEqual(strip.undo.currentTitle, "Annuler le remplacement")
        XCTAssertTrue(strip.refreshUndo(state, current: echo, now: 3))
        XCTAssertEqual(strip.undo.currentTitle, "Resélectionne la phrase")
        XCTAssertFalse(strip.refreshUndo(state, current: active, now: 10))
    }

    @MainActor
    func testPreviewChecksTheDraftAndNeverAppliesEitherVersion() throws {
        let panel = ReviewPanel()
        let local = NuanceEngine.fallback(draft)
        let result = panel.display(sample(first), alternative: local, draft: draft, options: .init(), passage: nil)
        XCTAssertEqual(result, first)
        panel.enableReplacement()
        let variant = try XCTUnwrap(find("NuanceVariant", in: panel.scroll) as? UIButton)
        let source = try XCTUnwrap(find("NuanceReviewSource", in: panel.scroll) as? UILabel)
        XCTAssertFalse(variant.isHidden)
        XCTAssertEqual(variant.currentTitle, "Version locale")
        var insertions = 0
        panel.proposal.addAction(UIAction { _ in insertions += 1 }, for: .touchUpInside)
        panel.onPreview = { _ in false }
        variant.sendActions(for: .touchUpInside)
        XCTAssertEqual(panel.proposal.accessibilityLabel, first)
        XCTAssertEqual(source.text, "IA locale · Apple")
        var previews = [String]()
        panel.onPreview = { value in
            previews.append(value)
            return true
        }
        variant.sendActions(for: .touchUpInside)
        XCTAssertEqual(panel.proposal.accessibilityLabel, local.rewrite)
        XCTAssertEqual(source.text, "Conseil IA Apple · Variante locale")
        XCTAssertEqual(variant.currentTitle, "Version Apple")
        variant.sendActions(for: .touchUpInside)
        XCTAssertEqual(panel.proposal.accessibilityLabel, first)
        XCTAssertEqual(source.text, "IA locale · Apple")
        XCTAssertEqual(previews, [local.rewrite, first])
        XCTAssertEqual(insertions, 0)
    }

    @MainActor
    func testConsentDuplicatesAndContextBlockAnAlternative() throws {
        let panel = ReviewPanel()
        let local = NuanceEngine.fallback(draft)
        let cases: [(Advice, ReviewContext)] = [
            (sample("Je refuse ?", origin: local.origin), .init()),
            (sample(first, origin: local.origin), .init()),
            (local, .init(intention: .feeling)),
            (local, .init(situation: "Préparer une sortie."))
        ]
        let variant = try XCTUnwrap(find("NuanceVariant", in: panel.scroll) as? UIButton)
        var previews = 0
        panel.onPreview = { _ in previews += 1; return true }
        for (alternative, options) in cases {
            let result = panel.display(sample(first), alternative: alternative, draft: draft, options: options, passage: nil)
            XCTAssertEqual(result, first)
            XCTAssertTrue(variant.isHidden)
            variant.sendActions(for: .touchUpInside)
            XCTAssertEqual(panel.proposal.accessibilityLabel, first)
        }
        XCTAssertEqual(previews, 0)
    }

    @MainActor
    func testExactPassageIsProgressiveAndClearedWithBothVersions() throws {
        let panel = ReviewPanel()
        let local = NuanceEngine.fallback(draft)
        let note = ReviewContext(situation: "Préparer une sortie.")
        _ = panel.display(local, alternative: nil, draft: draft, options: note, passage: nil)
        XCTAssertTrue(panel.detail.text?.contains("Contexte libre non interprété.") == true)
        _ = panel.display(sample(first), alternative: local, draft: draft, options: .init(), passage: "Promis ?")
        panel.enableReplacement()
        let more = try XCTUnwrap(find("NuanceExplanation", in: panel.scroll) as? UILabel)
        let why = try XCTUnwrap(find("NuanceWhy", in: panel.scroll) as? UIButton)
        let variant = try XCTUnwrap(find("NuanceVariant", in: panel.scroll) as? UIButton)
        XCTAssertEqual(panel.detail.text, "Une seule question suffit.")
        XCTAssertTrue(more.isHidden)
        why.sendActions(for: .touchUpInside)
        XCTAssertFalse(more.isHidden)
        XCTAssertEqual(why.currentTitle, "Moins de détails")
        XCTAssertEqual(more.text, "« Promis ? »\nLa seconde insiste.")
        panel.clear()
        XCTAssertTrue(more.isHidden)
        XCTAssertTrue(more.text?.isEmpty ?? true)
        XCTAssertTrue(panel.detail.text?.isEmpty ?? true)
        XCTAssertTrue(panel.proposal.isHidden)
        XCTAssertFalse(panel.proposal.isEnabled)
        XCTAssertTrue(panel.proposal.accessibilityLabel?.isEmpty ?? true)
        XCTAssertNil(panel.proposal.accessibilityHint)
        panel.onPreview = { _ in XCTFail("Aucune variante après fermeture"); return false }
        variant.sendActions(for: .touchUpInside)
        why.sendActions(for: .touchUpInside)
        XCTAssertTrue(more.isHidden)
    }
}

extension ReviewPanelTests {
    @MainActor
    func testCompactCardShowsActionsAndScrollsAfterTextEnlarges() throws {
        let panel = ReviewPanel()
        let scroll = panel.scroll
        scroll.frame = CGRect(x: 0, y: 0, width: 310, height: 206)
        _ = panel.display(NuanceEngine.fallback(draft), alternative: nil, draft: draft, options: .init(), passage: nil)
        panel.enableReplacement()
        panel.fit(height: 216)
        panel.applyPalette(.init(preferredContentSizeCategory: .large))
        scroll.layoutIfNeeded()
        let footer = panel.context.convert(panel.context.bounds, to: scroll)
        XCTAssertLessThanOrEqual(footer.maxY, scroll.bounds.maxY)
        let normal = panel.detail.font.pointSize
        panel.applyPalette(.init(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge))
        scroll.layoutIfNeeded()
        XCTAssertGreaterThan(panel.detail.font.pointSize, normal)
        let source = try XCTUnwrap(find("NuanceReviewSource", in: scroll))
        let heading = try XCTUnwrap(source.superview)
        let stack = try XCTUnwrap(heading.superview as? UIStackView)
        XCTAssertTrue(stack.arrangedSubviews.last === heading)
        XCTAssertGreaterThan(source.convert(source.bounds, to: scroll).minY, panel.keep.convert(panel.keep.bounds, to: scroll).minY)
        XCTAssertGreaterThan(scroll.contentSize.height, scroll.bounds.height)
        let exit = panel.keep.convert(panel.keep.bounds, to: scroll)
        scroll.scrollRectToVisible(exit, animated: false)
        XCTAssertGreaterThanOrEqual(scroll.bounds.intersection(exit).height, 44)
        XCTAssertTrue(panel.proposal.isEnabled)
        panel.applyPalette(.init(preferredContentSizeCategory: .large))
        scroll.layoutIfNeeded()
        XCTAssertTrue(stack.arrangedSubviews.first === heading)
        XCTAssertLessThan(source.convert(source.bounds, to: scroll).minY, panel.detail.convert(panel.detail.bounds, to: scroll).minY)
        XCTAssertEqual(scroll.contentOffset.y, 0, accuracy: 1)
    }

    @MainActor
    func testReplacementCommandIsPartOfThePhraseOnlyWhenEnabled() throws {
        let panel = ReviewPanel()
        let command = try XCTUnwrap(find("NuanceReplaceCommand", in: panel.proposal) as? UIStackView)
        XCTAssertEqual((command.arrangedSubviews.first as? UILabel)?.text, "Remplacer")
        for width: CGFloat in [320, 393] {
            panel.scroll.frame = CGRect(x: 0, y: 0, width: width, height: 206)
            _ = panel.display(sample(first), alternative: nil, draft: draft, options: .init(), passage: nil)
            panel.requireSelection(ambiguous: false)
            XCTAssertTrue(command.isHidden)
            XCTAssertFalse(panel.proposal.isEnabled)
            XCTAssertEqual(panel.keep.currentTitle, "Garder mes mots")
            panel.requireSelection(ambiguous: false, partial: true)
            let hint = try XCTUnwrap(find("NuanceSelectionHint", in: panel.scroll) as? UILabel)
            XCTAssertEqual(hint.text, "Sélectionne tout le passage relu.")
            XCTAssertTrue(panel.focusTarget === hint)
            XCTAssertFalse(panel.proposal.isEnabled)
            panel.enableReplacement()
            panel.scroll.layoutIfNeeded()
            let action = command.convert(command.bounds, to: panel.proposal)
            XCTAssertFalse(command.isHidden)
            XCTAssertTrue(hint.isHidden)
            XCTAssertTrue(panel.focusTarget === panel.proposal)
            XCTAssertTrue(panel.proposal.hitTest(CGPoint(x: 22, y: 24), with: nil) === panel.proposal)
            XCTAssertGreaterThan(action.width, 44)
            XCTAssertTrue(panel.proposal.bounds.contains(action))
            XCTAssertTrue(panel.proposal.hitTest(CGPoint(x: action.midX, y: action.midY), with: nil) === panel.proposal)
            XCTAssertGreaterThanOrEqual(panel.proposal.bounds.height, 44)
            XCTAssertGreaterThanOrEqual(panel.keep.frame.minY, panel.proposal.frame.maxY)
            XCTAssertGreaterThanOrEqual(panel.keep.bounds.height, 44)
            XCTAssertFalse(panel.context.isHidden)
            panel.clear()
            XCTAssertTrue(command.isHidden)
            XCTAssertTrue(panel.keep.isHidden)
            XCTAssertTrue(panel.proposal.isHidden)
        }
    }

    @MainActor
    func testFirstAndSecondProposalUseTheSameGuard() throws {
        let panel = ReviewPanel()
        let original = "Je voulais juste te dire que si Zoé confirme, je pourrai livrer jeudi."
        let local = NuanceEngine.fallback(original)
        XCTAssertEqual(local.rewrite, "Si Zoé confirme, je pourrai livrer jeudi.")
        let variant = try XCTUnwrap(find("NuanceVariant", in: panel.scroll) as? UIButton)
        for candidate in ["Je livre jeudi.", "Si Zoé confirme, je livrerai vendredi.", "Si Zoé confirme, je pourrai livrer jeudi à midi."] {
            let first = panel.display(sample(candidate), alternative: local, draft: original, options: .init(), passage: nil)
            XCTAssertTrue(first.isEmpty)
            XCTAssertTrue(panel.proposal.isHidden)
            XCTAssertFalse(panel.proposal.isEnabled)
            XCTAssertTrue(variant.isHidden)
            XCTAssertFalse(panel.detail.text?.isEmpty ?? true)
            let other = sample(candidate, origin: local.origin)
            let retained = panel.display(sample(local.rewrite), alternative: other, draft: original, options: .init(), passage: nil)
            XCTAssertEqual(retained, local.rewrite)
            XCTAssertTrue(variant.isHidden)
        }
    }
}
