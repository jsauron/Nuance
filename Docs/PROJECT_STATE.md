# Nuance · Point de reprise

[Plan par lot](Architecture/PLAN_IOS.md) · [Stratégie de tests](TEST_STRATEGY.md) · [Décisions produit](Product/VISION.md) · [Objectifs de performance](Performance/PERFORMANCE_ARCHITECTURE.md)

## État vérifié à la mise en place des lots

- [Accueil et guide](https://github.com/jsauron/Nuance/pull/13), [séparation des suites](https://github.com/jsauron/Nuance/pull/14) et [apostrophe AZERTY](https://github.com/jsauron/Nuance/pull/16) intégrés.
- [Sélection des dispositions](https://github.com/jsauron/Nuance/pull/15) réussie sur un simulateur après des échecs intermittents. Vérifier sur iPhone physique. Aucun résultat de simulateur ne mesure la vitesse de frappe réelle.
- Les spécifications des ateliers ne constituent pas une implémentation. La référence de régression utilise des cas fictifs connus. La qualité sur des cas inédits et la disponibilité réelle de Foundation Models dans les extensions restent à établir.
- Aucun modèle distant en V1. Aucun texte utilisateur dans les jeux de tests, les journaux ou les artefacts.

## File de travail

| Lot | Périmètre et propriétaire du code | Prérequis | Preuve attendue |
|---|---|---|---|
| L01 | Infrastructure, scripts, contrats du moteur | [CI par lots et contrats séparés](https://github.com/jsauron/Nuance/pull/18) | Matrice par PR, référence locale et invariants de séparation |
| L02 | Clavier, saisie et gestes | Base P0.2a | P0.2b, deux pouces, erreurs et p95 sur appareil |
| L03 | Design et accessibilité | Géométrie stabilisée en L02 | UX15 en clair et sombre, VoiceOver, texte agrandi |
| L04 | Détection | L01 | D01–D16, faux positifs et omissions sur jeu indépendant |
| L05 | Contexte | Contrats L01 | C01–C12, effacement, attribution et isolation des sessions |
| L06 | Rédaction | L04 et L05 | R01–R12, fidélité, abstention et contre-exemples |
| L07 | Orchestration et performance | L04–L06 | Annulation, source réelle, budgets P01–P12 |
| L08 | Intégration | L02–L07 | Recette physique et contrôles de livraison |

L02 couvre les gestes qui se chevauchent, la complétion et les tests synthétiques. Le p95 sur iPhone reste à mesurer. Travail indépendant en cours, préparation des contrastes D01–D16. Réserver KeyboardViewController.swift à une seule branche à la fois. Préparer les nouveaux cas de Nuance Lab sans retoucher les règles sur le jeu indépendant. Mettre à jour les preuves et les blocages à chaque fin de lot.
