---
name: nuance-development
description: Préparer, reprendre ou implémenter un lot Nuance L01 à L08 avec ses prérequis et son contrôle de non-régression.
---

# Développement par lot

Depuis la racine de Nuance, suivre [AGENTS.md](../../../AGENTS.md) et la [Definition of Done](../../../Docs/DEFINITION_OF_DONE.md) pour les étapes concernées.

1. Comparer git status -sb, git worktree list et les derniers commits au point de reprise de Docs/PROJECT_STATE.md. Vérifier les dépendances dans Docs/Architecture/PLAN_IOS.md et les éventuels travaux concurrents sur le contrôleur.
2. Formuler le symptôme reproductible, le résultat attendu, les chemins concernés et le test qui départagera les options. Comparer impact produit, risques IA et vie privée, coût CI. Pour une demande de cadrage, livrer ce plan et s’arrêter là.
3. Pour une implémentation, isoler le lot depuis la base vérifiée ou reprendre sa branche. Lire les références requises par domaine avant modification. Reproduire sur un cas fictif, effectuer le changement minimal et rejouer le même cas avec un contre-exemple.
4. Appliquer les contrôles du lot. Rendre un bilan avant/après avec branche, preuves, blocages et prochain test utile. Garder toute PR en brouillon pendant les itérations.

Consulter la phase active dans le point de reprise. Pour les lots parallèles, isoler les fichiers, réserver le contrôleur à un lot et sérialiser la revue iOS. Une modification de texte affiché ne doit jamais changer la décision du moteur.
