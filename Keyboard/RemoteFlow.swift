import UIKit

/// Manual re-read with preview. Also validates a previously reviewed automatic proposal.
@MainActor
final class RemoteFlow {
    private var surface: UIView?
    private var request: Task<Void, Never>?
    private var requestID = UUID()
    private var accepted: (input: MacInput, text: String, revision: UUID)?
    private var automatic: (draft: AutomaticDraft, text: String)?
    private var received = ""
    private weak var panel: ReviewPanel?
    private var isCurrent: (() -> Bool)?
    private var done: ((RemoteDecision) -> Void)?
    private var back: (() -> Void)?
    var busy: Bool { surface != nil }

    func reset() {
        requestID = UUID()
        request?.cancel()
        request = nil
        surface?.removeFromSuperview()
        surface = nil
        panel?.scroll.isHidden = false
        panel = nil
        accepted = nil
        automatic = nil
        received = ""
        isCurrent = nil
        done = nil
        back = nil
    }

    func offer(_ turns: [Turn]) {
        // Never send free-form notes, screenshots, the earlier thread or an unverified speaker.
        received = turns.last?.speaker == .other ? turns.last?.text ?? "" : ""
    }

    func accept(_ draft: AutomaticDraft, _ text: String) {
        automatic = (draft, text)
    }

    func permitsCopy(_ text: String, original: DraftSnapshot) -> Bool {
        guard let automatic else { return permits(text, original: original, access: true) }
        return !busy && automatic.draft.grant == PersonalKey.automaticRevision
            && automatic.text.utf8.elementsEqual(text.utf8) && automatic.draft.original == original
            && RemoteDecision.allows(text, for: automatic.draft.input)
    }

    func permits(_ text: String, original: DraftSnapshot, access: Bool) -> Bool {
        if let automatic {
            return access && !busy && automatic.text.utf8.elementsEqual(text.utf8)
                && automatic.draft.canApply(text, to: original, authorization: PersonalKey.automaticRevision)
        }
        guard let accepted else { return !busy }
        return access && !busy && PersonalKey.revision == accepted.revision && accepted.text.utf8.elementsEqual(text.utf8)
            && accepted.input.draft.utf8.elementsEqual(original.draft.utf8)
            && RemoteDecision.allows(text, for: accepted.input)
    }

    func open(in panel: ReviewPanel, access: Bool, original: DraftSnapshot,
              options: ReviewContext, isCurrent: @escaping () -> Bool,
              back: @escaping () -> Void, done: @escaping (RemoteDecision) -> Void) {
        guard PersonalKey.enabled, !busy else { return }
        self.panel = panel
        self.isCurrent = isCurrent
        self.back = back
        self.done = done
        guard access else {
            notice("Pour OpenAI, active l’accès complet pour ce clavier dans Réglages → Général → Clavier → Claviers. La frappe et la relecture locale fonctionnent sans lui.")
            return
        }
        guard let revision = PersonalKey.revision else {
            notice("Dans l’app Nuance, ouvre « OpenAI et confidentialité » et enregistre ta clé personnelle. Ton texte reste ici.")
            return
        }
        let input = MacInput(original.draft, received: received, options: options)
        let preview = RemotePreview(draft: input.draft, received: received,
                                    relation: input.relation, intention: input.intention,
                                    onConfirm: { [weak self] reply in
                                        self?.confirm(MacInput(input.draft, received: reply, options: options), revision: revision)
                                    }, onCancel: back)
        show(preview)
    }

    private func show(_ view: UIView) {
        guard let scroll = panel?.scroll, let parent = scroll.superview else { return }
        surface?.removeFromSuperview()
        surface = view
        scroll.isHidden = true
        parent.addSubview(view)
        view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            view.topAnchor.constraint(equalTo: parent.topAnchor),
            view.bottomAnchor.constraint(equalTo: parent.bottomAnchor),
            view.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: parent.trailingAnchor)
        ])
        UIAccessibility.post(notification: .screenChanged, argument: nil)
    }

    private func notice(_ message: String) {
        let layout = UIStackView()
        layout.axis = .vertical
        layout.spacing = 6
        let label = UILabel()
        label.numberOfLines = 0
        label.textAlignment = .center
        label.font = .preferredFont(forTextStyle: .subheadline)
        label.text = message
        layout.addArrangedSubview(label)
        func button(_ text: String, _ action: @escaping () -> Void) {
            let control = UIButton(type: .system)
            control.setTitle(text, for: .normal)
            control.addAction(UIAction { _ in action() }, for: .touchUpInside)
            control.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
            layout.addArrangedSubview(control)
        }
        button(request == nil ? "Retour au clavier" : "Annuler") { [weak self] in self?.back?() }
        let view = UIScrollView()
        view.addSubview(layout)
        layout.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            layout.topAnchor.constraint(equalTo: view.contentLayoutGuide.topAnchor, constant: 14),
            layout.bottomAnchor.constraint(equalTo: view.contentLayoutGuide.bottomAnchor, constant: -8),
            layout.leftAnchor.constraint(equalTo: view.contentLayoutGuide.leftAnchor, constant: 16),
            layout.rightAnchor.constraint(equalTo: view.contentLayoutGuide.rightAnchor, constant: -16),
            layout.widthAnchor.constraint(equalTo: view.frameLayoutGuide.widthAnchor, constant: -32)
        ])
        show(view)
    }

    private func confirm(_ input: MacInput, revision: UUID) {
        guard request == nil, input.allowed, input.received.isEmpty || received.utf8.elementsEqual(input.received.utf8),
              isCurrent?() == true, PersonalKey.revision == revision else { back?(); return }
        received = ""
        let current = requestID
        let valid: @MainActor () -> Bool = { [weak self] in
            self?.requestID == current && self?.isCurrent?() == true
        }
        request = Task { [weak self] in
            do {
                let reply = try await PersonalKey.request(input, revision: revision, current: valid)
                guard let self, requestID == current else { return }
                guard valid(), !Task.isCancelled, PersonalKey.revision == revision else { back?(); return }
                request = nil
                let decision = RemoteDecision.checked(reply, input: input)
                if !decision.text.isEmpty { accepted = (input, decision.text, revision) }
                surface?.removeFromSuperview()
                surface = nil
                panel?.scroll.isHidden = false
                done?(decision)
            } catch {
                guard let self, requestID == current else { return }
                request = nil
                guard valid(), !(error is CancellationError) else { back?(); return }
                notice((error as? OpenAIError ?? .unavailable).message)
            }
        }
        notice("Relecture par OpenAI…")
    }
}
