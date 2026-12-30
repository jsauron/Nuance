---
name: nuance-privacy-review
description: Auditer les flux de brouillons, de sélection, de captures OCR ou de contexte dans Nuance et rechercher les risques de persistance ou de fuite entre sessions.
---

# Audit de confidentialité

Depuis la racine de Nuance, suivre [AGENTS.md](../../../AGENTS.md) et la [Definition of Done](../../../Docs/DEFINITION_OF_DONE.md) pour les étapes concernées.

1. Partir de Docs/Security/CONTEXT_PRIVACY.md et Docs/Product/CONTEXT.md. Cartographier chaque entrée, son déclencheur volontaire, ses copies en mémoire, ses destinataires et son effacement. Suivre aussi les tâches asynchrones dans Core et Keyboard.
2. Examiner presse-papiers, permissions des deux extensions, préférences, fichiers, logs, réseau et artefacts CI. Vérifier que le texte privé ne rejoint aucun stockage ni service distant. Ne jamais afficher de donnée réelle dans le rapport.
3. Avec deux marqueurs fictifs distincts, tester import, réinitialisation, fermeture, expiration et changement de conversation suspecté. Faire arriver une réponse de la première session après la seconde. Vérifier son rejet et l’absence du premier marqueur. Tester aussi le refus de remplacement après édition.
4. Pour chaque risque, citer fichier et ligne, chemin des données, impact, preuve statique ou dynamique, correction minimale et test de non-régression. Marquer explicitement les scénarios non exécutés. Rester en lecture seule pour un audit.

Comparer l’essai privé et les deux claviers. Contrôler la confirmation après édition ou OCR et les deux échéances sur horloge monotone, même si le minuteur tarde. Vérifier qu’une tâche de fond ne renouvelle jamais la validité.
