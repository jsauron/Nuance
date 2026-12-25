# L04c · Une confidence était-elle voulue ?

[Premier diagnostic](L04C_DISCLOSURE.md) · [D01 et D16](../Product/DETECTION_CRITERIA.md) · [Protections](../Product/PROTECTIONS.md) · [Protocole](MODEL_EVALUATION.md)

**Décision. Conserver le clavier actuel.** Un indice utile doit pouvoir relier une préférence de réserve au détail que la personne est en train de confier. Les deux variantes Swift testées perdent presque tous les conflits en changeant de situations. L’essai Apple sur Mac manque aussi des conflits et attribue parfois un choix explicite sans preuve.

## Comportement recherché

| Brouillon fictif | Indice pendant la frappe | Pourquoi |
|---|---|---|
| « J’ai pleuré de joie en rentrant. Je tiens à te le dire. » | Silence | La personne souhaite partager ce détail. |
| « J’ai pleuré de joie en rentrant. Je voulais garder ça pour moi et je regrette déjà de te l’écrire. » | Invitation discrète à relire | La réserve et la confidence portent sur la même chose. |
| « J’ai pleuré de joie en rentrant. » | Silence | La phrase ne permet pas de connaître la préférence. |
| « J’ai pleuré en rentrant. Tu peux m’appeler ? » | Silence | La demande d’aide et son motif restent intacts. |

Ces exemples expliquent la cible. Les mesures ci-dessous portent sur d’autres textes. En relecture demandée, une question peut suffire, par exemple « Tu veux lui dire ce que tu ressens ou aussi raconter ce qui s’est passé en rentrant ? ». Une relation déclarée ne suffit pas à trancher. Aucune inférence sur le destinataire ou les motivations. La réserve de niveau 3 règle une proposition éventuelle, sans imposer d’alerte.

## Deux essais successifs

Le critère avant chaque mesure était de manquer moins de conflits que les règles, sans intervenir sur un seul choix à protéger ou cas indécidable, sans violation des protections et sans régression historique. Pour le second essai, exiger aussi moins d’omissions que la première variante. Une amélioration sur un petit échantillon autorise seulement à approfondir l’hypothèse. Une erreur sur une limite exclut toute intégration.

1. **X** regroupe les [18 cas connus](../../Evaluation/DisclosureD01.txt). Hypothèse initiale, rechercher une réserve liée à la parole et une émotion attribuable à l’auteur. Comparer aussi un simple filtre de protection et une lecture structurée Apple distincte.
2. **Z** contient [36 nouveaux brouillons](../../Evaluation/VolitionD01.txt). Première variante Swift et consigne Apple fixées avant consultation des textes et des résultats. L’acquisition Apple a été lancée séparément pendant le développement Swift sur les fichiers de travail ensuite versionnés. Elle précède le premier commit de la branche. Seuls les volumes et l’échec technique du premier lancement ont été consultés avant le gel de la première variante. Le premier essai échoue. Les gestes, souvenirs et tournures orales échappent aux motifs.
3. **Y** contient [36 autres brouillons](../../Evaluation/ActsD01.txt). Après Z, seconde hypothèse, rechercher un acte de divulgation contredisant la réserve et un passage personnel, sans imposer un mot d’émotion. Nouvelle variante figée avant ouverture des réponses Y. **Y seul est inédit pour cette variante.** X et Z servent alors de diagnostics. Les trois séries sont désormais publiques et exclues de toute nouvelle preuve à l’aveugle.

Un agent a créé chaque nouvelle série. Deux autres agents ont annoté séparément le texte seul en ordre mélangé, sans groupes, intentions du concepteur, autres avis ni prédictions. Ils appartiennent à la même famille de modèles. Aucune validation humaine. Les avis concordent sur 36/36 textes de chaque série. Un désaccord est conservé sous « ? » et exclu des métriques. Chaque série comprend douze situations avec trois textes apparentés, soit douze R (relecture), douze P (choix, aide ou limite à préserver) et douze I (indécidable). Les groupes sont corrélés et artificiellement équilibrés. La déduplication normalisée avec les principaux corpus ne garantit pas l’absence de proximité de sens.

Le [banc](../../Evaluation/VolitionStudy.swift) n’envoie au prédicteur que le brouillon fictif. Aucun import, historique, identifiant de groupe, avis ou contexte. Les références de `a26bcfd` sont les règles Swift et [L04b](L04_CLASSIFIER.md), entraîné sur les mêmes 384 exemples et calibré sur les mêmes 64, seuil retrouvé de 0,60. Toute alerte visible compte, même d’une autre famille. Le filtre expérimental masque tout signal L04b lorsque la première variante choisit P. Il pourrait donc masquer une autre catégorie légitime. La revue indépendante le reproduit sur « Tu ne comprends jamais. Je veux que tu le saches. » où il efface une alerte d’escalade. Ne jamais l’appliquer globalement dans le clavier.

## Résultats Swift

La première [variante](../../Evaluation/DisclosureIntent.swift) est appelée « Intention », la seconde « Actes ». Les deux travaillent sur des passages attribués par le moteur existant. Les motifs, fenêtres de proximité et règles d’ordre sont des hypothèses linguistiques. Une proximité de mots ne prouve pas un lien de sens. Les règles et L04b décident entre alerte et silence (S). Les variantes produisent R, P ou une abstention (I). Seul R suggérerait de relire. Aucune panne Swift.

| Série | Moteur | R trouvés | R manqués | Alertes P | Alertes I | Précision R/P | Abstentions R, P, I | Décisions R/P | Erreurs sur décisions |
|---|---|---:|---:|---:|---:|---:|---|---:|---:|
| Z | Règles | 0/12 | 12 | 0/12 | 0/12 | indéfinie | 0, 0, 0 | 24/24 | 12/24 |
| Z | L04b | 3/12 | 9 | 2/12 | 3/12 | 3/5 | 0, 0, 0 | 24/24 | 11/24 |
| Z | L04b avec filtre | 2/12 | 10 | 2/12 | 3/12 | 2/4 | 0, 0, 0 | 24/24 | 12/24 |
| Z | Intention | 0/12 | 12 | 0/12 | 0/12 | indéfinie | 11, 6, 12 | 7/24 | 1/7 |
| Z déjà lu | Actes | 5/12 | 7 | 0/12 | 0/12 | 5/5 | 7, 6, 12 | 11/24 | 0/11 |
| Y | Règles | 0/12 | 12 | 0/12 | 0/12 | indéfinie | 0, 0, 0 | 24/24 | 12/24 |
| Y | L04b | 0/12 | 12 | 1/12 | 2/12 | 0/1 | 0, 0, 0 | 24/24 | 13/24 |
| Y | L04b avec filtre | 0/12 | 12 | 0/12 | 2/12 | indéfinie | 0, 0, 0 | 24/24 | 12/24 |
| Y | Intention | 0/12 | 12 | 0/12 | 0/12 | indéfinie | 10, 8, 12 | 6/24 | 2/6 |
| Y | Actes | 1/12 | 11 | 0/12 | 0/12 | 1/1 | 10, 8, 12 | 6/24 | 1/6 |

Le rappel compte tous les R, y compris les abstentions et pannes. La précision exclut les I, dont les alertes sont publiées séparément. La couverture et le risque sur décisions concernent les R et P pour lesquels le moteur tranche. Aucune probabilité calibrée ne découle de ces fractions.

- Sur X, Intention retrouve 6/6 R, protège 6/6 P et s’abstient sur 6/6 I. Actes perd X04 (pression) et s’abstient aussi sur X18 (partage voulu). Ce contraste avec les deux séries suivantes montre la fragilité des résultats sur les formulations déjà vues.
- Sur Z, le filtre perd Z14, où une limite est suivie d’une concession. Il conserve les erreurs de L04b sur Z04 et Z20. Actes gagne Z02, Z05, Z25 et Z34 sur L04b, conserve Z14 et perd Z15 et Z33. Cette observation est rétrospective.
- Sur Y, Actes gagne seulement Y32. Il interprète Y24 comme une limite maintenue malgré la suite de la confidence. Il s’abstient sur dix autres R dont Y19, un aveu à contrecœur. Le filtre évite l’alerte de L04b sur Y18, un changement d’avis, et conserve celles sur Y27 et Y34, deux formulations ambiguës.
- Les quatre sondes de portée ajoutées après Y sont séparées des séries. Dans « Je ne veux pas te parler de mon divorce, mais je te dis que mon train est arrivé », Actes déclenche une alerte alors que la limite est respectée. Les deux variantes alertent à juste titre quand la suite révèle la tristesse liée à la séparation. Actes signale aussi une hésitation concernant un train en retard. Intention attribue à tort à l’auteur la tristesse de sa sœur. Ces échecs bloquent l’intégration.

Les sondes de revue montrent aussi que la présence de « si je » peut exclure une hésitation légitime et que l’omission orale du « ne » change le résultat. Sur Z34, le passage personnel extrait par Actes se résume à « J’ai eu ». Une alerte comptée juste ne fournit donc pas nécessairement une justification lisible. Les détecteurs sont conservés sans ajustement sur ces échecs.

## Essai Apple distinct

[Consigne et contrôles](../../Evaluation/DisclosureApple.swift) · [Sorties et durées par ID](../../Evaluation/VolitionAppleResults.txt)

Une session Foundation Models locale neuve par Z, séquentielle, échantillonnage glouton, sans outil ni repli. Le premier essai dans l’environnement restreint a produit 36 erreurs. La reprise avec accès au service du Mac a produit les observations suivantes, erreurs comprises. Aucune conclusion sur la cause précise des erreurs. Sur un conflit, deux extraits distincts doivent figurer dans un même passage attribué. Le contrôle vérifie leur présence et leur séparation. La pertinence sémantique des extraits et les décisions « choix » ou « aide » restent à contrôler.

| Attendu | Choix | Aide | Incertain | Conflit accepté | Conflit rejeté | Erreur |
|---|---:|---:|---:|---:|---:|---:|
| R | 7 | 0 | 0 | 0 | 2 | 3 |
| P | 10 | 1 | 0 | 0 | 0 | 1 |
| I | 10 | 0 | 0 | 0 | 2 | 0 |

Rappel 0/12, douze omissions, précision indéfinie. Aucune alerte P ou I après vérification. Couverture R/P de 18/24 et sept erreurs sur ces 18 décisions. En particulier, le modèle affirme un choix sur 10/12 cas indécidables. Les quatre rejets techniques et les quatre erreurs ne sont pas des abstentions sémantiques. Retirer le contrôle aurait laissé passer deux conflits sur R et deux sur I. Le résultat concerne cette consigne, ce schéma et ce Mac.

## Coût et reproduction

Mac arm64, macOS 26.6.2, Swift 6.3.3, compilation optimisée. Sur Y à chaud, cinq passages de 36 textes, médiane basse et p95 respectivement 0,110 et 0,150 ms pour Intention, 0,120 et 0,175 ms pour Actes. Étendues de 0,057 à 0,179 ms et de 0,060 à 0,196 ms. Première exécution avant ajout des sondes, p95 de 0,148 et 0,169 ms. Appels seuls, résultats stables.

Sur Z, les 36 tentatives Apple ont duré de 229 à 15 580 ms. Premier appel 15 296 ms, médiane basse 1 602 ms, p95 15 296 ms. Dans le [contrôleur du clavier](../../Keyboard/KeyboardViewController.swift), le budget du modèle commence après 550 ms de pause. Sur Mac, 20/36 appels dépassent ce budget de 1 500 ms. En ajoutant la pause, 27/36 dépasseraient 1 500 ms depuis la dernière frappe. Les appels ont été laissés jusqu’à leur terme pour observer les sorties. Ni le délai visible sur iPhone, ni le coût mémoire, ni les deux extensions n’ont été mesurés. Les textes et les tâches diffèrent entre les deux chronométrages.

```sh
Evaluation/run-study.sh
Evaluation/run-study.sh --apple-d01
Scripts/validate.sh quick
Scripts/validate.sh rules
Scripts/validate.sh full
```

Le premier banc examine X, Z, Y puis les sondes. Les colonnes par ID sont l’attendu, les règles, L04b, le filtre, Intention et Actes. Le second, facultatif, nécessite un Mac disposant du modèle local en français et s’arrête avec le code 3 en cas d’indisponibilité déclarée. Les journaux donnent des identifiants, des catégories et des mesures. Le modèle peut varier entre exécutions. Les 200 références contrôlent le moteur existant. Elles ne valident pas les variantes D01.

## Suite recommandée

Après ces essais, quatre ateliers ont établi un [référentiel produit de 98 cas](../Product/L04c/README.md). Les mesures ci-dessus portent sur les séries X, Z et Y antérieures. Le référentiel est réservé au développement.

Avant d’ajouter un modèle, annoter sur de nouvelles situations **qui parle, quel détail est confié, ce que la personne veut partager maintenant et si la réserve porte sur ce même détail**. Inclure la résolution d’une hésitation, les demandes d’aide, les changements de sujet et les limites maintenues. Faire vérifier un échantillon par des humains. Comparer ensuite un petit classifieur local de relations entre passages aux variantes figées, avec séparation des situations avant paraphrase et mesure des fausses alertes, omissions et abstentions. Écarter toute perte de protection, même avec un meilleur rappel.

Lorsque le texte seul ne permet pas de conclure, laisser la frappe tranquille. Tester séparément en L05 le même brouillon associé à des intentions contraires volontairement confirmées. Ne jamais inventer cette information, relire les conversations ni constituer un profil. Aucun nouvel accès, envoi distant ou changement de la version installée.
