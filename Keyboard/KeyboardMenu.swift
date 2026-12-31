import UIKit

@MainActor
enum KeyboardMenu {
    static func make(in owner: KeyboardViewController) -> UIMenu {
        let languageActions = [("auto", "Automatique"), ("fr_FR", "Français"), ("en_US", "English")].map { code, title in
            UIAction(title: title, state: owner.languageChoice == code ? .on : .off) { [weak owner] _ in
                UserDefaults.standard.set(code, forKey: "spelling")
                owner?.refreshCue()
            }
        }
        return UIMenu(children: macOptions(owner) + [
            UIAction(title: "Tester l’IA du clavier", image: UIImage(systemName: "brain")) { [weak owner] _ in owner?.testModel() },
            UIMenu(title: "Langue des corrections", children: languageActions),
            UIAction(title: "Vibration sur Pause", state: owner.vibrations ? .on : .off) { [weak owner] _ in
                guard let owner else { return }
                UserDefaults.standard.set(owner.vibrations, forKey: "muteImpact")
            },
            UIAction(title: "Aperçu des lettres", state: UserDefaults.standard.bool(forKey: "hideLetters") ? .off : .on) { [weak owner] _ in
                let defaults = UserDefaults.standard
                defaults.set(!defaults.bool(forKey: "hideLetters"), forKey: "hideLetters")
                owner?.showLetterPreview = !defaults.bool(forKey: "hideLetters")
            },
            UIAction(title: "Expiration des choix après 24 h", state: ContextPreferences.expires ? .on : .off) { _ in
                ContextPreferences.expires.toggle()
            },
            UIAction(title: "Oublier les choix de ce clavier", attributes: .destructive) { [weak owner] _ in
                ContextPreferences.forget()
                owner?.refreshMenuContext()
            },
            UIAction(title: "Accès complet · " + (owner.attached ? (owner.hasFullAccess ? "actif" : "inactif") : "à vérifier"), attributes: .disabled) { _ in },
            UIAction(title: "IA locale · " + NuanceEngine.availability, attributes: .disabled) { _ in }
        ])
    }

    static func macOptions(_ owner: KeyboardViewController) -> [UIMenuElement] {
        guard MacAccess.enabled else { return [] }
        var list = [UIAction(title: "Associer mon Mac", image: UIImage(systemName: "laptopcomputer")) { [weak owner] _ in
            owner?.openMac(setup: true)
        }]
        if MacAccess.read() != nil {
            list.append(UIAction(title: "Oublier mon Mac", attributes: .destructive) { [weak owner] _ in
                MacAccess.forget()
                owner?.forgetRelay()
            })
        }
        return list
    }
}
