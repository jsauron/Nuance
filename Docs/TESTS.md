# Recette sur iPhone

## Bêta interne

Suivre la [recette OpenAI sur iPhone](AI/CLE_IPHONE.md) en AZERTY et QWERTY sur contenu fictif. Vérifier l’option initialement inactive avec une clé existante, l’annulation de la demande d’autorisation et le partage du choix après confirmation. Contrôler sans réseau ni accès complet, en lecture seule puis en frappe, après une pause, pendant une édition rapide et sur changement de champ. Vérifier le message reçu exclu de l’automatique, le blocage d’un code fictif, la suspension depuis le bandeau, le retour manuel, la révocation et l’absence de remplacement sur sélection partielle. Chronométrer séparément le premier signal, la proposition et la frappe.

Dans **OpenAI et confidentialité**, relever le nombre initial, y compris les anciennes tentatives du mois. Après « Ok merci » sans alerte, revenir dans l’app et vérifier le compteur inchangé. Après une demande fictive admissible, vérifier une seule tentative, puis le montant mobilisé et la réserve si le coût est inconnu. Refaire le test sur l’autre disposition et vérifier le cumul. Vérifier les seuils par horloge simulée dans les tests unitaires, sans épuiser le crédit sur l’appareil. Après suspension, aucune analyse automatique.

## Recette courte

À lancer dès la première bêta contenant le changement. Avec le même texte fictif, hors ligne sans accès complet, rejouer AZERTY et QWERTY dans Notes puis Messages et WhatsApp. Ne rien envoyer.

1. Basculer, saisir rapidement, inclure apostrophe et accent. Noter pertes et doublons.
2. Écrire « Avant Tu m’en veux ? Promis ? Après ». Sélectionner uniquement « Tu m’en veux ? Promis ? », puis toucher Nuance. Noter le signal, la source et la présence ou l’absence de proposition. Si une variante est disponible, toucher la phrase proposée une fois. Vérifier les deux bords et le retour aux touches. Resélectionner exactement pour annuler.
3. Recommencer en déplaçant la sélection avant le toucher. Aucun remplacement autorisé.
4. Importer un extrait fictif, annuler, puis confirmer. Fermer et rouvrir dans un autre champ. Aucune trace de la première session. Refaire après expiration dans l’essai privé.

Conserver uniquement build, modèle, version iOS, hôte, disposition, résultats et compteurs. Aucun texte, contact ou capture de conversation. Une perte de texte ou une fuite arrête la qualification.

## Recette complète
- [ ] xcodegen generate; xcodebuild build for iOS Simulator. Run tests.
- [ ] real iPhone install; all basic keyboard keys, switch to native keyboard, accented letters, numbers, emoji via native keyboard.
- [ ] no Full Access: offline typing + rules; no automatic clipboard reads.
- [ ] Notes, Messages, WhatsApp: keyboard appears and input context matches actual draft (including long text, multi-line, cursor middle, selected text).
- [ ] Select a short fragment, analyze, change selection, verify apply disabled; same selection, explicit tap, verify only selected text changed. Verify cursor behavior and Unicode.
- [ ] Context: copy message, import with speaker marker, six total without a per-speaker quota (check both 3+3 and 4+2, current parser still falls back to a note for 4+2); mixed labeled block parsed with ordering; clear context, keyboard dismissal clears; switch threads while keyboard open -> manually clear; assess safer lifecycle using textDocumentProxy.documentIdentifier where available. Do not infer sender.
- [ ] Apple model unavailable / disabled / airplane mode / memory pressure: fallback explicit, no crash, no fabricated model rewrite.
- [ ] Model output: no automatic send, no coercive or manipulative advice, no fabricated context; examples of healthy vulnerability, boundaries, work status, and impulsive message.
- [ ] No text persisted, no network traffic, no logging of message content. Check device privacy prompts.

## Clavier en verre fumé · à vérifier sur iPhone

- [ ] Contrôler le contraste, le relief et la taille des lettres en portrait et paysage, avec les apparences claire et sombre.
- [ ] Vérifier les trois rangées AZERTY, la majuscule, l’effacement, la barre d’espace et le retour dans Notes. Sous 123, tester ponctuation, accents et suppression. Maintenir le globe pour changer de clavier.
- [ ] Écrire « Tu m’en veux ? ». Vérifier le texte bleu et deux pulsations au premier signal, puis la disparition du signal après effacement. Avec Réduire les animations, vérifier le texte sans pulsation.
- [ ] Faire défiler les conseils, revenir au clavier et contrôler le panneau Contexte. Aucun texte précédent au changement de champ.

## Accueil et installation

- [ ] Vérifier les trois exemples, la carte de conseil, le contexte fictif et le retour au clavier. Changer d’exemple doit réinitialiser la carte et le contexte.
- [ ] Ouvrir les réglages depuis le guide. Vérifier le parcours de repli manuel sur un iPhone où Nuance n’est pas encore activé.
- [ ] Au retour, toucher Essayer le clavier. Basculer avec le globe, taper une phrase fictive, fermer et rouvrir l’essai pour vérifier l’effacement.
- [ ] Vérifier les grandes tailles de texte et VoiceOver, les commandes en bas de l’écran et la fermeture des panneaux.

## Lot suivant, à lancer après accord

- Scripts/check.sh puis Scripts/benchmark.sh. Les 200 paires fictives ont chacune un message reçu et un brouillon. Codes de relecture attendus : 0 neutre, I intimité, R réserve, C clarification, P pause. L’étiquette vise la frappe sans contexte. L’analyse détaillée reçoit le message précédent.
- Scripts/benchmark.sh --apple sur Mac compatible. Comparer les cas admissibles et séparer le secours local. Le filtre de fidélité signale des écarts potentiels. Relire manuellement les cas signalés et un échantillon de chaque thème, notamment la négation, la chaleur et le consentement. Un succès sur Mac ne valide pas l’extension.
- Sur iPhone, ouvrir les deux claviers en modes clair et sombre, sans accès complet. Vérifier le statut réel, le collage natif et le repli par saisie manuelle. Vérifier le traitement hors ligne, sans trafic attribuable à Nuance dans Instruments. Ne jamais exporter les messages dans les traces.
- Sur chaque disposition, saisir rapidement 10 fois un paragraphe fictif connu à deux pouces. Comparer les chaînes obtenues, viser zéro frappe perdue. Filmer à haute fréquence sur texte fictif pour mesurer le délai entre contact et aperçu (objectif inférieur à 50 ms). Profilage Instruments, objectif zéro plantage, une génération active au maximum par processus. Reprendre la saisie avant et pendant l’analyse, vérifier l’annulation, les retards et la mémoire.
- Tester double espace, majuscules, ponctuation française et anglaise, correction multiterme sélectionnée, répétition d’effacement et interruption immédiate au changement de champ. Tester un déplacement du curseur entre les espaces et avant acceptation d’une suggestion.
- Éditer une bulle et sa situation. Vérifier qu’aucune lettre privée ne figure dans la messagerie. Vérifier doublons, bascule de fil, fin du délai de deux minutes, fermeture du clavier, oubli des préférences et expiration facultative après 24 h. Utiliser uniquement des identités fictives pour la capture. Contrôler les groupes, masques et auteurs avant transfert.

## L02 · Frappes rapides

- Sur simulateur, KeyboardStartupTests envoie des actions UIKit pour 40 suites de trois frappes décalées et 100 suites de quatre frappes, dont espace, annulation tardive et double lettre. Vérifier le contenu exact et les essais VoiceOver et fermeture. Le journal SYNTHETIC_FOUR_KEYS_MS mesure quatre actions logiques jusqu’au rappel en mémoire. Il exclut le tactile, le proxy et le rendu hôte. Aucune mesure de saisie privée.
- Vérifier les espaces entre les touches du haut et l’absence d’extension de la zone Effacer en portrait et paysage, dans les deux thèmes. La géométrie unitaire utilise AZERTY. Le test de bascule valide les premières rangées et une lettre sur chaque disposition.
- Sur iPhone, avec texte fictif dans Notes, Messages et WhatsApp, comparer trois séries à deux pouces avec et sans analyse en cours. Essayer « Elle appelle Anna à Noël », « 23 45 », une pression longue sur E suivie immédiatement de T, le curseur avec espace, puis Effacer maintenu et reprise avec un second doigt. Vérifier l’ordre, les pertes et doublons. Ne conserver que les comptes agrégés par essai.
- Valider qu’un préfixe intact se complète par ajout, qu’un mot mal orthographié exige une sélection et qu’une proposition périmée ne modifie rien. Examiner les budgets P12 sur matériel avant de conclure à un gain.
