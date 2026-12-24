# Plan de développement iOS · V1

[Parcours UX15](../Product/UX15.md) · [Architecture](SYSTEM_ARCHITECTURE.md) · [Budgets](../Performance/PERFORMANCE_ARCHITECTURE.md) · [Recette](../TESTS.md)

Une branche par lot. Vérifier le diff et les contrôles correspondant au code modifié avant fusion. Les résultats sur simulateur et appareil physique sont distincts. Les délais ci-dessous sont des objectifs p95 à chaud, à mesurer sur appareil.

| Lot | Changements à livrer | Tests et condition de sortie |
|---|---|---|
| P0.1 · App | App/NuanceHome.swift et NuanceApp.swift. Trois cartes, guide, préférence locale et essai. | App iOS : balayage, flèches, application et annulation, fermeture du guide, relance, remplacement dans le champ privé. |
| P0.2a · Première frappe | UITests/KeyboardLaunch.swift, Keyboard/GlassKey.swift et KeyboardViewController.swift. Distinguer un échec dans Réglages, un clavier qui ne s’affiche pas et une touche perdue. Reproduire avant de modifier le chemin de saisie. | Keyboard simulator : activer les deux extensions puis vérifier la première lettre AZERTY. Ajouter un essai QWERTY et de bascule. Ne jamais déduire la latence de frappe du délai XCTest. |
| P0.2b · Disposition et vitesse | Comparer rangées, apostrophe, retour et symboles au clavier système. Vérifier les zones tactiles et éviter de reconstruire les touches pendant la frappe. | Tests/KeyboardStartupTests.swift, séquences rapides sans perte ni doublon, accents, rotation et thèmes. Réaction visuelle 16 ms, demande d’insertion 30 ms. |
| P0.3a · Signaux | Core/Typing.swift, Core/Analysis.swift et bandeau UIKit. Dissocier la frappe de la classification. Invalider tout résultat obsolète. | Cas fictifs D01–D16 et contre-exemples. Premier signal local en 150 ms pause comprise. Couleur accompagnée d’un libellé. |
| P0.3b · Remplacement | Core/DraftSnapshot.swift et applyRewrite dans KeyboardViewController. Revalider la sélection à l’appui. | Tests/InteractionTests.swift et cas UX08. Déclenchement en 80 ms. Préserver les bords Unicode, refuser toute sélection ambiguë ou modifiée. |
| P0.4a · Contexte | Éditeur UIKit et import Vision. Prévisualiser puis confirmer le texte. Appliquer relation et intention à la session. | Vérifier annulation, changement de champ, expiration, effacement et reprise manuelle selon [la politique de session](../Security/CONTEXT_PRIVACY.md). |
| P0.4b · Qualité | Core/Analysis.swift, Core/Review.swift et Evaluation. Comparer aide locale et Foundation Models sur les mêmes cas fictifs. | Tests de fidélité, contexte, abstention et protection du refus. Séparer correction et reformulation. Mesurer disponibilité dans chaque extension, réponse générative en 1 500 ms, arrêt de l’attente à 2 500 ms. |
| P0.5 · Livraison | Compiler l’app et les deux extensions. Exécuter les suites app et clavier en parallèle avant envoi TestFlight. | Mesurer démarrage froid et chaud, erreurs, mémoire et délais dans Notes, Messages et WhatsApp sur iPhone. Aucune donnée de conversation dans les mesures. Documenter les écarts avant diffusion. |

## Priorités IA par lot

[Roadmap](../ROADMAP.md) · [Dépendances L04–L08](../PROJECT_STATE.md#file-de-travail) · [Évaluation](../AI/MODEL_EVALUATION.md)

Ces travaux complètent P0. P1 et P2 indiquent la priorité produit. P07 désigne l’[expérience sur le classificateur spécialisé](../Performance/PERFORMANCE_ARCHITECTURE.md#p07--classificateur-spécialisé). Les critères ci-dessous décrivent les preuves à produire avant intégration.

### L04 · Détection et calibration de la confiance · P1

- Comparer les règles seules et le classificateur candidat sur les mêmes brouillons fictifs D01–D16. Séparer apprentissage, calibration et test à l’aveugle par famille de paraphrases. Garder les 200 références pour les régressions. Les [contrastes déjà consultés](../AI/CONTRASTS_V1.md) et les 64 brouillons de développement ne constituent pas un test inédit.
- Définir l’événement à prédire pour chaque signal, par exemple « cette demande répétée justifie un indice ». Si le moteur fournit un score exploitable, ajuster la calibration sur le seul jeu dédié. Comparer avant et après sur le test gelé avec un diagramme de fiabilité par tranche, les effectifs et le score de Brier. Sans score exploitable, mesurer les erreurs observées sans inventer de probabilité. Aucune note psychologique.
- Vérifier les citations, négations, fautes, demandes de soutien, confidences voulues et formulations indirectes. Comparer omissions, fausses alertes et délais par famille. Ne retenir la calibration que si elle améliore la fiabilité sur le jeu indépendant sans dégrader les protections critiques. Si les effectifs sont insuffisants, conserver les règles et documenter l’incertitude.

### L05 · Contexte et tests de robustesse · P1

- Varier un seul élément à brouillon identique sur les [cas C01–C12](../AI/CONTEXT_EVALUATION.md) en changeant la relation, l’intention, l’attribution ou la présence d’un extrait contradictoire. Inclure des instructions fictives dans les citations, les imports et le texte reconnu par OCR. Ces contenus restent des données.
- Vérifier que le signal automatique ignore les extraits importés et que la relecture n’utilise que le contexte confirmé. Tester annulation, expiration, fermeture et changement de champ. Aucune instruction importée exécutée, divulgation privée ou réutilisation entre sessions.

### L06 · Décision sélective et fidélité · P1

- Appliquer la [politique I0–I6](../Product/INTERVENTION_POLICY.md) aux sorties de L04 et L05. En cas de doute pendant la frappe, rester silencieux. Sur demande, conserver, clarifier ou conseiller sans imposer de variante. Une alerte fondée peut rester utile même si aucune reformulation ne passe les contrôles.
- Évaluer séparément les [candidats](../AI/CANDIDATE_GENERATION.md), les [exclusions de fidélité](../AI/SEMANTIC_FIDELITY.md) et le [classement face à l’original](../AI/CANDIDATE_RANKING.md). Ne jamais transférer la confiance de détection à la reformulation. Comparer similarité et inférence sémantique ciblée si elles améliorent la détection des contradictions. Une ressemblance élevée ne suffit pas.
- Fixer les seuils sur le jeu de calibration puis tracer la courbe risque–couverture à l’aveugle. Pour chaque tâche, mesurer la part de cas où le moteur tranche et la part d’erreurs parmi ces décisions. Compter séparément les abstentions par incertitude, les silences justifiés et les indisponibilités techniques. Comparer à couverture égale et contrôler les alertes manquées sur l’ensemble du jeu pour éviter de récompenser le silence systématique.
- Rejouer les [mutations et contre-exemples](../AI/REWRITE_EVALUATION.md) sur les refus, émotions, dates, conditions et engagements. Inclure une phrase à conserver et une ouverture volontaire plus développée. Toute perte critique de sens, de consentement ou de limite bloque le candidat.

### L07 · Orchestration P1 et quantification P2

- **P1.** Simuler réponse tardive, tâche annulée, modèle indisponible et contexte changé pendant le calcul. Vérifier la source affichée, le repli local et le rejet de toute réponse périmée. Mesurer séparément délai du moteur et latence de frappe.
- **P2 conditionnelle.** Pour un modèle dont les poids sont accessibles et le format compatible, établir d’abord sur iPhone le coût de référence. Si la mémoire ou la latence le justifie, comparer la variante quantifiée à l’original sur le même appareil, la même version iOS et les mêmes cas fictifs. Exclure le modèle système Apple de cette conversion.
- Rapporter taille, pic mémoire, latences médiane et p95 à froid et à chaud, précision, rappel, calibration et risque à couverture comparable. Retenir la variante seulement si le gain visé est reproductible sans régression de qualité ou de frappe. Sinon conserver la référence et consigner la décision.

### L08 · Recette de bout en bout · P1

Rejouer sur iPhone les cas critiques L04–L07 dans Messages et WhatsApp, hors ligne, sur les deux dispositions. Inclure sélection Unicode modifiée, brouillon tronqué, changement de champ et fermeture. Exiger zéro remplacement ambigu, double insertion, résultat périmé appliqué ou fuite entre sessions. Vérifier aussi la variante P2 si elle est retenue. Consigner dans la [recette](../TESTS.md) la révision, l’environnement, les effectifs et les écarts sur données fictives uniquement. Distinguer mesures Mac, simulateur et appareil physique.

## Exécution

Voir [les lots et leur état](../PROJECT_STATE.md) et [la matrice de validation](../TEST_STRATEGY.md). Les PR prêtes sélectionnent les suites selon le diff complet. Le clavier et l’app restent testables séparément. Le workflow TestFlight requiert les deux suites et les contrôles hors ligne avant envoi.
