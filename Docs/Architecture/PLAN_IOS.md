# Plan de développement iOS · V1

[Parcours UX15](../Product/UX15.md) · [Architecture](SYSTEM_ARCHITECTURE.md) · [Budgets](../Performance/PERFORMANCE_ARCHITECTURE.md) · [Recette](../TESTS.md)

Une branche par lot. Vérifier le diff et les contrôles correspondant au code modifié avant fusion. Les résultats sur simulateur et appareil physique sont distincts. Les délais ci-dessous sont des objectifs p95 à chaud, à mesurer sur appareil.

| Lot | Changements à livrer | Tests et condition de sortie |
|---|---|---|
| P0.1 · App | App/NuanceHome.swift et NuanceApp.swift. Trois cartes, guide, préférence locale et essai. | App iOS : balayage, flèches, application et annulation, fermeture du guide, relance, remplacement dans le champ privé. |
| P0.2a · Première frappe | UITests/KeyboardLaunch.swift, Keyboard/GlassKey.swift et KeyboardViewController.swift. Distinguer un échec dans Réglages, un clavier qui ne s’affiche pas et une touche perdue. Reproduire avant de modifier le chemin de saisie. | Keyboard simulator : activer les deux extensions puis vérifier la première lettre AZERTY. Ajouter un essai QWERTY et de bascule. Ne jamais déduire la latence de frappe du délai XCTest. |
| P0.2b · Disposition et vitesse | Comparer rangées, apostrophe, retour et symboles au clavier système. Vérifier les zones tactiles et éviter de reconstruire les touches pendant la frappe. | Tests/KeyboardStartupTests.swift, séquences rapides sans perte ni doublon, accents, rotation et thèmes. Réaction visuelle 16 ms, demande d’insertion 30 ms. |
| P0.3a · Signaux | Core/Typing.swift, Core/Analysis.swift et bandeau UIKit. Dissocier la frappe de la classification. Invalider tout résultat obsolète. | Cas fictifs D01–D16 et contre-exemples. Premier signal local en 150 ms pause comprise. Couleur accompagnée d’un libellé. |
| P0.3b · Remplacement | Core/Review.swift et applyRewrite dans KeyboardViewController. Revalider la sélection à l’appui. | Tests/InteractionTests.swift et cas UX08. Déclenchement en 80 ms. Préserver les bords Unicode, refuser toute sélection ambiguë ou modifiée. |
| P0.4a · Contexte | Éditeur UIKit et import Vision. Prévisualiser puis confirmer le texte. Appliquer relation et intention à la session. | Vérifier annulation, changement de champ, expiration, effacement et reprise manuelle selon [la politique de session](../Security/CONTEXT_PRIVACY.md). |
| P0.4b · Qualité | Core/Analysis.swift, Core/Review.swift et Evaluation. Comparer aide locale et Foundation Models sur les mêmes cas fictifs. | Tests de fidélité, contexte, abstention et protection du refus. Séparer correction et reformulation. Mesurer disponibilité dans chaque extension, réponse générative en 1 500 ms, arrêt de l’attente à 2 500 ms. |
| P0.5 · Livraison | Compiler l’app et les deux extensions. Exécuter les suites app et clavier en parallèle avant envoi TestFlight. | Mesurer démarrage froid et chaud, erreurs, mémoire et délais dans Notes, Messages et WhatsApp sur iPhone. Aucune donnée de conversation dans les mesures. Documenter les écarts avant diffusion. |

## Exécution

- App iOS se lance sur les PR touchant l’hôte, les tests ou le cœur. Le scénario Réglages est exclu. Les deux tests d’interface de l’app doivent réellement passer.
- Keyboard simulator se lance séparément sur la branche depuis Actions. Le scénario manipule Réglages sur un simulateur jetable. L’exécuter pour les changements du clavier. Un échec reste bloquant pour la distribution.
- Le workflow iOS compile sans signature et vérifie les deux extensions. Une archive sans envoi reste possible. Le workflow TestFlight exige les deux suites pour un envoi.
- Aucun SDK tiers, serveur, clé de modèle ou index distant requis. Les mesures de l’IA Apple sur Mac ne valident pas sa disponibilité dans l’extension. Si elle est indisponible, afficher la source locale et préserver la frappe.
