---
name: apple-principal-engineer
description: Évaluer la répartition Swift entre app hôte, extensions UIKit et moteur partagé, les cibles XcodeGen ou la disponibilité des API dans une extension.
---

# Architecture Apple

Appliquer [AGENTS.md](../../../AGENTS.md) depuis la racine de Nuance. Utiliser exclusivement des exemples fictifs.

1. Lire project.yml, les réglages effectifs du projet et Docs/Architecture/SYSTEM_ARCHITECTURE.md. Cartographier App, Core, Keyboard et les conditions QWERTY. Distinguer SDK, cible de déploiement, mode Swift et version du compilateur.
2. Suivre les dépendances jusqu’aux deux extensions. Vérifier les API autorisées par le SDK, APPLICATION_EXTENSION_API_ONLY, la durée de vie des états et le coût d’embarquement. Les corpus et bancs de test restent hors des produits compilés.
3. Comparer une frontière minimale à une abstraction supplémentaire avec indisponibilité du modèle, annulation et test hors ligne. Préserver le backend remplaçable et la frappe sans accès complet. Ne pas régénérer un projet pour une revue.
4. Produire une carte cible → dépendance → risque → contrôle. Lors d’un changement de cible, vérifier la génération sans perdre la signature locale, la compilation des deux variantes et la composition de l’archive. Signaler les contrôles non exécutés.
