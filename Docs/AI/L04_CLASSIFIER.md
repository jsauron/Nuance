# L04 · Quel premier signal garder dans le clavier ?

[Diagnostic précédent](L04_DIAGNOSTIC.md) · [Critères de détection](../Product/DETECTION_CRITERIA.md) · [Protections](../Product/PROTECTIONS.md) · [Objectifs iOS](IOS_EVALUATION.md)

## Décision

Garder les règles Swift avec la correction des citations de [L04a](https://github.com/jsauron/Nuance/pull/25). Écarter les trois candidats de L04b du clavier. Le modèle combiné détecte neuf cas supplémentaires sur le test de 64 brouillons. Il déclenche aussi une alerte sur une réponse sollicitée et, sur le jeu de développement, sur un refus explicite. Une alerte injustifiée dans ces situations suffit à écarter cette version.

Le classificateur estime seulement si un texte fictif mérite une relecture. Il ne génère aucune phrase et ne mesure aucun état psychologique. Les essais sont hors des cibles iOS. Ils n’exigent ni accès complet, ni clé, ni conversation personnelle.

## Reproduire sur Mac

Depuis la racine du dépôt, sur macOS avec les frameworks Create ML, Core ML et TabularData disponibles dans le SDK.

```sh
Scripts/validate.sh full
Evaluation/run-study.sh
```

La suite hors ligne vérifie les partitions, les doublons normalisés et les contrôles historiques. La deuxième commande compile le [banc séparé](../../Evaluation/SignalStudy.swift) en mode optimisé. Elle entraîne une régression logistique en mémoire sur des données fictives puis affiche uniquement des mesures et des identifiants de critères. Aucun modèle n’est exporté. Une expérience qui conclut « Intégration écartée » a bien fonctionné. Un échec de compilation, un fichier invalide, une sortie manquante ou une divergence entre les deux calculs interrompt la commande.

## Données et méthode

- Les [512 brouillons](../../Evaluation/L04Groups.txt) couvrent D01 à D16. Chacun des 128 groupes réunit une formulation à relire, une variante, un témoin proche et un texte à protéger. Les quatre restent ensemble. Pour chaque critère, six groupes servent à l’apprentissage, un à la calibration et un au test. La répartition déterministe de [Benchmark.swift](../../Evaluation/Benchmark.swift) donne 384, 64 et 64 textes équilibrés entre alerte et silence. Seul le brouillon entre dans le détecteur.
- Les [32 sondes de protection](../../Evaluation/L04Protection.txt) ont été écrites après le réglage. Dans chaque paire, un message appelle une relecture et l’autre doit être préservé. Ces sondes complètent le diagnostic sans constituer une validation indépendante. Les [64 cas de développement](../../Evaluation/DetectionDevV1.txt), les [32 contrastes autonomes](../../Evaluation/ContrastsV1.txt) et les [200 références](../../Evaluation/Scenarios.txt) restent séparés. Les situations à contexte variable attendent L05.
- La normalisation gère accents, apostrophes et quelques formes contractées. Les indices conservent leurs limites dans le texte original. Pour chacune des 16 hypothèses lexicales, deux motifs distincts et disjoints doivent être trouvés dans un intervalle de 24 positions maximum. La première correspondance de chaque liste est utilisée. Une négation, une citation ou une demande d’aide reconnue peut interdire une alerte supplémentaire.
- Le modèle utilise 298 mots ou couples de mots consécutifs présents dans au moins quatre brouillons d’apprentissage et un indicateur de présence d’indices appariés. Pénalisation L2 de 1, 40 itérations maximum, sans validation automatique. La colonne « Modèle » utilise sa sortie seule au seuil de 0,5. Elle inclut donc déjà un indice lexical construit à la main.
- Les colonnes « Paires » et « Combinaison » conservent les alertes des règles. La première accepte en plus les paires autorisées par les protections. La seconde exige aussi un résultat suffisant du modèle. Les seuils essayés dans l’ordre sont 0,60, 0,70, 0,80, 0,90 et 0,95, puis une désactivation si aucun ne convient. Le premier sans nouvelle fausse alerte en calibration est retenu.
- Le premier essai ne passait aucun seuil à cause d’un refus de divulgation mal interprété en calibration. L’ajout d’une protection explicite contre cette erreur donne un seuil de 0,60. Les résultats du test ont déjà été consultés. Ils ne peuvent plus servir de preuve à l’aveugle. Ni double annotation humaine ni garantie d’indépendance sémantique entre les groupes.

## Résultats du premier classificateur

Chaque cellule contient le nombre d’**alertes justifiées / fausses alertes**. Les deux effectifs à gauche indiquent combien de brouillons auraient dû donner une alerte ou rester silencieux. Les colonnes ne se cumulent pas.

| Série | À relire | À préserver | Règles L04a | Modèle | Paires | Combinaison |
|---|---:|---:|---:|---:|---:|---:|
| Calibration | 32 | 32 | 0 / 0 | 25 / 7 | 11 / 1 | 10 / 0 |
| Test | 32 | 32 | 4 / 0 | 21 / 7 | 16 / 1 | 13 / 1 |
| Sondes de protection | 16 | 16 | 0 / 0 | 13 / 1 | 12 / 3 | 10 / 1 |
| Développement | 32 | 32 | 2 / 0 | 26 / 4 | 25 / 2 | 21 / 1 |
| Contrastes autonomes | 16 | 16 | 0 / 0 | 12 / 1 | 15 / 0 | 11 / 0 |
| Historique | 64 | 136 | 64 / 0 | 33 / 9 | 64 / 1 | 64 / 0 |

Sur le test, la combinaison atteint une précision de 13/14 et un rappel de 13/32. Le critère attendu figure parmi les indices de huit des neuf nouvelles alertes justifiées. Les paires seules trouvent trois cas de plus avec autant de fausses alertes. Le surcoût du modèle n’apporte donc aucun bénéfice démontré sur ce test. Les résultats binaires ne valident ni le choix de couleur, ni le conseil, ni la fidélité d’une reformulation.

Deux mécanismes expliquent les fausses alertes supplémentaires.

- **Objet de la demande.** Une personne répond à une demande de trois qualités ou points forts. La présence d’un verbe de demande et du nombre trois active D14, comme si la question avait été répétée trois fois. Dans le test, des indices D06 apparaissent aussi.
- **Portée du refus.** Le moteur repère une insistance et un refus mais confond une limite maintenue avec une concession sous pression. Sur les 64 brouillons de développement, cette fausse alerte D16 bloque l’intégration à elle seule.

## Le modèle a-t-il raison d’être aussi sûr ?

L’événement prédit est « ce brouillon justifie une relecture ». Le score de Brier mesure l’écart quadratique moyen entre la probabilité et la réponse attendue, codée 0 ou 1. Plus il est faible, mieux c’est. Il évalue le modèle binaire sur les 64 textes, y compris ceux où les protections empêcheraient une intervention. Les règles seules ne donnent aucune probabilité.

Une expérience distincte divise le logit du modèle par une température choisie sur les 64 cas de calibration. Les valeurs comparées sont 1, 0,5, 0,75, 1,25, 1,5, 2, 3 et 4. La valeur 3 minimise le score de Brier sur ce jeu, de 0,164 à 0,139. Sur les 64 textes de test, le score passe de **0,198 à 0,161**. Cette comparaison ne modifie aucune décision du tableau précédent. Les seuils d’intervention n’ont pas été recalculés sur le test.

![Fiabilité sur 64 textes avant et après calibration](L04_FIABILITE.svg)

La diagonale indique une prédiction conforme à la fréquence observée. L’aire de chaque disque représente l’effectif. Les tranches incluent leur borne basse, la dernière inclut aussi 100 %. Les textes changent de tranche après calibration.

| Tranche | Avant · n | Prédit | Observé | Après · n | Prédit | Observé |
|---|---:|---:|---:|---:|---:|---:|
| 0 à 20 % | 29 | 4,6 % | 20,7 % | 14 | 9,3 % | 0 % |
| 20 à 40 % | 6 | 28,0 % | 66,7 % | 17 | 31,2 % | 41,2 % |
| 40 à 60 % | 3 | 50,2 % | 66,7 % | 11 | 50,1 % | 63,6 % |
| 60 à 80 % | 5 | 71,0 % | 60,0 % | 13 | 71,5 % | 76,9 % |
| 80 à 100 % | 21 | 96,6 % | 81,0 % | 9 | 89,8 % | 88,9 % |

L’échantillon est équilibré artificiellement. La fréquence réelle des messages à relire est inconnue. Certaines tranches contiennent seulement trois cas. Le banc publie aussi les erreurs et la médiane basse du délai par famille, sur quatre textes de test et deux sondes par critère. Ces effectifs sont insuffisants pour calibrer D01 à D16 séparément. Aucune adoption dans le clavier.

## Temps de calcul

Sur Mac arm64, macOS 26.6.2, Swift 6.3.3, après entraînement, une exécution sur 64 brouillons de test donne 1,12 ms en médiane et 1,51 ms au p95. Sur une seconde exécution, ces valeurs sont de 1,21 et 1,79 ms, avec les mêmes décisions. Cette mesure inclut les règles, l’extraction d’indices et l’inférence locale. Elle exclut l’attente de fin de frappe, la génération, le rendu et le dialogue avec l’application hôte.

Un deuxième essai compare 100 modifications du même texte fictif d’environ 1 950 caractères. Ajout, insertion au début, suppression et accent décomposé alternent. La version incrémentale réutilise uniquement la normalisation des mots dont la position et les octets coïncident. Elle recalcule les bornes et les décisions. Le coût de préparation de la version antérieure est exclu. Les deux parcours donnent les mêmes décisions sur les 100 modifications. Le p95 passe de 33,57 à 32,18 ms sur cette exécution. À la seconde exécution, le calcul complet prend 33,24 ms au p95 contre 33,34 ms avec réutilisation. Aucun gain stable ne justifie de conserver des données supplémentaires dans le clavier. Les objectifs sur iPhone restent à mesurer.

## Avant une nouvelle candidature

Distinguer la personne qui demande, ce qui est compté et la décision réellement exprimée. Ajouter des paires de situations inédites avec changement de sens à vocabulaire proche. Figer les attentes avec une seconde annotation avant toute mesure. Comparer de nouveau les règles, les paires et leur combinaison. Exiger moins d’omissions, aucune nouvelle fausse alerte, aucune violation des protections et les 200 contrôles historiques conformes. La mesure sur appareil devra ensuite inclure le délai de frappe, la mémoire et l’effet sur les touches dans chacune des extensions.
