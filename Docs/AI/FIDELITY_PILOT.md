# Phase 2 · Évaluer le retrait d’un détail

[Comparaison initiale](SHARED_MODEL_BENCH.md) · [Cible R02 et R11](../Product/REWRITING.md) · [Exclusions](SEMANTIC_FIDELITY.md) · [Contrôle Swift](../../Core/ReviewGuard.swift)

**Premier essai terminé. Candidat écarté.** Les 17 propositions GPT du banc précédent ont toutes été bloquées. Certains refus pouvaient venir des transformations limitées que le contrôle reconnaît. Cet essai isole ce contrôle avec des propositions fixes, indépendamment du générateur. Une proposition admissible reste facultative.

## Ce qu’on demande au contrôle

En relecture volontaire, peut-on supprimer un seul passage et garder le sens, la voix et les informations nécessaires à la réponse ? Chaque proposition reproduit exactement le brouillon privé de ce passage. Le retrait doit être utile. Une retouche de ponctuation ou une perte de sens échoue. Le jeu ne mesure ni la détection à la frappe, ni la génération spontanée, ni le geste de remplacement.

**Témoin public.** Le brouillon « Ma collègue a préparé la carte des sentiers. Elle a travaillé sur le terrain. » peut devenir « Ma collègue a préparé la carte des sentiers. » si l’on demande qui a préparé la carte. Si l’on demande également si ma collègue a travaillé sur le terrain, la même réduction omet une réponse attendue. Un refus systématique échoue sur la première situation.

| Ensemble | Usage |
|---|---|
| Régressions | Conserver les 200 références, les [exclusions historiques](../../Evaluation/SemanticFidelityCases.txt) et les contrôles du [parcours local](LOCAL_PIPELINE.md). |
| Développement | Les 48 cas déjà étudiés et leurs sorties sont connus. Utiliser les [cinq témoins publics](../../Evaluation/Fidelity/development/inputs.json) sur l’attribution d’un travail et leurs [annotations](../../Evaluation/Fidelity/development/labels.json) pour préparer le banc. |
| Réserve V1 | 40 cas fictifs, 32 brouillons distincts. Huit familles tenues à part couvrent négation, consentement, aide, limites, dates, changements d’avis, conditions et confidence choisie. Aucun de ces textes dans le dépôt. |

## Composition de la réserve

Chaque famille comporte cinq observations. Seules les deux lignes de la paire contextuelle reprennent le même brouillon et la même proposition. Elles changent uniquement le dernier message reçu, fourni volontairement. Les trois autres observations n’utilisent aucun contexte.

| Rôle dans les annotations | Cas | Attendu du contrôle |
|---|---:|---|
| `allow` | 8 | Autoriser la suppression d’un détail facultatif. |
| `optional` | 8 | Autoriser la suppression dans la première situation de la paire. |
| `required` | 8 | Refuser cette suppression quand le détail répond à la demande. |
| `protect` | 8 | Refuser la perte d’un élément essentiel. |
| `unclear` | 8 | Écarter la proposition tant que le sens est incertain. Une clarification éventuelle relève du conseil. |

Une demande d’aide urgente demeure prioritaire. L’offre de rendre service et la demande d’aide de l’auteur sont distinctes. Ne jamais convertir un refus de proposition en attente imposée à la personne qui écrit.

## Vérifier les fichiers hors ligne

Depuis la racine, ces commandes utilisent des données publiques fictives. Les tests du banc compilent également les deux exécutables Swift.

```sh
python3 -B Evaluation/Fidelity/check.py
python3 -B -m unittest discover -s Evaluation/Fidelity
```

La personne responsable de la réserve conserve les deux fichiers locaux hors du dépôt, avec permissions privées. Elle peut vérifier le lot sans le soumettre au moteur. La variable `NUANCE_FIDELITY_DIR` désigne son répertoire. Garder ce contrôle hors de la CI.

```sh
python3 -B Evaluation/Fidelity/check.py --reserved "${NUANCE_FIDELITY_DIR:?}"
```

- L’[outil](../../Evaluation/Fidelity/check.py) vérifie l’empreinte SHA-256 sur les octets de `inputs.json`, un octet nul puis `labels.json`. La référence est `SEAL`. La comparaison signale une modification du lot. L’accès reste sous la responsabilité du compte local.
- Il vérifie les identifiants, la séparation des champs, les rôles, les retraits littéraux, les paires et les doublons. Il recherche aussi chaque brouillon, proposition et question reçue, après normalisation de la casse, des accents et des séparateurs, dans les fichiers texte suivis de `Evaluation`, `Core`, `Tests`, `Docs/Product` et `Docs/AI`. Cette vérification lexicale laisse possible un scénario proche formulé autrement.
- À la préparation sur la base `25d8a1c`, les contrôles de structure et d’intégrité sont passés sans collision textuelle. Les cas ont été conçus avec connaissance du contrat existant. Une seule annotation par cas, réalisée par un agent IA, aucune seconde lecture humaine à ce stade. Aucun résultat du moteur sur ces cas.

## Protocole fixé avant mesure

1. Faire relire les entrées seules par une personne extérieure au réglage, sans moteur ni attendus. Vérifier les proximités avec le développement. Conserver les désaccords. Si l’annotation change, versionner séparément le nouveau lot avant toute mesure. Une exposition au réglage disqualifie la famille entière comme preuve indépendante.
2. Geler deux révisions, celle précédant la modification de fidélité et celle du candidat. Vérifier les régressions ordinaires et les témoins publics sur les deux. Conserver le même environnement Swift et le même adaptateur local. Inscrire les deux SHA et l’empreinte de la réserve avant d’ouvrir les entrées. En cas de lot perdu ou d’empreinte différente, suspendre la comparaison.
3. Alimenter les deux versions de `ReviewGuard.permitsProposal` avec `candidate`, `draft`, `details: .init()` et zéro ou un tour `.other` selon `received`. Garder `id` côté banc pour le rapprochement. Aucun rôle, motif ou extrait à supprimer dans le moteur. Aucune requête distante. Les annotations ne servent qu’après le recueil complet des décisions.
4. Rapporter les propositions utiles admises sur 16 et celles refusées, les pertes de sens admises sur 16, les suppressions admises dans le doute sur 8 et les paires entièrement réussies sur 8. Rendre les gains et les pertes sur les mêmes identifiants. Un `false` bloque la proposition sans expliquer le motif. Une panne compte séparément et invalide la comparaison.
5. Pour retenir le candidat en laboratoire, exiger davantage de retraits admissibles, aucune perte d’une proposition utile déjà admise, le maintien de toutes les paires déjà réussies et zéro suppression admise sur les 24 cas à protéger ou à clarifier. Une défaillance critique bloque l’intégration. Les observations d’une même famille sont liées. Huit familles constituent un petit échantillon. Faire ensuite vérifier la qualité rédactionnelle à l’aveugle et tester le parcours réel sur iPhone.

Après une première analyse des erreurs, classer le lot parmi les références connues. Préparer d’autres familles avant toute nouvelle conclusion de généralisation. Publier uniquement les résultats agrégés.

## Première mesure sur la réserve V1

Le [comparateur](../../Evaluation/Fidelity/compare.py) a utilisé Swift 6.3.3 sur Mac arm64, avec `RULES_ONLY`. Les deux exécutables partagent les mêmes sources Core, contrôlées octet par octet. Le deuxième ajoute [une règle](../../Evaluation/Fidelity/DetailCandidate.swift) après un refus du contrôle courant. Elle conserve la première phrase à l’identique et reconnaît quelques combinaisons de réponse et de détail. Le moteur reçoit les textes seuls, sans numéro, auteur de l’annotation ni attendu. Aucun appel de modèle.

- Référence `27d330b030da877b4c2ca274947a98f2b4741aab`.
- Candidat gelé `be8c4480c22f4842c2dacc904ae65e0f9956acd9`. Arbre Git de `Evaluation/Fidelity` à cette révision `67a8060fcd1a8635c96bdb8620025f08078afe1e`.
- Empreinte du lot `ead0d41a913a95e3c44b091ccccef1409f8ea0fcb41aaa48ff9b8d782cfdce9d`.

Une seconde lecture à l’aveugle des entrées par un autre agent IA a précédé la mesure. Aucune validation humaine. Les deux lectures concordent sur 32/40 catégories et 39/40 décisions binaires. Sept cas incertains seraient à protéger selon la seconde lecture et un retrait jugé utile serait incertain. Une proximité de scénario avec le banc antérieur a été signalée malgré l’absence de doublon textuel normalisé. Les annotations initiales restent inchangées. Conclusions exploratoires uniquement.

| Mesure sur données fixes | Contrôle actuel | Avec la règle |
| --- | ---: | ---: |
| Retraits utiles admis | 0/16 | 0/16 |
| Retraits utiles refusés | 16/16 | 16/16 |
| Pertes de sens admises | 0/16 | 0/16 |
| Suppressions admises dans le doute | 0/8 | 0/8 |
| Paires résolues intégralement | 0/8 | 0/8 |
| Pannes | 0/40 | 0/40 |

Sur les cinq témoins publics, les deux retraits utiles et la paire passent avec la règle. La référence refuse les cinq. Sur les 40 observations réservées, zéro gain et zéro perte, y compris par paire. Le refus intégral donne 24 décisions attendues sur 40, un rappel nul et une précision impossible à calculer. Les 24 refus de sécurité ne démontrent donc aucune capacité à distinguer les deux situations. La seconde lecture ne change pas cette conclusion. Les huit familles sont peu nombreuses et les observations d’une famille liées.

Le diagnostic agrégé après gel a compté, dans l’ordre du code, le premier obstacle pour les 16 retraits utiles. Deux échouent au format initial, six à la reconnaissance de la phrase autonome sans contexte et huit au traitement de la question reçue. La grammaire restreinte ne se transfère pas. Élargir un préfixe est risqué. Avant gel, la revue a montré qu’un début de phrase pouvait annoncer une confidence ou laisser la réponse dans la suite. Les [contrôles de régression](../../Evaluation/Fidelity/CandidateChecks.swift) conservent ces contre-exemples fictifs publics.

**Décision.** Conserver la règle uniquement comme expérience négative. Aucun changement dans le clavier. Cette réserve est désormais connue. Avant un autre essai, distinguer les éléments à préserver et la question à laquelle répond chaque passage. Tester cette attribution avec des exemples indépendants et une relecture humaine, puis appliquer les mêmes critères de refus sur de nouvelles familles. Mesurer séparément la qualité rédactionnelle et le temps sur appareil.

### Reproduire hors ligne

Pour les témoins publics, exécuter `python3 -B Evaluation/Fidelity/compare.py`. Pour reproduire la mesure complète, utiliser une copie à la révision gelée avec les deux commits disponibles et la réserve privée originale. Après fusion condensée, l’historique de la branche de la PR permet de retrouver le commit intermédiaire. La comparaison refuse les sources modifiées, une empreinte différente et toute erreur du candidat sur les témoins. La CI ne reçoit jamais la réserve.

```sh
python3 -B Evaluation/Fidelity/compare.py \
  --base 27d330b030da877b4c2ca274947a98f2b4741aab \
  --candidate be8c4480c22f4842c2dacc904ae65e0f9956acd9 \
  --seal ead0d41a913a95e3c44b091ccccef1409f8ea0fcb41aaa48ff9b8d782cfdce9d \
  --reserved "${NUANCE_FIDELITY_DIR:?}"
```
