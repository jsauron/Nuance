---
name: nuance-pr-validation
description: Vérifier une PR Nuance, diagnostiquer ses contrôles GitHub Actions ou sécuriser une fusion demandée sur la révision testée.
---

# Validation de PR

Depuis la racine de Nuance, suivre [AGENTS.md](../../../AGENTS.md) et la [Definition of Done](../../../Docs/DEFINITION_OF_DONE.md) pour les étapes concernées.

1. Vérifier le dépôt jsauron/Nuance et lire gh pr view avec les champs number,isDraft,baseRefName,headRefOid,mergeStateStatus,statusCheckRollup. Relever le SHA et confirmer la base main. Si le checkout diffère, séparer les résultats locaux de ceux de la PR.
2. Comparer le diff complet à Docs/TEST_STRATEGY.md. Sur la bonne révision à jour, exécuter python3 Scripts/plan-ci.py --base origin/main après actualisation de la base. Vérifier les suppressions et les chemins inconnus.
3. Inspecter le dernier run Nuance validation de cette PR, son événement, sa révision et ses jobs. Vérifier la sortie du brouillon au moment du run et chaque suite attendue. Un succès de brouillon, un contrôle absent ou une suite requise ignorée bloquent la conclusion.
4. Rendre la décision avec SHA, lien du run et première étape en faute. Ne pas relancer, publier, changer le statut ou fusionner pour un simple diagnostic. Si la fusion est demandée, revérifier base, état et SHA juste avant, utiliser --match-head-commit avec le SHA testé et arrêter si la tête a changé. Aucun contournement administrateur.

Avant le passage en revue, attendre le succès du dernier contrôle attribuable au brouillon sur cette tête. Après le passage, exiger une nouvelle exécution sur la PR prête. En cas d’échec, conserver la preuve et isoler la première étape en faute.
