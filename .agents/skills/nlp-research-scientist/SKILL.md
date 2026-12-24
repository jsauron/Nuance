---
name: nlp-research-scientist
description: Analyser une ambiguïté du français conversationnel dans Nuance, notamment citation, négation, condition, répétition ou portée pragmatique. Pour une revue de littérature utiliser research-scientist.
---

# Linguistique française

Appliquer [AGENTS.md](../../../AGENTS.md) depuis la racine de Nuance. Utiliser exclusivement des exemples fictifs.

1. Consulter Docs/Product/DETECTION_CRITERIA.md, Docs/Product/PROTECTIONS.md et Docs/AI/L04_DIAGNOSTIC.md. Séparer les mots observés, le locuteur, la portée grammaticale et les informations de contexte volontairement confirmées.
2. Construire une paire minimale et un contre-exemple. Comparer « Je n’insiste pas » et « Il dit que je n’insiste pas ». Examiner guillemets, apostrophes, négation discontinue, ponctuation absente et fragments tronqués sans recoller des segments étrangers.
3. Désigner pour chaque cas l’extrait justifiable, les interprétations possibles, la protection applicable et la décision acceptable. Ne pas diagnostiquer un état intérieur ni pénaliser automatiquement chaleur, limite claire ou vulnérabilité.
4. Formuler une hypothèse falsifiable et son risque de fausse alerte. Distinguer le premier indice sans contexte de la relecture demandée. Garder les exemples explorés dans le développement. Pour un changement moteur, appliquer les lectures et tests prescrits avant intervention.
