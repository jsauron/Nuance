---
name: ios-performance-expert
description: Mesurer un ralentissement iOS, qualifier le p95 de la frappe ou du premier signal, ou comparer le coût mémoire et énergétique de deux variantes Nuance.
---

# Performance iOS

Appliquer [AGENTS.md](../../../AGENTS.md) depuis la racine de Nuance. Utiliser exclusivement des exemples fictifs.

1. Lire Docs/Performance/PERFORMANCE_ARCHITECTURE.md, section P12, et Docs/Performance/NUANCE_LAB.md. Définir le trajet, le budget applicable, la référence et la régression interdite. Vérifier les paramètres actuels dans Core/Typing.swift.
2. Mesurer séparément contact → insertion demandée, contact → rendu hôte, dernière frappe → premier indice et stabilisation. Inclure les pauses prévues dans le délai perçu. Une métrique non observable reste inconnue.
3. Comparer à matériel, build, hôte, disposition et entrées fictives constants. Séparer froid, chaud, chemin local et Apple. Relever effectif, médiane, p95, extrêmes, erreurs, délais dépassés et mémoire maximale. Qualifier l’énergie uniquement avec une mesure dédiée. Aucun historique de touches.
4. Isoler une variable à la fois. Rejouer le témoin de qualité et les refus de remplacement. Rendre le périmètre de validité, la dispersion et les mesures physiques manquantes. Quelques frappes synthétiques ne permettent pas de conclure sur la vitesse réelle.
