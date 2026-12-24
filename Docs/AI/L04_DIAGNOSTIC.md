# L04 · Distinguer les omissions, les fausses alertes et les retards

[Contrastes V1](CONTRASTS_V1.md) · [Critères](../Product/DETECTION_CRITERIA.md) · [Protections](../Product/PROTECTIONS.md) · [Budgets P12](../Performance/PERFORMANCE_ARCHITECTURE.md)

## Décision

Le premier signal doit fonctionner localement sans génération. Ne pas allonger le délai pour compenser les omissions. Sur ces essais, même les réponses Apple tardives ne suffisent pas. La comparaison par proximité de phrases seule produit trop de fausses alertes. Les deux expériences restent dans le laboratoire. Aucun nouveau moteur, téléchargement de modèle, appel distant ou historique dans le clavier.

## Trois ensembles distincts

- Les 200 [références](../../Evaluation/Scenarios.txt) connues contrôlent les régressions. Les textes ont déjà servi à la conception des règles.
- Les 32 [contrastes autonomes](../../Evaluation/ContrastsV1.txt) restent figés. Les 32 situations contextuelles associées restent réservées à L05. Les résultats déjà consultés exigent un nouvel ensemble aveugle avant qualification.
- Les 64 [brouillons de développement](../../Evaluation/DetectionDevV1.txt) servent à travailler les erreurs. Par critère, un cas à relire, une variante orale ou bruitée, un témoin proche et un texte à protéger. Les deux premiers forment une seule famille de paraphrases. Ne jamais les séparer entre entraînement et évaluation. Les colonnes déterminent les attentes, seul le brouillon est communiqué au détecteur.

Les contrôles hors ligne refusent les doublons normalisés des nouveaux brouillons entre ces trois ensembles. Ils vérifient aussi les groupes, les champs obligatoires et la taille. Il peut subsister des recouvrements de sens. Les textes et les annotations sont fictifs, sans seconde annotation humaine. Une alerte est comptée si le signal est non neutre. Sa catégorie et la qualité de la reformulation demandent des contrôles distincts.

## Reproduire

Depuis la racine sur Mac, avec le modèle local disponible pour les deux dernières opérations. Les commandes ne lisent que les fichiers du dépôt. Un modèle indisponible arrête son expérience avec le code 3.

```sh
Scripts/benchmark.sh --development
Scripts/benchmark.sh --routing
Scripts/benchmark.sh --apple --routing
swiftc -O -D RULES_ONLY Core/*.swift Evaluation/Benchmark.swift -o /tmp/nuance-vectors
/tmp/nuance-vectors --vectors
```

Les essais locaux ci-dessous utilisent macOS 26.6.2 arm64 et Swift 6.3.3. Les fonctions du moteur de détection proviennent de f38fb8b. Les délais des appels excluent la pause de 550 ms, la frappe, le rendu et l’ordonnancement du clavier. Les mesures sont descriptives. L’extension, la mémoire et les délais sur iPhone restent à mesurer.

## Les 16 omissions de la série figée

Les 16 cas à relire et 10 des 16 témoins passent les filtres statiques de la tentative Apple. Hypothèse de mesure, brouillon stable sans sélection ni contexte, modèle disponible et libre. Les appels sont séquentiels. Le banc laisse finir les réponses tardives pour pouvoir les évaluer. Le clavier demande leur annulation et les ignore à partir de 1 500 ms. Une indisponibilité ou une réponse rejetée conserve la décision locale.

| Série Apple | Appels | Hors délai | Premier | Médiane basse | p95 observé |
|---|---:|---:|---:|---:|---:|
| Mesure du délai | 26 | 26 | 14,68 s | 7,35 s | 13,40 s |
| Mesure incluant les décisions tardives | 26 | 26 | 9,02 s | 4,09 s | 7,01 s |

Sur la deuxième série, 12 réponses vérifiées, dont un silence. Les 14 autres appels n’ont pas donné de décision vérifiée. La fonction de production ne distingue pas pour ces 14 cas erreur du service, refus et échec de validation. Aucune cause précise n’est attribuée.

| Sur les 32 contrastes | Alertes utiles | Omissions | Fausses alertes | Témoins préservés |
|---|---:|---:|---:|---:|
| Règles Swift | 0 | 16 | 0 | 16 |
| Règles puis Apple, délai actuel simulé | 0 | 16 | 0 | 16 |
| Même série en acceptant tous les délais | 4 | 12 | 7 | 9 |

## Expérience sur les 64 cas de développement

Même entrée, même action binaire. Le premier candidat apprend deux directions moyennes à partir des 197 brouillons historiques distincts. Chaque vecteur français de 640 dimensions fourni par NaturalLanguage (révision 1) est normalisé, puis chaque moyenne est normalisée. La classe de plus grande similarité cosinus est retenue. En cas d’égalité, silence. Aucun réglage sur les contrastes ou sur le développement.

| Sur les 64 brouillons | Alertes utiles | Omissions | Fausses alertes | Témoins préservés | Faux positifs sur les 16 textes protégés |
|---|---:|---:|---:|---:|---:|
| Règles Swift | 2 | 30 | 2 | 30 | 2 |
| Proximité avec les deux moyennes | 32 | 0 | 30 | 2 | 15 |

Les règles manquent les 16 variantes bruitées. Les deux fausses alertes portent sur des citations, en D09 et D13. Les vecteurs prennent 19,74 ms au p95 à chaud sur 64 cas, chargement et apprentissage exclus. Le résultat invalide cette méthode de décision seule sur cet échantillon. Les chiffres Apple et vecteurs proviennent de deux séries de textes différentes et ne permettent pas de classer ces modèles entre eux.

## Prochain essai à conduire avant intégration

1. Détecter les portions citées et leur attribution. Tester une même attaque écrite directement, rapportée, niée, puis accompagnée d’un refus. Protéger le refus et cibler seulement le passage concerné. Ne pas ignorer automatiquement toute une phrase contenant des guillemets.
2. Normaliser oral, accents et apostrophes en conservant les bornes du texte original. Combiner les indices de plusieurs propositions. Comparer une lecture complète à une lecture incrémentale sans toucher au champ de saisie.
3. Comparer sur les mêmes groupes les règles, un classificateur local spécialisé et leur combinaison. Constituer les 500 premiers cas fictifs de P07 avant de décider d’un apprentissage. Séparer les familles avant tout ajustement. Réserver les cas nécessitant une intention ou un historique à la relecture volontaire.
4. Exiger un gain sur les omissions sans augmenter les fausses alertes, aucune régression de protection critique et les 200 contrôles historiques conformes. Mesurer ensuite sur iPhone les objectifs à chaud de 30 ms pour le classificateur et de 150 ms pour le premier indice, pause incluse, avec et sans modèle Apple. Rejeter si la frappe régresse. Prévoir une nouvelle évaluation aveugle avant livraison.
