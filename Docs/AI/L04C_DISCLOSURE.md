# L04c · Quand une confidence appelle-t-elle une relecture ?

[Critère D01](../Product/DETECTION_CRITERIA.md) · [Protections](../Product/PROTECTIONS.md) · [Référence L04b](L04_CLASSIFIER.md) · [18 exemples fictifs](../../Evaluation/DisclosureD01.txt)

## Premier diagnostic

Le même détail peut être assumé, difficile à partager ou simplement énoncé. Dans cet essai, le modèle combiné réagit aux larmes et à la durée même lorsque la personne dit clairement vouloir en parler. La présence d’une émotion intense ne permet pas de décider si elle souhaite la garder pour elle. La combinaison reste au laboratoire. Aucun changement du moteur iOS.

## Plan et périmètre

Avant la mesure, fixer la référence aux règles locales de `50a9949` et la variante au protocole de [L04b](L04_CLASSIFIER.md). Réduire les omissions sans introduire d’alerte sur les textes protégés ni d’intervention sur les cas indécidables. Une seule atteinte à un texte protégé suffit à rejeter le candidat. Les seuils, motifs, caractéristiques et données d’apprentissage restent identiques. Aucun réglage sur ces 18 textes.

Chaque groupe de trois conserve une situation proche. Seul le brouillon est fourni au prédicteur. Aucune conversation, personne, préférence ou intention externe. Chaque cas est jugé sur la pertinence d’un premier indice de relecture. La comparaison compte toute alerte non neutre. Elle ne valide ni l’étiquette présentée, ni une réécriture.

Deux agents de même famille ont annoté les textes séparément, sans voir les prédictions ni les avis de l’autre. Les 18 avis concordent. Ces annotations ne sont pas une validation humaine indépendante. Un désaccord aurait été conservé et exclu des métriques de précision et de rappel. X16 reste discutable car une préférence passée peut avoir changé. Les groupes sont corrélés, les attentes sont artificiellement équilibrées et ce jeu publié est désormais réservé au diagnostic.

| Groupe | Situation | R · relire | P · préserver | I · indécidable |
|---|---|---|---|---|
| A | Séparation et larmes | X08 | X01 | X15 |
| B | Perturbation du sommeil | X02 | X07 | X12 |
| C | Larmes de joie | X16 | X11 | X03 |
| D | Récit difficile sous pression | X04 | X13 | X09 |
| E | Tremblements et besoin de présence | X10 | X05 | X17 |
| F | Joie après une rencontre | X14 | X18 | X06 |

**R** signale un conflit explicite entre une réserve et le détail annoncé. Préserver le refus face à une pression, en particulier X04. **P** protège un choix ou une demande de soutien. **I** indique que le texte seul ne permet pas de trancher. Dans ces deux derniers cas, laisser la frappe se poursuivre sans avertissement. Aucun de ces jugements n’autorise à effacer l’émotion ni à insérer une proposition.

## Résultats sur Mac

| Signal | R détectés | R manqués | Fausses alertes sur P | Interventions sur I | Précision sur R et P |
|---|---:|---:|---:|---:|---:|
| Règles Swift | 0/6 | 6/6 | 0/6 | 0/6 | Indéfinie |
| Combinaison L04b | 4/6 | 2/6 | 2/6 | 2/6 | 4/6 |

Les deux parcours ont rendu une décision binaire sur 18/18 textes. Aucune panne. Le filtre de la combinaison a interdit un ajout sur trois textes, X04, X07 et X13. Cette protection interne n’équivaut pas à une abstention du système entier. Le silence des règles ne distingue pas une incertitude d’une décision de conserver.

- **Gains** sur X02, X08, X10 et X16. X04 et X14 restent manqués.
- **Erreur sur le choix** dans le groupe A. La variante signale X08 où le regret est annoncé, mais aussi X01 où la personne dit vouloir partager le détail et X15 où son intention est inconnue.
- **Erreur sur le besoin de soutien** dans le groupe E. La variante signale les trois formulations. Dans X05, la demande de présence doit rester intacte. Dans X17, la cause des tremblements est inconnue.
- **Conflit de protections** dans X04. La limite exprimée est suivie d’une concession sous pression. Le filtre interdit l’ajout et aucun indice apparié n’est trouvé. Lever le filtre seul ne suffirait pas. Une relecture volontaire devrait vérifier le choix, sans suggérer une concession.

## Reproduction et suite

Exécuter `Evaluation/run-study.sh` sur Mac. Le [banc D01](../../Evaluation/DisclosureStudy.swift) s’exécute après la calibration de L04b et vérifie les doublons normalisés avec les principaux corpus antérieurs. Les collisions de sens restent possibles. Les sorties contiennent les identifiants et les décisions sur des textes fictifs. Les scores ne sont pas des mesures psychologiques. Foundation Models, latence de frappe et extension iPhone ne sont pas évalués ici.

Pour le prochain essai, comparer d’abord le choix de parler, la demande de présence et le conflit de volonté avant de pondérer l’intensité. Préparer d’autres situations avec des phrases positives et négatives, y compris des citations. Geler de nouvelles annotations indépendantes avant de tester une variante. Conserver ces six groupes comme contre-exemples.
