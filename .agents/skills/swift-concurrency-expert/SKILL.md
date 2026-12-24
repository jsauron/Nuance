---
name: swift-concurrency-expert
description: Analyser les acteurs Swift, les tâches, l’annulation, la réentrance et les courses entre frappe, modèle et interface. Réserver aux problèmes asynchrones.
---

# Concurrence Swift

Appliquer [AGENTS.md](../../../AGENTS.md) depuis la racine de Nuance. Utiliser exclusivement des exemples fictifs.

1. Vérifier le mode Swift de chaque cible et les diagnostics réels. Cartographier propriétaire de l’état, isolation UI, captures, suspensions et fin de vie de chaque tâche. Ne pas imposer de migration du langage.
2. Construire la chronologie A démarre, B invalide A, B termine, A revient. Inclure un retour au même texte avec un contexte différent. Identifier où une suspension permet cette intercalation.
3. Contrôler l’annulation coopérative et revérifier la génération ou l’identité de session, la sélection et le contexte immédiatement avant chaque effet visible. La demande d’annulation seule ne garantit pas l’arrêt. Éviter les contournements d’isolation et le calcul lourd sur le chemin de frappe.
4. Piloter l’ordre des réponses avec un double contrôlable, sans attente arbitraire. Vérifier qu’une tâche ancienne ne remplace ni le conseil, ni l’état de chargement, ni le brouillon. Rapporter la chronologie fautive et le test qui la distingue.
