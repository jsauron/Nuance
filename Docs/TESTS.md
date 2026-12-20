# Device acceptance checklist
- [ ] xcodegen generate; xcodebuild build for iOS Simulator. Run tests.
- [ ] real iPhone install; all basic keyboard keys, switch to native keyboard, accented letters, numbers, emoji via native keyboard.
- [ ] no Full Access: offline typing + rules; no automatic clipboard reads.
- [ ] Notes, Messages, WhatsApp: keyboard appears and input context matches actual draft (including long text, multi-line, cursor middle, selected text).
- [ ] Select a short fragment, analyze, change selection, verify apply disabled; same selection, explicit tap, verify only selected text changed. Verify cursor behavior and Unicode.
- [ ] Context: copy message, import with speaker marker, 3 per speaker maximum; mixed labeled block parsed with ordering; clear context, keyboard dismissal clears; switch threads while keyboard open -> manually clear; assess safer lifecycle using textDocumentProxy.documentIdentifier where available. Do not infer sender.
- [ ] Apple model unavailable / disabled / airplane mode / memory pressure: fallback explicit, no crash, no fabricated model rewrite.
- [ ] Model output: no automatic send, no coercive or manipulative advice, no fabricated context; examples of healthy vulnerability, boundaries, work status, and impulsive message.
- [ ] No text persisted, no network traffic, no logging of message content. Check device privacy prompts.

## Clavier en verre fumé · à vérifier sur iPhone

- [ ] Contrôler le contraste, le relief et la taille des lettres en portrait et paysage, avec les apparences claire et sombre.
- [ ] Vérifier les trois rangées AZERTY, la majuscule, l’effacement, la barre d’espace et le retour dans Notes. Sous 123, tester ponctuation, accents et suppression. Maintenir le globe pour changer de clavier.
- [ ] Écrire « Tu m’en veux ? ». Vérifier le texte orange et deux pulsations au premier signal, puis la disparition du signal après effacement. Avec Réduire les animations, vérifier le texte sans pulsation.
- [ ] Faire défiler les conseils, revenir au clavier et contrôler le panneau Contexte. Aucun texte précédent au changement de champ.

## Accueil et installation

- [ ] Vérifier les trois exemples, la carte de conseil, le contexte fictif et le retour au clavier. Changer d’exemple doit réinitialiser la carte et le contexte.
- [ ] Ouvrir les réglages depuis le guide. Vérifier le parcours de repli manuel sur un iPhone où Nuance n’est pas encore activé.
- [ ] Au retour, toucher Essayer le clavier. Basculer avec le globe, taper une phrase fictive, fermer et rouvrir l’essai pour vérifier l’effacement.
- [ ] Vérifier les grandes tailles de texte et VoiceOver, les commandes en bas de l’écran et la fermeture des panneaux.
