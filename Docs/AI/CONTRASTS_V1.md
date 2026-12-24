# Nuance Lab · Contrastes V1

[Critères D01–D16](../Product/DETECTION_CRITERIA.md) · [Corpus fictif](../../Evaluation/ContrastsV1.txt) · [Protocole global](MODEL_EVALUATION.md)

## Question

Le premier signal des règles locales distingue-t-il une phrase à relire d’une phrase à conserver lorsque la formulation change ? Appeler `Scripts/benchmark.sh --contrasts` depuis la racine. Aucun modèle, aucun accès réseau, aucune entrée utilisateur. Seuls les effectifs sont affichés.

## Protocole

Une ligne par famille. Deux brouillons indépendants visent respectivement une alerte discrète et l’absence d’alerte. La seule entrée du détecteur est le texte. Une alerte signifie un indice autre que neutre, sans présumer de la gravité ni de la nécessité de reformuler. Une paire réussit si ses deux décisions sont correctes. L’étiquette D sert au classement du corpus, jamais comme entrée.

Chaque ligne fournit aussi un troisième brouillon identique dans deux situations d’intention opposée. Ces 32 situations sont réservées à une évaluation ultérieure du contexte confirmé. Elles ne sont pas mesurées par un classificateur qui ignore le contexte.

La suite complète contrôle les 16 identifiants, les champs, les contextes distincts et l’absence de doublon de texte normalisé entre les 48 brouillons uniques et les 200 brouillons historiques. Le mode de mesure vérifie au préalable un témoin historique dans chacune des cinq catégories. Ils ne figurent pas dans le score.

## Mesure initiale

Sur les règles locales de ba1d6ff, les cinq témoins passent. Les 200 références historiques restent conformes. Pour les 32 nouveaux messages autonomes, le résultat est le suivant.

| Résultat | Effectif |
|---|---:|
| Alertes attendues détectées | 0 / 16 |
| Alertes manquées | 16 / 16 |
| Alertes indésirables | 0 / 16 |
| Messages à conserver laissés tranquilles | 16 / 16 |
| Paires distinguées | 0 / 16 |

Le silence systématique donne 50 % de décisions correctes sur cet échantillon équilibré. La précision des alertes est indéfinie puisqu’aucune alerte ne se déclenche. Il serait trompeur de généraliser ces résultats à toutes les conversations. Les exemples sont des cas difficiles rédigés pour cet essai, sans seconde annotation humaine. La nouveauté textuelle ne prouve pas l’indépendance sémantique. Les seuils de livraison, la fidélité des reformulations et l’IA Apple ne sont pas évalués ici.

## Décision pour L04

Geler cette version. Ne pas recopier les formulations dans les règles, les consignes ou les exemples de calibration. Concevoir des cas de développement distincts, avec variantes, citations, négations, fautes et protections. Séparer par famille de paraphrases avant apprentissage. Comparer ensuite les moteurs sur la même version et publier rappel, fausses alertes et paires réussies. Prévoir un autre lot aveugle avant toute décision finale. Un résultat exploratoire ne doit pas devenir un critère bloquant calibré sur les réponses observées.
