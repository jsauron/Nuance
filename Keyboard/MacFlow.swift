import UIKit

/// Voluntary second opinion. Only this card can create a connection, never the typing strip.
@MainActor
final class MacFlow {
    private var surface: UIView?
    private var wire: MacWire?
    private var requestID = UUID()
    private var accepted: (input: MacInput, text: String)?
    private var received = ""
    private weak var panel: ReviewPanel?
    private var isCurrent: (() -> Bool)?
    private var done: ((RemoteDecision) -> Void)?
    private var back: (() -> Void)?
    var busy: Bool { surface != nil }

    func reset() {
        requestID = UUID()
        wire?.cancel()
        wire = nil
        surface?.removeFromSuperview()
        surface = nil
        panel?.scroll.isHidden = false
        panel = nil
        accepted = nil
        received = ""
        isCurrent = nil
        done = nil
        back = nil
    }

    func offer(_ turns: [Turn]) {
        // Never send free-form notes, screenshots, the earlier thread or an unverified speaker.
        received = turns.last?.speaker == .other ? turns.last?.text ?? "" : ""
    }

    func permits(_ text: String, original: DraftSnapshot) -> Bool {
        guard let accepted else { return !busy }
        return !busy && accepted.text.utf8.elementsEqual(text.utf8)
            && accepted.input.draft.utf8.elementsEqual(original.draft.utf8)
            && RemoteDecision.allows(text, for: accepted.input)
    }

    func open(in panel: ReviewPanel, setup: Bool, access: Bool, original: DraftSnapshot,
              options: ReviewContext, isCurrent: @escaping () -> Bool,
              back: @escaping () -> Void, done: @escaping (RemoteDecision) -> Void) {
        guard MacAccess.enabled, !busy else { return }
        self.panel = panel
        self.isCurrent = isCurrent
        self.back = back
        self.done = done
        guard access else {
            notice("Pour OpenAI, active l’accès complet pour ce clavier dans Réglages → Général → Clavier → Claviers. La frappe et la relecture locale fonctionnent sans lui.")
            return
        }
        guard !setup, let pair = MacAccess.read() else {
            pairMac()
            return
        }
        let input = MacInput(original.draft, received: received, options: options)
        let preview = RemotePreview(draft: input.draft, received: received,
                                    relation: input.relation, intention: input.intention,
                                    onConfirm: { [weak self] reply in
                                        self?.confirm(MacInput(input.draft, received: reply, options: options), pair: pair)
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

    private func notice(_ message: String, primary: String? = nil, perform: (() -> Void)? = nil) {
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
        if let primary, let perform { button(primary, perform) }
        button(wire == nil ? "Retour au clavier" : "Annuler") { [weak self] in self?.back?() }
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

    private func pairMac() {
        notice("Sur ton Mac, ouvre Nuance.command et copie le code temporaire. Vérifie que les deux appareils sont sur le même Wi-Fi.",
               primary: "Coller le code du Mac") { [weak self] in
            guard let self, self.isCurrent?() == true else { return }
            guard let code = UIPasteboard.general.string, let pair = MacPair(code) else {
                self.notice("Code absent ou expiré. Vérifie le presse-papiers universel et recopie le code depuis ton Mac.")
                return
            }
            self.notice("Compare les huit caractères avec la fenêtre Nuance sur ton Mac. Associe le Mac uniquement s’ils correspondent.",
                        primary: "Associer · " + pair.label) { [weak self] in
                guard let self, self.isCurrent?() == true else { return }
                self.notice(MacAccess.save(code) ? "Mac associé. Touche Nuance, puis OpenAI pour relire un passage."
                    : "Association impossible. Recopie un nouveau code.")
            }
        }
    }

    private func confirm(_ input: MacInput, pair: MacPair) {
        guard wire == nil, input.allowed, received.utf8.elementsEqual(input.received.utf8) || input.received.isEmpty,
              isCurrent?() == true, MacAccess.read() == pair else { back?(); return }
        received = ""
        let client = MacWire(pair: pair)
        let current = requestID
        wire = client
        notice("Relecture OpenAI via ton Mac…")
        let valid = { [weak self] in self?.requestID == current && self?.isCurrent?() == true }
        client.start(pair: pair, input: input, valid: valid) { [weak self] reply in
            guard let self, self.requestID == current else { return }
            guard valid(), MacAccess.read() == pair else { self.back?(); return }
            self.wire = nil
            guard let reply, reply.error == nil else {
                self.notice(Self.reason(reply?.error))
                return
            }
            let decision = RemoteDecision.checked(reply, input: input)
            if !decision.text.isEmpty { self.accepted = (input, decision.text) }
            self.surface?.removeFromSuperview()
            self.surface = nil
            self.panel?.scroll.isHidden = false
            self.done?(decision)
        }
    }

    private static func reason(_ error: String?) -> String {
        switch error {
        case "model": return "OpenAI indisponible. Tu peux continuer avec la relecture locale."
        case "limit": return "Limite du relais atteinte ou demande en cours. Reviens à la relecture locale."
        case "invalid": return "Le Mac a bloqué la demande. Vérifie le contenu de l’aperçu."
        default: return "Mac inaccessible. Vérifie le Wi-Fi, le réseau local dans Nuance et la fenêtre du Mac. Aucun nouvel essai automatique."
        }
    }
}
