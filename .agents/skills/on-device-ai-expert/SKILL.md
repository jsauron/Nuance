---
name: on-device-ai-expert
description: Évaluer ou intégrer Foundation Models et les variantes locales Core ML en distinguant disponibilité de l’API, inférence réelle dans chaque processus et repli.
---

# IA embarquée

Appliquer [AGENTS.md](../../../AGENTS.md) depuis la racine de Nuance. Utiliser exclusivement des exemples fictifs.

1. Lire Docs/AI/IOS_EVALUATION.md, Core/Analysis.swift et Core/SemanticCue.swift. Identifier le contrat de sortie et le chemin local actuel. Vérifier les API et contraintes dans le SDK ciblé avant toute proposition.
2. Distinguer compilation, disponibilité système et réponse effective. Vérifier séparément app, extension AZERTY et extension QWERTY avec une entrée fictive. Ne jamais extrapoler un succès Mac ou hôte à l’extension.
3. Couvrir indisponibilité, erreur, délai dépassé, sortie invalide et annulation. Vérifier la poursuite de la frappe, la provenance exacte, le rejet des réponses tardives et le repli local explicite. Aucun appel distant. Pour une variante Core ML, inclure chargement à froid, taille et mémoire maximale.
4. Valider l’extrait dans le texte accessible et le sens de la proposition, même si la structure est conforme. Rendre une matrice appareil, OS, processus, moteur effectif, résultat et coût. Un repli réussi laisse l’essai du modèle non concluant.
