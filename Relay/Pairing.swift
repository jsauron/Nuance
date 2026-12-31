import AppKit

/// Invoked by the Mac launcher only. The ticket enters through a private pipe.
@MainActor
private final class Pairing {
    private let ticket: String
    private let expiry: Date
    private let fingerprint: String
    private var copied: (revision: Int, until: Date)?

    init?() {
        guard let line = readLine(), line.utf8.count < 256 else { return nil }
        let fields = line.split(separator: ":", omittingEmptySubsequences: false)
        guard fields.count == 5, fields[0] == "nuance-mac",
              let timestamp = Int(fields[2]), fields[3].count == 64,
              fields[3].allSatisfy(\.isHexDigit), fields[4].count == 64 else { return nil }
        ticket = line
        expiry = Date(timeIntervalSince1970: TimeInterval(timestamp))
        fingerprint = fields[3].prefix(8).uppercased()
    }

    private func clearCopy() {
        guard let copied else { return }
        let clipboard = NSPasteboard.general
        if clipboard.changeCount == copied.revision { clipboard.clearContents() }
        self.copied = nil
    }

    private func copy() {
        let clipboard = NSPasteboard.general
        clipboard.clearContents()
        if clipboard.setString(ticket, forType: .string) {
            copied = (clipboard.changeCount, Date().addingTimeInterval(90))
        }
    }

    func show() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.activate(ignoringOtherApps: true)
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if let copied = self.copied, Date() >= copied.until { self.clearCopy() }
                if Date() >= self.expiry { NSApplication.shared.abortModal() }
            }
        }
        RunLoop.main.add(timer, forMode: .modalPanel)
        defer {
            timer.invalidate()
            clearCopy()
        }
        while Date() < expiry {
            let alert = NSAlert()
            alert.messageText = "Nuance · " + fingerprint
            alert.informativeText = """
            Laisse cette fenêtre ouverte. Le code est valable 4 h sur le même Wi-Fi, jusqu’à \(expiry.formatted(date: .omitted, time: .shortened)).

            Copie le code via le presse-papiers universel. Sur ton iPhone, ouvre ⚙︎ → Associer mon Mac dans le clavier Nuance. Vérifie l’empreinte ci-dessus.

            Ne colle jamais ce code dans un message. La copie sur ce Mac est effacée après 90 s si elle n’a pas changé.
            """
            alert.addButton(withTitle: copied == nil ? "Copier le code" : "Copier à nouveau")
            alert.addButton(withTitle: "Arrêter le relais")
            alert.window.sharingType = .none
            guard alert.runModal() == .alertFirstButtonReturn, Date() < expiry else { break }
            copy()
        }
    }
}

MainActor.assumeIsolated {
    guard let pairing = Pairing() else { exit(1) }
    pairing.show()
}
