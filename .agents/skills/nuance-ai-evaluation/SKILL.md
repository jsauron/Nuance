---
name: nuance-ai-evaluation
description: Évaluer une règle, un modèle ou un seuil de détection, de contexte ou de reformulation dans Nuance Lab. Utiliser pour comparer les erreurs et décider du maintien d’une variante.
---

# Évaluation IA

Depuis la racine de Nuance, suivre [AGENTS.md](../../../AGENTS.md) et la [Definition of Done](../../../Docs/DEFINITION_OF_DONE.md) pour les étapes concernées.

1. Lire Docs/AI/IOS_EVALUATION.md et les critères D, C ou R du lot. Pour L04, consulter Docs/AI/L04_DIAGNOSTIC.md et Docs/AI/CONTRASTS_V1.md. Définir avant mesure la référence, la variante, le critère de progrès et les régressions bloquantes.
2. Réserver Evaluation/DetectionDevV1.txt aux ajustements. Conserver les 200 cas historiques pour la non-régression. Garder les cas indépendants hors du réglage. Signaler toute exposition préalable et ne jamais annoncer de généralisation sur les seuls cas connus.
3. Comparer sur les mêmes exemples, versions et conditions. Exécuter Scripts/validate.sh rules puis full à la clôture. Identifier le moteur réellement exécuté, les replis et l’environnement. Si Apple est indisponible, marquer la comparaison Apple non mesurée.
4. Pour la détection, compter fausses alertes, omissions et abstentions par catégorie avec dénominateurs. Pour la rédaction, contrôler négation, chiffres, limites, consentement et vulnérabilité légitime. Pour le contexte, isoler les inversions de locuteur et les instructions incorporées.
5. Livrer un tableau référence/variante, deux erreurs contrastées si disponibles, les limites de l’échantillon et une recommandation motivée. Préserver tout échec observé.

Pour toute reformulation, distinguer candidat absent, rejet de format, rejet de fidélité et refus d’écriture. Mesurer aussi les retraits légitimes bloqués. Les 48 cas de ModelBench ont déjà été examinés. Pour toute mesure distante, vérifier une autorisation spécifique à la campagne fictive et exclure les secrets des fichiers et sorties. Aucune requête payante en CI.
