# Nuance · Point de reprise

[Plan iOS](Architecture/PLAN_IOS.md) · [Front UX01–15](FRONT.md) · [Priorités produit](ROADMAP.md) · [Tests](TEST_STRATEGY.md) · [Critères de clôture](DEFINITION_OF_DONE.md) · [Historique](HISTORIQUE.md)

## État du développement

**Priorité unique** · [Budget et déclenchement de la bêta personnelle](AI/CLE_IPHONE.md). Le [build 32](https://github.com/jsauron/Nuance/actions/runs/53218131036) a livré la relecture automatique facultative. Ce lot conserve le même accord révocable et ajoute une pause adaptative, un suivi local et trois limites communes à l’app et aux deux claviers. Le budget de 10 $ US par mois UTC inclut les tentatives sans relevé. Les compteurs restent locaux, aucune télémétrie. Revoir sur iPhone la part des réserves, les envois en cours de frappe et le remplacement dans les messageries. Si la relecture est trop fréquente, suspendre les envois depuis le bandeau.

Le [build interne 29](https://github.com/jsauron/Nuance/actions/runs/52927714906) est disponible dans TestFlight, confirmé par Apple. La révision `a347f2e` inclut UX06 à UX10, les deux dispositions et le moteur local. Sur simulateur, 120 tests de l’app, deux parcours d’interface et démarrage direct des deux claviers réussis. La [recette physique](TESTS.md) reste ouverte dans Notes, Messages et WhatsApp. Prévoir la migration au SDK iOS 27 avant avril 2027 (avertissement ITMS-90725).

- **Après le P0 · [24 nouveaux cas fictifs](AI/REWRITE_FRESH.md)** · [Essai de lecture sur iPhone](AI/ESSAI_IPHONE.md). Sur douze reformulations attendues, trois utiles en 2,5 s avec le P0, quatre avec le nouveau mini et quatre avec GPT‑5.4. Les deux hésitations sont clarifiées par GPT‑5.4. Le critère initial de sécurité échoue. Le rejeu corrige les pertes observées sur ces exemples connus. Cette campagne de laboratoire reste distincte du parcours personnel.

- **P0 · [Reformulations OpenAI](AI/REWRITE_P0.md)** · Laboratoire uniquement. Quatre variantes utiles sur douze attendues à la première mesure, deux propositions indues sur douze témoins. Après réglage sur les mêmes cas, cinq utiles et une indue. Un veto supplémentaire écarte cette dernière au rejeu. Le critère initial sur cas inédits a échoué. Conserver les protections iOS. Les clarifications, la fidélité du contexte et les variantes utiles encore bloquées restent prioritaires.

- **Après le build 27 · étapes 2 à 5.** Le [diagnostic de la relecture locale](AI/LOCAL_PIPELINE.md) sépare bandeau, contexte confirmé, conseil, proposition et sélection. Les contrôles de choix, d’aide, d’attribution et de sélection sont communs aux deux claviers. Les règles repèrent 32/32 messages à relire sur le développement et seulement 1/32 sur le transfert inédit, avec 0/32 fausses alertes sur chaque jeu. Les huit transformations ciblées passent. La couverture lexicale reste insuffisante pour conclure que le clavier comprend des formulations nouvelles.
- **Après le build 28 · [Comparaison sur 48 cas fictifs](AI/SHARED_MODEL_BENCH.md).** Sur Mac, les règles trouvent 0/16 alertes, Apple 3/16 et GPT-5.4 mini 14/16. GPT rend 35/48 décisions justes avant filtrage, contre 17/48 pour Apple. Une seule paire de contexte sur six est résolue par chaque modèle. Règles puis GPT rendent 22 décisions justes, 12 erronées et 14 abstentions. Les deux combinaisons bloquent toutes les variantes. Étudier hors app une transformation contrôlable et des paires inédites avant toute intégration. Aucune communication distante dans le clavier. La vitesse et le remplacement sur iPhone restent à mesurer.

- **Phase 0 · Méthode** · [PR 62](https://github.com/jsauron/Nuance/pull/62). Catalogue de 21 compétences, point de reprise et [matrice des 15 parcours](FRONT.md). Les contrôles hors ligne incluent les deux outils de laboratoire. La livraison exige un démarrage direct des deux dispositions.
- **Phase 1 · Fondations** · Actions, sujet et origine explicites dans le moteur. Les textes d’affichage ne décident plus de la carte. Le décodage de l’ancien format de réponse Apple reste à l’entrée du moteur. Même durée de contexte et même lecture des auteurs dans l’essai et les deux claviers. Aperçu à confirmer dans l’essai, extrait utilisé une fois, révision des imports et résultats vérifiée. Le [banc de temps](TEST_STRATEGY.md#contrôles-qualité) sépare signal et relecture. Les 48 cas connus servent au contrôle de stabilité du chemin local. Ce lot ne vise aucun gain de détection.
- **Phase 2 · Premier essai de fidélité terminé** · [Mesure sur 40 cas fictifs](AI/FIDELITY_PILOT.md#première-mesure-sur-la-réserve-v1). Contrôle actuel et règle candidate refusent tout, dont 16 retraits utiles. Aucune des huit paires résolue. Expérience écartée, sans modification de l’app. Réserve désormais connue, deuxième lecture IA sans validation humaine.

- **Phase 2 bis · [Fonction du détail retiré](AI/PURPOSE_TRIAL.md)** · Sur 40 nouveaux cas, le candidat local bloque 16 retraits utiles sur 16. Avec Apple sur Mac, un retrait utile et un incertain passent, tous deux hors délai. Deuxième expérience écartée du clavier.

- **Interface en parallèle de la phase 2 · [UX06 à UX08](FRONT.md#conseil-et-remplacement--ux06-à-ux08)** · Conseil ciblé, extrait vérifié, contrôle des tours confirmés, présentation des variantes, guidage de sélection et resélection pour annuler. La [PR 64](https://github.com/jsauron/Nuance/pull/64) reste isolée du clavier. Les contrôles locaux portent sur les règles et la sélection. Les preuves natives sont à lire dans la PR d’interface. Navigation réelle, vitesse et annulation en messagerie à qualifier sur iPhone.

- **Phase 3 · [Contexte, UX09 et UX10](FRONT.md#repères-et-extrait--ux09-et-ux10)** · Six tours confirmés au total et sans quota par auteur. Corrections avant analyse et rupture après masquage. La relecture distingue une demande de détail, de répétition, de réduction et de reformulation. Une question directe peut évoluer uniquement si la demande concerne le bon tour. Clarifier peut déplacer une condition sans l’effacer. Les cas ciblés passent localement. La preuve native est à lire dans la PR. Aucune généralisation établie sur le langage libre.

## File de travail

Les phases ordonnent les travaux. Les lots L01 à L08 désignent les modules et les priorités P0 à P3 leur criticité. Les ateliers 01 à 06 fixent les cibles. Ils ne prouvent aucune intégration. Travailler le front avec chaque module, puis le vérifier de bout en bout en phase 6.

| Phase | Lots et état | Condition pour avancer |
| --- | --- | --- |
| 0 · Méthode | L01 et L08. Méthode et CI intégrées | Maintenir le démarrage direct des deux claviers vérifié sur le build 29. |
| 1 · Fondations | L01, L05, L07. Contrats, session temporaire et mesures locales en place | Effectuer la [recette courte](TESTS.md#recette-courte) sur un build qui contient ces changements. Mesurer frappe, alerte, proposition et remplacement dans chaque hôte. |
| 2 · Fidélité | L06. Deux expériences écartées. Le blocage des propositions utiles reste ouvert | Mesurer séparément le découpage, la résolution des référents et la fidélité sur de nouvelles familles relues. Préserver refus, aide, négation, date, condition, consentement et choix actuel. |
| 3 · Contexte | L05. Repères, aperçu et chronologie intégrés sur les formes couvertes | Vérifier l’import de captures, les interruptions et l’isolation en messagerie sur iPhone. Évaluer les changements de sujet et demandes implicites sur des échanges inédits. |
| 4 · Détection | L04. Couverture insuffisante sur variantes inédites | Comparer D01–16 et témoins sur familles séparées. Vérifier les omissions et fausses alertes à vitesse de frappe constante. |
| 5 · Bêta interne volontaire | Clé personnelle sur iPhone | Valider la relecture sur appareil et la fidélité sur un échantillon indépendant. Garder la V1 standard locale. Hébergement ultérieur à décider. |
| 6 · Finalisation complète du front | L02, L03, L05 à L07. [Matrice UX](FRONT.md) ouverte | Vérifier app, AZERTY et QWERTY en clair et sombre avec gestes, erreurs et accessibilité. |
| 7 · Qualification | L08. Bêta interne 30 disponible, recette incomplète | Valider les suites sur la même révision avant envoi interne. Vérifier le traitement Apple et la recette Notes, Messages et WhatsApp avant diffusion élargie. |

Réserver KeyboardViewController.swift à une seule branche. Actualiser les preuves à chaque lot. Garder les résultats de laboratoire, le rendu natif et les mesures sur appareil séparés.
