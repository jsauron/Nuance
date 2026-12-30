# Plan de développement iOS · V1

[Parcours UX15](../Product/UX15.md) · [Architecture](SYSTEM_ARCHITECTURE.md) · [Budgets](../Performance/PERFORMANCE_ARCHITECTURE.md) · [Recette](../TESTS.md)

Une branche par lot. Vérifier le diff et les contrôles correspondant au code modifié avant fusion. Les résultats sur simulateur et appareil physique sont distincts. Les délais ci-dessous sont des objectifs p95 à chaud, à mesurer sur appareil.

| Lot | Changements à livrer | Tests et condition de sortie |
|---|---|---|
| P0.1 · App | App/NuanceHome.swift et NuanceApp.swift. Trois cartes, guide, préférence locale et essai. | App iOS : balayage, flèches, application et annulation, fermeture du guide, relance, remplacement dans le champ privé. |
| P0.2a · Première frappe | UITests/KeyboardLaunch.swift, Keyboard/GlassKey.swift et KeyboardViewController.swift. Distinguer un échec dans Réglages, un clavier qui ne s’affiche pas et une touche perdue. Reproduire avant de modifier le chemin de saisie. | Keyboard simulator : activer les deux extensions puis vérifier la première lettre AZERTY. Le test vérifie aussi QWERTY et la bascule. Étendre le parcours de remplacement à QWERTY. Ne jamais déduire la latence de frappe du délai XCTest. |
| P0.2b · Disposition et vitesse | Comparer rangées, apostrophe, retour et symboles au clavier système. Vérifier les zones tactiles et éviter de reconstruire les touches pendant la frappe. | Tests/KeyboardStartupTests.swift, séquences rapides sans perte ni doublon, accents, rotation et thèmes. Réaction visuelle 16 ms, demande d’insertion 30 ms. |
| P0.3a · Signaux | Core/Typing.swift, Core/Analysis.swift et bandeau UIKit. Dissocier la frappe de la classification. Invalider tout résultat obsolète. | Cas fictifs D01–D16 et contre-exemples. Premier signal local en 150 ms pause comprise. Couleur accompagnée d’un libellé. |
| P0.3b · Remplacement | Core/DraftSnapshot.swift et applyRewrite dans KeyboardViewController. Revalider la sélection à l’appui. | Tests/InteractionTests.swift et cas UX08. Déclenchement en 80 ms. Préserver les bords Unicode, refuser toute sélection ambiguë ou modifiée. |
| P0.4a · Contexte | Éditeur UIKit et import Vision. Prévisualiser puis confirmer le texte. Appliquer relation et intention à la session. | Vérifier annulation, changement de champ, expiration, effacement et reprise manuelle selon [la politique de session](../Security/CONTEXT_PRIVACY.md). |
| P0.4b · Qualité | Core/Analysis.swift, Core/Review.swift et Evaluation. Comparer aide locale et Foundation Models sur les mêmes cas fictifs. | Tests de fidélité, contexte, abstention et protection du refus. Séparer correction et reformulation. Mesurer disponibilité dans chaque extension, réponse générative en 1 500 ms, arrêt de l’attente à 2 500 ms. |
| P0.5 · Livraison | Compiler l’app et les deux extensions. Exécuter les suites app et clavier en parallèle avant envoi TestFlight. | Mesurer démarrage froid et chaud, erreurs, mémoire et délais dans Notes, Messages et WhatsApp sur iPhone. Aucune donnée de conversation dans les mesures. Documenter les écarts avant diffusion. |

## Correctifs UX par lot

Les [maquettes d’atelier](../Product/Maquettes/README.md) sont obligatoires avant développement et en [revue visuelle](../TEST_STRATEGY.md#revue-visuelle). Les lignes P0 ci-dessus identifient les parcours concernés. Les priorités ci-dessous portent sur le travail restant, y compris pour les lots déjà intégrés. Conserver leurs acquis et ouvrir une PR de suivi par lot.

### L01 · Contrats et vérification

- **P0 · UX08–10.** Conserver les contrôles isolés de sélection, de source et d’effacement. Étendre les cas aux invalidations d’annulation et aux tours de parole avant de brancher L05 et L07. Utiliser uniquement des exemples fictifs.

### L02 · Saisie et gestes · P0.2a et P0.2b

- **P0 · [UX03](../Product/Maquettes/README.md#ux03).** Vérifier AZERTY et QWERTY seuls puis ensemble, première lettre à froid, globe, emoji, retour, apostrophe après N, accents, devises, ponctuation, symboles et rotation. Revenir après dictée système. Contrôler pertes et doublons pendant l’analyse.
- **P1 · [UX11](../Product/Maquettes/README.md#ux11).** Distinguer correction, complétion et prédiction du mot suivant. Tester jusqu’à trois suggestions hors ligne, y compris pendant une alerte, en français, anglais et texte mixte. Protéger noms propres, abréviations, négations, accents, emoji, dates et nombres. Réglages séparés de correction et prédiction, sans apprentissage implicite. Toute correction d’un texte existant exige sélection vérifiée et accord. Tester le retour arrière avec UX08.
- **P2 · [UX12](../Product/Maquettes/README.md#ux12).** Ajouter glissement depuis 123 et suppression progressive avec arrêt immédiat au relâchement. Préserver accents par glissement, curseur sur espace et maintien du globe. Tester les gestes concurrents.

### L03 · Interface et accessibilité · P0.1, P0.3 et P0.4a

- **P1 · [UX01](../Product/Maquettes/README.md#ux01) et [UX02](../Product/Maquettes/README.md#ux02).** Afficher en permanence le signe bleu compact avec nom VoiceOver. Reprendre le givre, les touches Cristal et le Saphir de nuit. Mesurer le contraste des icônes de droite actives, inactives et désactivées en clair et sombre, avec contraste renforcé et transparence réduite.
- **P1 en premier · [UX04 C](../Product/Maquettes/README.md#ux04) et [UX05 D](../Product/Maquettes/README.md#ux05).** Garder les suggestions disponibles et tactiles pendant le signal. Le maintien des suggestions pendant l’alerte est couvert par [KeyboardStartupTests](../../Tests/KeyboardStartupTests.swift). Vérifier le geste sur iPhone. Vérifier à 320, 440 et 844 points en texte agrandi, sans découpe ni déplacement des rangées, avec cibles de commande de 44 points. Pastille localisée sur le logo bleu, symbole et libellé distincts pour vert, bleu, orange « À relire » et rouge « Pause ».
- **P1 · [UX06](../Product/Maquettes/README.md#ux06) et [UX07](../Product/Maquettes/README.md#ux07).** Du signal au conseil, afficher une raison courte et la source réelle. Donner la priorité à la proposition bleue tactile quand elle est utile, garder « Garder mes mots » accessible. Sans sélection, désactiver le remplacement et indiquer le geste requis. Appui sur le logo pour relire, maintien pour expliquer le passage exact. Maintien de la proposition pour les variantes L06. Prévoir des commandes simples équivalentes.
- **P1 · [UX09 B](../Product/Maquettes/README.md#ux09).** Vérifier Repères à trois couches, état actif bleu, et les listes intégrées au clavier sans menus système ni « Autre ». Le maintien donne accès aux repères rapides. Annuler restaure les choix précédents, Appliquer le contexte revient au même brouillon. Synchroniser les choix disponibles avec L05.
- **P1 · [UX13](../Product/Maquettes/README.md#ux13) et [UX14](../Product/Maquettes/README.md#ux14).** Rétablir fond givré, espacements et emplacement du rappel de confidentialité. Vérifier Pro, Amitié, Crush, flèches, balayage et annulation sur chaque carte. Garder les trois étapes et la sortie du guide accessibles sur petit écran et en grande police. Tester ouverture des réglages, chemin manuel, retour sans terminer et essai. « Terminé » confirme seulement la fin du guide. Toute nouvelle carte illustrant une confidence conservée attend une validation produit.

### L04 et L06 · Signal et rédaction · P0.3a et P0.4b

- **P1 · L04 · [UX05–06](../Product/Maquettes/README.md#ux05).** Invalider le signal dès modification. Après balayage pour le masquer, attendre un changement significatif avant de le reproposer. Tester aussi le silence face à une confidence choisie.
- **P1 · L06 · [UX07](../Product/Maquettes/README.md#ux07).** Comparer à l’original et proposer au plus deux variantes utiles, « Plus réservée » et « Plus proche de mes mots ». Autoriser le maintien intégral. Tester enthousiasme, effort, attention, refus, limites et consentement sans objectif de réduction. Sur « Tu m’en veux ? Promis ? », vérifier que l’explication ne demande plus de retirer une émotion que l’intention protège, même si la proposition a été écartée.

### L05 · Contexte volontaire · P0.4a

- **P1 · [UX09](../Product/Maquettes/README.md#ux09).** Étendre le contrat relation et intention pour combiner intérêt et réserve. Tester chaque choix avant exposition. Seuls les choix génériques explicitement mémorisés peuvent être rappelés manuellement.
- **P1 · [UX10](../Product/Maquettes/README.md#ux10).** Saisie, collage ou OCR Vision local sur geste explicite. Passer du texte aplati aux tours confirmés. Afficher ordre, citations et attribution Moi ou interlocuteur, permettre correction, masquage et retrait par message avant analyse. Vérifier les tours reçus par le moteur, OCR indisponible, annulation, effacement, expiration et isolation au changement de fil. Aucune permission supplémentaire.
- **P2.** Qualifier coût et confidentialité avant d’autoriser plusieurs captures. Tester ordre et déduplication des zones communes.

### L07 · Écriture et retours · P0.3a et P0.3b

- **P0 · [UX08](../Product/Maquettes/README.md#ux08).** Revalider la sélection et les deux bords Unicode à l’appui. Refuser toute ambiguïté. Une insertion au maximum, sans envoi ni nouvel essai. Retour aux touches, coche uniquement après confirmation, invitation à vérifier en cas de doute. Rejouer la [matrice UX15](../Product/UX15.md).
- **P1 · UX08 avec L03.** Vérifier sur appareil l’action Annuler déjà intégrée après succès confirmé. Original en mémoire volatile dix secondes au maximum, restauration sur demande et resélection exacte vérifiée avec ses bords. Invalider si édition, changement de champ ou contexte, fermeture ou expiration. Tester chaque refus.
- **P2 · [UX12](../Product/Maquettes/README.md#ux12).** Une seule pulsation du halo orange ou rouge. Vibration facultative pour Pause et confirmation, réglages séparés frappe et Nuance. Réduire les effets selon les préférences système et l’énergie disponible. Vérifier le comportement sans vibration.

### L08 · Recette · P0.5

- **Avant diffusion · [UX15](../Product/Maquettes/README.md#ux15).** Comparer chaque état au rendu natif et consigner les écarts dans la [recette](../TESTS.md). Sur iPhone, rejouer Notes, Messages et WhatsApp hors ligne sans accès complet, en portrait et paysage, à froid et à chaud. Vérifier VoiceOver, grandes polices, contrastes, mouvement réduit, gestes et vibrations. Mesurer séparément frappe et apparition du signal. Bloquer la diffusion en cas de perte de texte, de fuite de contexte ou de parcours essentiel inaccessible.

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
