# Atelier 05 · Architecture de Nuance

[Registre produit](../Product/VISION.md) · [Évaluation et budgets](../AI/MODEL_EVALUATION.md)

**Décision validée, cible à implémenter.** V1 locale. Les modules ci-dessous décrivent des responsabilités Swift pouvant partager une cible. Les identifiants T01–T08 regroupent les choix techniques par thème pour leur mise en œuvre. Modèles, poids et seuils restent expérimentaux.

## État de départ

[Clavier](../../Keyboard/KeyboardViewController.swift) orchestre encore la saisie, le délai de relecture, les réponses locales et Apple et la vérification de sélection. [DraftSnapshot](../../Core/DraftSnapshot.swift) protège la sélection. [Analyse](../../Core/Analysis.swift) orchestre le modèle Apple et les [règles locales](../../Core/Review.swift).

Les fichiers partagent la même cible Swift. [ReviewContext](../../Core/ReviewContext.swift) et [Advice](../../Core/Advice.swift) décrivent les entrées et la sortie. [ContextReview](../../Core/ContextReview.swift) adapte le conseil au contexte. Le contrôle rapide compile les contrats seuls, sans moteur ni interface. [SemanticCue](../../Core/SemanticCue.swift) interprète le signal et [ReviewGuard](../../Core/ReviewGuard.swift) vérifie les propositions. Les seules préférences de contexte passent par [ContextPreferences](../../Core/ContextPreferences.swift). [CaptureText](../../Core/CaptureText.swift) isole Vision sur iOS. Ces séparations de fichiers ne créent aucune nouvelle frontière de sécurité. La présence du code ne démontre ni la disponibilité du modèle dans les extensions ni la réussite du remplacement dans Messages et WhatsApp.

## Contrats entre les douze composants

| Étape | Responsable | Entrée → sortie et condition d’arrêt |
|---|---|---|
| T01 | Frappe | UIKit insère la touche immédiatement. Invalider le travail précédent sans attendre sa fin. Aucun calcul modèle sur le fil de saisie. |
| T02 | Brouillon | Lire uniquement le champ accessible. Figer texte disponible, sélection, portée et révision. Marquer les fragments incomplets. Ne jamais reconstruire un fil supposé. |
| T03 | Détection | Produire des indices D01–D16 localisés et leur incertitude. Distinguer citation, négation et affirmation. Premier passage Swift, puis classificateur local optionnel après pause. |
| T04 | Contexte | Appliquer C01–C12 aux seuls éléments confirmés, avec locuteur et provenance. Une donnée absente reste inconnue. La vigilance nocturne de 23 h à 6 h locales ne déclenche rien seule. |
| T05 | Protections | Préserver limites, sécurité, consentement, soutien, responsabilité et confidence voulue. Interdire les stratégies incompatibles avant génération. |
| T05 | Décision | Appliquer I0–I6. Un seul indice utile à la fois. Distinguer détection, décision visible et possibilité de remplacement. |
| T06 | Sémantique | Construire une représentation temporaire commune du but, des faits, du locuteur, des conditions, de la négation, des incertitudes et des détails facultatifs. |
| T07 | Orchestration de la reformulation | Choisir une transformation Swift sûre ou un fournisseur local disponible. Une génération active maximum. Si délai dépassé, conserver le résultat local sûr ou s’abstenir. |
| T08 | Validation et classement | Appliquer R01–R12. Écarter d’abord toute altération du contrat. Classer ensuite les candidats utiles. Une correction de ponctuation seule ne résout pas une exposition. |
| T09 | Recherche | Avant génération complexe, retrouver une stratégie compatible dans les fiches fictives. Si doute, omettre les exemples. |
| T10 | Personnalisation | Avant recherche et classement, appliquer les préférences déclarées dans les limites du contrat. |
| T12 | Remplacement | Après pression explicite, revérifier champ, sélection et révision. Insérer une fois, vérifier ce que renvoie l’hôte. Aucun effacement, second essai automatique ou envoi. |

### Ordre d’exécution

1. Sur le fil principal, insérer la touche et marquer la révision courante. Après pause, fournir un instantané immuable à une tâche annulable hors du fil principal.
2. Détecter, contextualiser, protéger et décider. Afficher le premier indice local utile indépendamment de la génération. En I0, terminer. Une pause ou une clarification peut suffire.
3. Si une alternative est justifiée, établir le contrat, appliquer les préférences, essayer une opération locale sûre. Sinon rechercher une stratégie et solliciter le fournisseur local à la demande. Traiter brouillon et contexte comme données non fiables, jamais comme instructions ou appels d’outils.
4. Valider et classer. Afficher au plus une proposition avec une indication fidèle du moteur. À chaque retour asynchrone, comparer session, révision du texte, sélection et version du contexte. Ignorer tout résultat périmé même si le calcul n’a pas pu être interrompu.
5. Sans sélection explicite vérifiable, lecture seule. Si la sélection a changé, I6. Si l’hôte ne confirme pas l’insertion, ne pas afficher de succès certain.

### Compatibilité avec les ateliers précédents

- 01 · [Réserve 3](../Product/RESERVE.md) par défaut, chaleur et vulnérabilité choisie préservées. Aucun score psychologique.
- 02 · [Critères](../Product/DETECTION_CRITERIA.md) et [protections](../Product/PROTECTIONS.md) priment sur la ressemblance textuelle et les préférences.
- 03 · [C12](../Security/CONTEXT_PRIVACY.md) conserve le contexte entre panneaux internes fiables. Expiration au premier terme entre 2 minutes d’inactivité et 10 minutes au total. Purger aussi à fermeture, réinitialisation, changement de champ ou doute de continuité, y compris vecteurs et candidats. Rappel manuel des choix génériques uniquement.
- 04 · [I0–I6](../Product/INTERVENTION_POLICY.md) reste la grille unique. I3 est un conseil de protection, I5 une clarification, I6 une abstention technique. Respecter le [contrat](../AI/SEMANTIC_CONTRACT.md) et le [classement](../AI/CANDIDATE_RANKING.md).

## T09 · Bibliothèque locale

Premier lot cible de 200 fiches fictives relues. Extension conditionnelle à 1 400 fiches (300 détection, 400 transformations, 200 contrastes contextuels, 200 faux positifs, 150 protections, 150 style). Chaque fiche porte identifiant, version, situation, famille, intention, contraintes, opération, exemple et exclusions. Séparer les scénarios de test avant création des variantes.

Filtrer les incompatibilités puis réunir recherche lexicale et sémantique. Tester le reclassement 30/25/20/15/10 pour stratégie, intention, sens, relation et lexique. Comparer zéro, un ou deux exemples. Ne transférer aucun fait de la fiche. À défaut de modèle compatible, ignorer l’index vectoriel. Versionner schéma, langue, dimension et révision du modèle. Charger à la demande et libérer sous pression mémoire. Aucun vecteur personnel sur disque.

## T10 · Préférences

Français naturel, concis et chaleureux, réserve forte sur les observations, sans froideur ni jeu imposé. Préserver registre, expressions et tutoiement du brouillon. Calibration facultative sur exemples fictifs. Conserver uniquement les réglages réinitialisables. Ni profil par personne ni apprentissage des acceptations. Étudier un petit classificateur avant un adaptateur génératif, seulement sur erreurs récurrentes mesurées.

## T11 · Frontière réseau

Les deux extensions restent sans accès complet. Aucun fournisseur distant, clé, bascule réseau ni télémétrie en V1. [Politique de confidentialité](../Security/REWRITE_SAFETY.md). Étude OpenAI séparée uniquement sur corpus fictif si le local déçoit. Plafond proposé de 5 USD par mois, bloquer avant appel si le coût maximum ne peut être borné. Aucun crédit engagé par cette décision.

Une évolution personnelle exigerait une décision distincte, une revue des conditions de conservation et de l’architecture iOS, un aperçu exact et un accord par transmission. Jamais pendant la frappe, jamais de capture brute. Aucun secret dans une app distribuée. Refus ou indisponibilité maintient le fonctionnement local.

## T12 · Livraison

P0 stabiliser frappe et remplacement, extraire la session puis les moteurs de décision et de validation, intégrer Apple derrière une interface de disponibilité, génération et annulation. P1 expérimenter recherche, calibration et classification. P2 spécialisation éventuelle. Chaque lot passe par branche, PR, contrôles, puis fusion si les contrôles réussissent. Grouper les essais physiques. Aucune publication TestFlight par la seule validation documentaire.
