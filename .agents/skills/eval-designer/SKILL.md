---
name: eval-designer
description: Créer un plan d’annotation, des paires minimales ou un corpus fictif avant mesure. Le calcul des métriques relève de ai-evaluation-scientist.
---

# Conception de corpus

Appliquer [AGENTS.md](../../../AGENTS.md) depuis la racine de Nuance. Utiliser exclusivement des exemples fictifs.

1. Partir de Docs/AI/CONTRASTS_V1.md et du contrat D, C ou R applicable. Définir l’unité, le comportement attendu et les informations que le composant peut réellement recevoir. Ne pas scorer deux intentions invisibles au détecteur.
2. Préparer pour chaque famille un positif, un témoin protégé et un cas ambigu. Consigner identifiant, famille, entrée fictive, contexte autorisé, résultat acceptable, transformations interdites et justification. Garder les étiquettes hors des entrées.
3. Séparer les familles avant paraphrase. Dédupliquer les textes normalisés et les scénarios proches entre développement, historique et évaluation. Ne pas exposer de jeu réservé au réglage. Tout exemple publié pour discussion devient un exemple de développement.
4. Faire annoter à l’aveugle si possible, conserver les désaccords et les cas indécidables. Livrer répartition, lacunes et règles de gel. Ne modifier aucune référence historique pour obtenir une meilleure mesure.
