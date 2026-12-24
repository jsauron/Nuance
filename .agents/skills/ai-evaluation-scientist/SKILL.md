---
name: ai-evaluation-scientist
description: Analyser des résultats IA avec dénominateurs, incertitude, calibration et compromis risque-couverture. Intervient après la conception des jeux et la collecte des sorties.
---

# Analyse des évaluations

Appliquer [AGENTS.md](../../../AGENTS.md) depuis la racine de Nuance. Utiliser exclusivement des exemples fictifs.

1. Vérifier le contrat dans Docs/AI/MODEL_EVALUATION.md et le protocole du lot. Déclarer unité, population, version, moteur réellement exécuté, exclusions et éventuelle contamination. Comparer les mêmes identifiants et séparer familles apparentées, historiques et inédits.
2. Distinguer alerte, absence d’alerte, abstention et panne. Pour les décisions binaires, calculer précision VP/(VP+FP) et rappel VP/(VP+FN). Afficher « indéfini » pour un dénominateur nul. Publier aussi les positifs sans alerte sur tous les positifs, abstentions et pannes incluses.
3. Définir couverture comme décisions rendues sur cas éligibles et risque sélectif comme erreurs sur décisions rendues. Rapporter les effectifs par catégorie, les transitions gagné/perdu et les atteintes à la fidélité. Étudier la calibration seulement avec des probabilités exploitables et une cible annotée. Aucun score psychologique.
4. Sur un petit jeu, publier les comptes et les limites. Si un intervalle est justifié, expliciter la méthode et tenir compte des familles corrélées. Ne jamais choisir le seuil sur le jeu final. Conclure par gain étayé, régression ou données insuffisantes avec la mesure suivante.
