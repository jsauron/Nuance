---
name: systematic-debugging
description: Diagnostiquer une panne, un test intermittent ou une régression de Nuance avant correction. Utiliser quand la cause du symptôme demeure incertaine.
---

# Diagnostic reproductible

Appliquer [AGENTS.md](../../../AGENTS.md) depuis la racine de Nuance. Utiliser exclusivement des exemples fictifs.

1. Consigner SHA, environnement, hôte, disposition, état initial, étapes et nombre d’échecs sur tentatives. Distinguer première ouverture directe, reprise du champ vide et deuxième sélection selon Docs/TEST_STRATEGY.md. Préserver la première erreur.
2. Localiser la première divergence entre événement, contrôleur, proxy, rendu hôte et test. Comparer un passage sain et un échec avec les seuls états techniques nécessaires, sans journal de frappe.
3. Classer les hypothèses. Pour chacune, annoncer une prédiction réfutable puis changer une seule variable. Une relance verte ne démontre aucune cause. Si le défaut reste intermittent, rendre la fréquence et l’expérience suivante.
4. Si la correction est demandée, ajouter le témoin de régression, appliquer le plus petit correctif et rejouer dans les mêmes conditions. Ne pas rallonger les délais ou multiplier les reprises pour masquer la panne.
