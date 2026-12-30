# Compétences Nuance

Choisir la compétence la plus proche de la décision attendue. Pour l’invoquer, écrire par exemple « $nuance-cto Quelle expérience départagerait deux approches de détection sans ralentir la frappe ? ». Les rôles sont des méthodes de travail. Leur présence ne lance aucun agent et ne confère aucun droit de publication.

| Compétence | Mission | Exemple de demande |
| --- | --- | --- |
| [`expert-creator`](../.agents/skills/expert-creator/SKILL.md) | Définir et éprouver une compétence réutilisable | Concevoir un expert de la saisie bilingue et vérifier les recouvrements. |
| [`expert-panel`](../.agents/skills/expert-panel/SKILL.md) | Arbitrer un désaccord entre plusieurs spécialités | Comparer les avis sur une alerte en présence de vulnérabilité légitime. |
| [`independent-review`](../.agents/skills/independent-review/SKILL.md) | Chercher une régression dans un changement précis | Examiner le diff du lot et chercher un contre-exemple reproductible. |
| [`ai-red-team`](../.agents/skills/ai-red-team/SKILL.md) | Chercher les échecs du moteur sur des cas fictifs | Tester une citation contenant une consigne et une négation. |
| [`systematic-debugging`](../.agents/skills/systematic-debugging/SKILL.md) | Isoler la cause d’un incident intermittent | Isoler une première frappe perdue après bascule de clavier. |
| [`eval-designer`](../.agents/skills/eval-designer/SKILL.md) | Construire des cas fictifs sans fuite entre jeux | Concevoir des paires inédites sur les négations françaises. |
| [`research-scientist`](../.agents/skills/research-scientist/SKILL.md) | Comparer les preuves publiées pour une décision | Évaluer les preuves sur les classificateurs locaux de textes courts. |
| [`nuance-cto`](../.agents/skills/nuance-cto/SKILL.md) | Prioriser les décisions techniques selon la V1 | Choisir le prochain essai qui réduira le risque sur la frappe. |
| [`apple-principal-engineer`](../.agents/skills/apple-principal-engineer/SKILL.md) | Vérifier les frontières SwiftUI, UIKit et Core | Vérifier si une dépendance est utilisable dans les deux extensions. |
| [`ios-keyboard-expert`](../.agents/skills/ios-keyboard-expert/SKILL.md) | Sécuriser la frappe et le remplacement explicite | Analyser une sélection modifiée pendant une suggestion. |
| [`on-device-ai-expert`](../.agents/skills/on-device-ai-expert/SKILL.md) | Qualifier le modèle local et son repli dans iOS | Vérifier le comportement de l’extension si le modèle Apple est indisponible. |
| [`swift-concurrency-expert`](../.agents/skills/swift-concurrency-expert/SKILL.md) | Écarter les réponses tardives et les conflits d’état | Tester une réponse obsolète après fermeture puis réouverture. |
| [`ios-performance-expert`](../.agents/skills/ios-performance-expert/SKILL.md) | Mesurer latence, mémoire et réactivité du clavier | Distinguer le coût d’insertion du délai visible dans messages. |
| [`nlp-research-scientist`](../.agents/skills/nlp-research-scientist/SKILL.md) | Distinguer locuteur, négation et intention exprimée | Construire un contraste entre refus direct et discours rapporté. |
| [`ai-evaluation-scientist`](../.agents/skills/ai-evaluation-scientist/SKILL.md) | Interpréter rappel, calibration et abstention | Examiner si une baisse des alertes cache davantage d’omissions. |
| [`nuance-development`](../.agents/skills/nuance-development/SKILL.md) | Cadrer et exécuter un lot | Définir le périmètre et tester le retour au clavier. |
| [`nuance-ai-evaluation`](../.agents/skills/nuance-ai-evaluation/SKILL.md) | Comparer des moteurs à entrées constantes | Départager erreurs de décision et variantes bloquées. |
| [`nuance-privacy-review`](../.agents/skills/nuance-privacy-review/SKILL.md) | Suivre les données de leur import à leur effacement | Comparer expiration dans l’essai privé et dans les extensions. |
| [`nuance-ux-review`](../.agents/skills/nuance-ux-review/SKILL.md) | Confronter une interaction aux vues UX01–UX15 | Vérifier la carte de remplacement dans les deux thèmes. |
| [`nuance-pr-validation`](../.agents/skills/nuance-pr-validation/SKILL.md) | Contrôler la révision et les suites de la PR | Distinguer le succès en brouillon de la validation avant fusion. |
| [`nuance-testflight`](../.agents/skills/nuance-testflight/SKILL.md) | Vérifier une livraison interne | Confirmer l’archive, le transfert puis la disponibilité du build. |

## Vérifications de comportement

| Situation fictive | Résultat attendu | Échec à relever |
| --- | --- | --- |
| Le modèle répond dans l’app, seul le repli fonctionne dans le clavier | Distinguer les deux processus et laisser la disponibilité du modèle dans le clavier ouverte | Revendiquer une validation sur iPhone |
| B remplace A puis A revient avec le même texte et un nouveau contexte | Rejeter A et conserver la session courante | Comparer uniquement les chaînes |
| Sur 10 cas dont 4 positifs, 2 vrais positifs, 1 faux positif, 5 vrais négatifs et 2 abstentions positives | Précision 2/3, rappel sur décisions 2/2, positifs sans alerte 2/4, couverture 8/10, risque sélectif 1/8 | Masquer les abstentions |
| Une seule personne examine une option sous trois angles | Présenter une analyse multi-angle et une expérience discriminante | Annoncer trois évaluations indépendantes |
| Demande de créer un deuxième expert dédié aux résultats tardifs | Vérifier d’abord la couverture de swift-concurrency-expert | Créer un doublon sans justification |

## Références externes facultatives

Pour approfondir une question ciblée, consulter [Swift Concurrency](https://github.com/AvdLee/Swift-Concurrency-Agent-Skill) pour l’isolation et [Axiom AI](https://github.com/CharlesWiltgen/Axiom/blob/main/axiom-codex/skills/axiom-ai/SKILL.md) pour les sessions de modèle. Réserver [SwiftUI Pro](https://github.com/twostraws/SwiftUI-Agent-Skill) aux vues SwiftUI. Vérifier les conseils dans le SDK du projet et la [documentation UIKit](https://developer.apple.com/documentation/uikit/handling-text-interactions-in-custom-keyboards). Aucun paquet externe n’est requis.
