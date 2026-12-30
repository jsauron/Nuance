---
name: nuance-ux-review
description: Préparer ou réaliser la comparaison visuelle et gestuelle de Nuance avec les maquettes UX01 à UX15 avant revue de PR.
---

# Revue UX native

Depuis la racine de Nuance, suivre [AGENTS.md](../../../AGENTS.md) et la [Definition of Done](../../../Docs/DEFINITION_OF_DONE.md) pour les étapes concernées.

1. Relier le diff au lot dans Docs/Architecture/PLAN_IOS.md et choisir les variantes applicables via Docs/Product/Maquettes/README.md. Décrire le chemin de reproduction depuis le repos et chaque état de refus concerné.
2. Suivre Docs/TEST_STRATEGY.md, section Revue visuelle. Aligner largeur, thème et taille de texte. Capturer le même état natif en clair et sombre avec données fictives. Pour un geste, joindre une séquence ou décrire précisément le résultat observé.
3. Vérifier selon le périmètre stabilité du bandeau, cibles tactiles, retour à la frappe, ordre accessible, sélection et annulation. Distinguer les attributs UIKit de la lecture effective par VoiceOver.
4. Produire une ligne par état avec lien maquette, preuve native, SHA, appareil ou simulateur, version iOS, dimensions, écart et décision. Sans capture native, indiquer la comparaison manquante. Lister séparément les essais sur iPhone restants.

Dans la [matrice de finalisation](../../../Docs/FRONT.md), distinguer code présent, preuve native et qualification physique. Pour le remplacement, couvrir aussi les refus et le retour aux touches sans modification.
