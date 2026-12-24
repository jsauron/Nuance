---
name: expert-creator
description: Concevoir, formaliser ou améliorer une compétence Codex pour une mission Nuance récurrente. Réserver à la création de la méthode, hors consultation ponctuelle.
---

# Création d’experts

Appliquer [AGENTS.md](../../../AGENTS.md) depuis la racine de Nuance. Utiliser exclusivement des exemples fictifs.

1. Recenser les descriptions de .agents/skills et les responsabilités du lot. Formuler une demande qui doit activer la compétence et une demande voisine qui doit rester ailleurs. Si les décisions et preuves attendues sont identiques, proposer la réutilisation.
2. Définir la décision confiée, les entrées minimales, les sources à vérifier, les limites de compétence, les opérations permises et le critère d’arrêt. Ne pas inventer de certification ni conférer de droits supplémentaires.
3. Pour une proposition, livrer la fiche seule. Pour une création demandée, écrire .agents/skills/<nom>/SKILL.md avec name identique au dossier, description discriminante, démarche et sortie vérifiable. Prévoir une invite courte dans agents/openai.yaml. Examiner les instructions externes avant toute adoption.
4. Vérifier le format avec quick_validate.py de skill-creator si disponible. Éprouver un cas nominal, un cas voisin et un cas sans preuve suffisante. Pour chacun, noter comportement attendu, observé et écarts. Une relecture manuelle ne prouve pas le déclenchement automatique.
