# Nuance · Point de reprise

[Plan iOS](Architecture/PLAN_IOS.md) · [Front UX01–15](FRONT.md) · [Priorités produit](ROADMAP.md) · [Tests](TEST_STRATEGY.md) · [Critères de clôture](DEFINITION_OF_DONE.md) · [Historique](HISTORIQUE.md)

## État du développement

La dernière base iOS de cette reprise est le [build interne 28](https://github.com/jsauron/Nuance/actions/runs/52490739052). Les deux claviers ont démarré directement sur le simulateur de livraison. Les PR [59](https://github.com/jsauron/Nuance/pull/59) et [60](https://github.com/jsauron/Nuance/pull/60) concernent le laboratoire. La [recette physique](TESTS.md) reste ouverte.

- **Après le build 27 · étapes 2 à 5.** Le [diagnostic de la relecture locale](AI/LOCAL_PIPELINE.md) sépare bandeau, contexte confirmé, conseil, proposition et sélection. Les contrôles de choix, d’aide, d’attribution et de sélection sont communs aux deux claviers. Les règles repèrent 32/32 messages à relire sur le développement et seulement 1/32 sur le transfert inédit, avec 0/32 fausses alertes sur chaque jeu. Les huit transformations ciblées passent. La couverture lexicale reste insuffisante pour conclure que le clavier comprend des formulations nouvelles.
- **Après le build 28 · [Comparaison sur 48 cas fictifs](AI/SHARED_MODEL_BENCH.md).** Sur Mac, les règles trouvent 0/16 alertes, Apple 3/16 et GPT-5.4 mini 14/16. GPT rend 35/48 décisions justes avant filtrage, contre 17/48 pour Apple. Une seule paire de contexte sur six est résolue par chaque modèle. Règles puis GPT rendent 22 décisions justes, 12 erronées et 14 abstentions. Les deux combinaisons bloquent toutes les variantes. Étudier hors app une transformation contrôlable et des paires inédites avant toute intégration. Aucune communication distante dans le clavier. La vitesse et le remplacement sur iPhone restent à mesurer.

- **Préparation de la phase 2** · [Protocole de fidélité](AI/FIDELITY_PILOT.md). Cinq témoins publics et 40 cas fictifs réservés à part, dont huit paires contextuelles. Valider les annotations avant la comparaison. Aucun changement du filtre ni résultat sur la réserve.

## File de travail

Les phases ordonnent les travaux. Les lots L01 à L08 désignent les modules et les priorités P0 à P3 leur criticité. Les ateliers 01 à 06 fixent les cibles. Ils ne prouvent aucune intégration. Travailler le front avec chaque module, puis le vérifier de bout en bout en phase 6.

| Phase | Lots et état | Condition pour avancer |
| --- | --- | --- |
| 0 · Méthode | L01 et L08. Compétences, guide, matrice UX et CI | Vérifier catalogue, contrôles hors ligne, preuve de démarrage et statut de la PR. |
| 1 · Fondations | L01, L05, L07. Décision et provenance encore couplées au texte, durées de contexte à harmoniser | Vérifier changement de libellé, confirmation, expiration et réponse tardive. Séparer durées locales et rendu hôte. Préparer une [recette courte](TESTS.md#recette-courte). |
| 2 · Fidélité | L06. Les filtres rejettent aussi des variantes potentiellement utiles | Étudier le retrait ciblé d’un détail facultatif. Mesurer acceptations dangereuses, rejets abusifs et abstentions. Aucun changement de refus, aide, négation, date, condition, consentement ou choix actuel. |
| 3 · Contexte | L05. Repères et texte volontaire partiellement intégrés | Tester six tours sans quota par auteur, attribution corrigeable, chronologie, répétition, OCR confirmé, contradictions et isolation. |
| 4 · Détection | L04. Couverture insuffisante sur variantes inédites | Comparer D01–16 et témoins sur familles séparées. Vérifier les omissions et fausses alertes à vitesse de frappe constante. |
| 5 · Option à décider | Laboratoire uniquement | Réexaminer le bénéfice et le coût d’un hybride sur données fictives après les étapes locales. Aucune intégration distante en V1. |
| 6 · Finalisation complète du front | L02, L03, L05 à L07. [Matrice UX](FRONT.md) ouverte | Vérifier app, AZERTY et QWERTY en clair et sombre avec gestes, erreurs et accessibilité. |
| 7 · Qualification | L08. Bêta interne disponible à la date du build 28, recette incomplète | Valider les suites sur la même révision avant envoi interne. Vérifier le traitement Apple et la recette Notes, Messages et WhatsApp avant diffusion élargie. |

Réserver KeyboardViewController.swift à une seule branche. Actualiser les preuves à chaque lot. Garder les résultats de laboratoire, le rendu natif et les mesures sur appareil séparés.
