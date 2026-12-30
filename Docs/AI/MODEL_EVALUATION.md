# Atelier 05 · Protocole d’évaluation


Les [budgets P12](../Performance/PERFORMANCE_ARCHITECTURE.md) remplacent les hypothèses historiques ci-dessous pour la qualification. La première indication et sa stabilisation se mesurent séparément.
[Architecture](../Architecture/SYSTEM_ARCHITECTURE.md) · [Base iOS](IOS_EVALUATION.md) · [Rédaction](REWRITE_EVALUATION.md)

## Mesures à distinguer

Le délai actuel de relecture de 2,5 s est une limite d’attente. La tentative automatique Apple est différée de 465 ms après la première pause de 85 ms. Le premier indice doit pouvoir être calculé indépendamment. Aucun objectif ci-dessous n’est acquis sur iPhone.

| Mesure | Départ → fin | Hypothèse p95 à chaud |
|---|---|---|
| Frappe | événement reçu → appel d’insertion | < 10 ms |
| Analyse lexicale | début du calcul → indices | < 20 ms |
| Indicateur | dernière touche → première couleur stable, pause incluse | < 150 ms |
| Conseil local | dernière touche → conseil disponible | < 300 ms |
| Recherche | vecteur disponible → voisins calculés | < 5 ms |
| Recherche complète | début du calcul sémantique → stratégie | < 50 ms |
| Proposition simple | demande → proposition utilisable | < 500 ms |
| Génération locale | demande → proposition validée et utilisable | < 2 s |

Sur iPhone, séparer démarrage à froid et appels à chaud, modèle indisponible et hors ligne. Consigner modèle matériel, iOS, version du code, moteur, taille des entrées fictives, nombre d’essais, médiane, p95, mémoire maximale, délais dépassés, annulations et taux d’abstention. Inclure les échecs dans le bilan. Mesurer le rendu visible séparément de l’appel d’insertion. Refaire en AZERTY et QWERTY, dans Notes, Messages et WhatsApp, en rafale et sous pression mémoire. Aucune donnée de conversation dans les rapports.

## Expériences isolées

- Comparer règles seules, classificateur, Apple seul et orchestration. Varier une dimension à la fois, à contrat et exemples constants. Comparer représentation partagée et calculs séparés. Ne jamais bloquer la frappe.
- Comparer recherche lexicale, sémantique et combinaison. Mesurer rang 1, présence dans les trois premiers, bénéfice final, coût et reprises de faits étrangers. Le pilote Mac sur 12 paraphrases et 20 fiches a retrouvé la référence au premier rang 9, 10 et 9 fois respectivement. Essai exploratoire non indépendant, non reproductible à partir du seul dépôt. Aucun verdict sur la génération.
- Tester les [contrastes](../../Evaluation/RewriteContrastCases.txt). Pour « Tu as une date ? », conserver une première demande appropriée. Si une réponse est promise dans dix minutes sans urgence, une pause peut être proposée. Tester aussi les citations, les conditions et les consignes malveillantes incluses dans le texte.
- Comparer sans exemple, puis un et deux exemples. Évaluer à l’aveugle, ordre aléatoire, avec option égalité. Écarter les variantes d’un même scénario des données de réglage. Comparer données fictives uniquement.
- Tester sélection Unicode modifiée, contexte changé à texte identique, réponse tardive, disparition du champ, fermeture, expiration et insertion non confirmée. Zéro écriture sur sélection ambiguë, zéro résultat périmé appliqué, zéro seconde insertion.

## Seuils provisoires

Corpus comparatif distinct à constituer de 200 situations (30 exposition, 25 observations, 25 justification, 20 disponibilité, 20 impulsivité, 20 validation, 25 contexte, 25 conservation, 10 protections). Renforcer les cas critiques avant livraison. Mesurer fidélité ≥ 98 %, style ≥ 90 %, utilité ≥ 85 %, conservation des textes adaptés ≥ 95 %, ponctuation seule < 5 % quand une modification de fond est nécessaire. Toute invention ou perte de consentement, limite ou sécurité sur cas critiques bloque la livraison. Publier effectifs et incertitude par catégorie.

Pour une étude distante ultérieure, exiger au moins 15 points d’écart entre les parts de préférence distante et locale sur les mêmes cas complexes, égalités incluses au dénominateur. Vérifier stabilité statistique, coût par résultat utile, latence et protections avant toute décision. Ce seuil n’autorise aucune transmission personnelle.

## Outillage

Étendre [les mesures existantes](../../Scripts/DetectionLatency.swift) et [le banc de test](../../Evaluation/Benchmark.swift). Prévoir compilation et validation des fiches, simulation du remplacement, profilage mémoire, audit de confidentialité et rapport de régression hors des cibles livrées. Le contrôle documentaire ne mesure aucune qualité de modèle.

## Généralisation de la détection

[Contrastes V1](CONTRASTS_V1.md) sépare la régression historique, les brouillons autonomes nouveaux et les situations dont le contexte change le sens.

Le [diagnostic L04](L04_DIAGNOSTIC.md) sépare les filtres d’éligibilité, les réponses Apple tardives et les fausses alertes des candidats locaux. Les essais utilisent uniquement des exemples fictifs et ne modifient pas la détection livrée.
