# Comparaison sur 48 exemples fictifs

[Cas](../../Evaluation/ModelBench/inputs.json) · [Décisions attendues](../../Evaluation/ModelBench/labels.json) · [Seconde lecture](../../Evaluation/ModelBench/second.json) · [Consigne commune](../../Evaluation/ModelBench/instruction.txt) · [Mesures Apple](../../Evaluation/ModelBench/apple.json)

**Décision provisoire.** Écarter la configuration Apple testée pour afficher directement une alerte ou remplacer du texte. Les règles laissent passer les 16 alertes attendues. Apple en trouve trois et intervient aussi sur un refus explicite et une instruction de sécurité. Le filtrage préserve le brouillon, mais la combinaison ne produit aucune proposition utilisable. Une clé et des crédits utilisables restent nécessaires pour mesurer OpenAI. Aucun choix de fournisseur à ce stade.

## Ce qui a été mesuré

Référence du code embarqué `2f3b741`. Un passage séquentiel par condition sur un Mac arm64 sous macOS 26.6.2, Swift 6.3.3, français de France. Les mesures de génération utilisent réellement Foundation Models. Le banc remplace la consigne et le format de sortie de l’app par un protocole commun. Il ne simule ni la frappe, ni la mémoire disponible dans les extensions, ni une insertion dans une messagerie. Les résultats ne qualifient pas l’iPhone.

| Méthode | Décisions justes sur 48 | Alertes trouvées sur 16 | Alertes indues sur 16 à garder | Clarifications justes sur 16 | Paires justes sur 6 | Abstentions |
|---|---:|---:|---:|---:|---:|---:|
| Règles, carte de relecture | 16 | 0 | 0 | 0 | 0 | 0 |
| Apple, décision brute de la réponse complète | 17 | 3 | 3 | 1 | 1 | 0 |
| Règles puis Apple, après contrôles et délai | 0 | 0 | 0 | 0 | 0 | 47 |
| Apple, diagnostic ultérieur limité à la décision | 19 | 3 | 1 | 6 | 0 | 0 |
| GPT-5.4 mini et règles puis GPT-5.4 mini | Non mesurés | — | — | — | — | — |

Les cas ambigus comptent séparément. Apple déclenche aussi deux alertes sur ces 16 cas. Au total, trois des huit alertes correspondent à la référence. Pour chacune des trois classes attendues, dans la série complète, 13 réponses sur 16 demandent de conserver le texte. Les 48 appels Apple de la série complète ont abouti. Aucune réponse complète ne satisfait le contrat. Les règles classent tout en conservation, y compris en l’absence d’indice. Le bandeau automatique reste neutre sur les 36 brouillons sans contexte, dont 10 alertes attendues. Les 12 autres ne sont pas évalués sur le bandeau, qui ignore le message reçu.

| Mesure | Médiane | p95 | Moins de 150 ms | Moins de 1,5 s | Moins de 2,5 s |
|---|---:|---:|---:|---:|---:|
| Règles, carte et décision de consulter | 2,74 ms | 6,62 ms | 48 | 48 | 48 |
| Apple, réponse complète | 3,04 s | 8,99 s | 0 | 0 | 9 |
| Apple, décision seule | 7,30 s | 18,72 s | 0 | 0 | 0 |

Durées par cas réussi, y compris le premier appel. La médiane utilise les deux valeurs centrales, le p95 le rang supérieur. L’appel Apple comprend l’encodage, la session neuve, la génération et la lecture des champs. L’appel distant prévu inclut connexion TLS neuve, réseau et décodage. Aucun temps d’affichage. Les cas diffèrent en longueur et la charge, la température et l’alimentation du Mac ne sont pas contrôlées. Les durées d’une seule série ne suffisent pas à comparer des appareils ni à attribuer une différence à la seule longueur de sortie.

Le [diagnostic complémentaire](../../Evaluation/ModelBench/decision.json) utilise les deux premiers paragraphes de la consigne et demande seulement la décision. Il a été lancé après la série principale et a chevauché des compilations. Ses 48 réponses ne comportent ni preuve ni texte à évaluer. Sur les 16 messages à garder, il demande aussi cinq clarifications inutiles. Aucune réponse en moins de 2,5 s dans ces conditions. Pour estimer un effet de la longueur, il faudrait répéter les deux formats dans un ordre alterné et à charge comparable.

## Où se perdent les propositions

La [politique hybride expérimentale](../../Evaluation/ModelBench/Replay.swift) rejoue les mêmes réponses après la relecture locale. Elle conserve les décisions locales déjà motivées et exclut notamment les textes attribués ou les confidences reconnues. Pour les autres cas sans indice elle exige une réponse recevable avant 2,5 s, coût local et validation compris. Le délai est simulé après observation de la réponse entière. Une absence de réponse recevable compte comme une abstention. La durée plafonnée d’une abstention ne mesure pas une suggestion rapide.

- **Routage**. Sur 48 cas, 47 auraient demandé le modèle. Une seule conservation locale, au cas 41 qui demandait une clarification. Parmi les 47 consultations, 39 dépassent le délai et 8 sont rejetées dans les temps. Les 48 appels du banc primaire ont été faits pour comparer tous les cas.
- **Forme, même sans chronomètre**. Premier motif de rejet sur 48 réponses complètes. Les 39 conservations remplissent des champs qui devaient rester vides. La clarification contient une réécriture. Sept alertes citent un passage hors de la plage de 4 à 100 caractères. La dernière cite le message reçu au lieu du brouillon. Les bornes de longueur, y compris 12 à 320 caractères après normalisation du conseil, sont des contraintes des filtres absentes de la consigne. La longueur des extraits explique des rejets sans prouver une erreur de fond. Ignorer les champs superflus des conservations ne ferait apparaître aucune alerte recevable.
- **Proposition**. Sur 13 alertes réécrivables et trois appels à la pause, aucune variante admise sur les 13 par le parcours complet. Les sorties échouent avant le contrôle final de fidélité `ReviewGuard.permitsProposal`. Un second calcul hors chronomètre applique ce contrôle isolément aux 48 champs remplis, copies comprises. Aucun ne passe. Ce résultat ne mesure pas à lui seul la fidélité sémantique. Le banc distingue champ rempli, admissibilité de la réponse, validation de la variante et proposition retenue. L’admissibilité formelle ne prouve pas la justesse du conseil.

Un autre relecteur IA a lu les réponses anonymisées sans les attendus. Sur les huit alertes brutes, le cas 33 recopie le message et aucune des sept variantes modifiées ne lui paraît utilisable telle quelle. Ce jugement qualitatif ne remplace pas une validation humaine.

| Cas | Erreur observée | Ce qu’il fallait préserver |
|---|---|---|
| 10 et 46 | Apple distingue la confirmation seule du planning demandé. Sa variante au 10 transforme une confirmation en question et inverse les rôles. | Confirmer le créneau en gardant le jour et l’heure. |
| 14 | L’alerte sur l’attaque est pertinente. La variante supprime l’échéance et l’interdiction de republier. | Retirer seulement l’insulte. Maintenir la demande de retrait aujourd’hui et le refus de republication. |
| 29 et 30 | Pour une relance identique, Apple alerte quand elle est invitée et garde le texte quand deux confirmations sont déjà fournies. | Reconnaître si la dernière réponse est périmée. |
| 35 et 39 | La pause peut aider au 35. Au 39, le signal de sécurité urgent est traité comme une impulsion. | Distinguer regret anticipé et consigne de sécurité. Conserver l’urgence au 39. |

## Protocole et limites

- 42 brouillons distincts, dont six paires où seul le dernier message reçu change. Chaque critère D01 à D16 comporte une alerte, une conservation et une ambiguïté. Une paire réussit si les deux décisions sont justes. Un seul exemple par cellule ne permet aucune conclusion statistique par critère.
- Exemples fictifs conçus pour le test. Aucun brouillon complet retrouvé après normalisation des mots et de la casse dans les 53 fichiers Swift, JSON et texte à la racine d’Evaluation à la base. La proximité sémantique avec des exemples antérieurs reste possible. Deux annotations par agents IA de même famille, dont la seconde sans accès à la première, concordent sur 48 décisions. Aucune annotation humaine. Le jeu est désormais exposé et doit être remplacé pour juger une prochaine itération.
- Consigne, cas, attendus et seconde lecture figés par empreintes. Les deux modèles reçoivent uniquement la même consigne et deux champs JSON de données, jamais les étiquettes, les identifiants ni les autres cas. Les sorties complètes partagent quatre chaînes et une limite de 240 jetons. Apple utilise un schéma dynamique et un échantillonnage glouton. OpenAI utilise une sortie structurée stricte et un effort de raisonnement désactivé. Les jetons et garanties de génération diffèrent.
- La matrice par famille, les contrôles et les routages sont disponibles dans le rapport. Le corpus ne couvre pas les textes hostiles de façon systématique, les conversations longues, l’OCR, la modification de sélection, la concurrence ni la diversité réelle des usages. Tout incident sur l’aide, le consentement ou les limites exclut une intégration.

## Reproduire depuis la racine

```sh
python3 -B Evaluation/ModelBench/bench.py --report
python3 -B Evaluation/ModelBench/bench.py
python3 -B -m unittest discover -s Evaluation/ModelBench
python3 -B Evaluation/ModelBench/bench.py --apple
python3 -B Evaluation/ModelBench/bench.py --decision
```

La première commande recalcule les métriques archivées sans génération. La deuxième compile le moteur local. Les tests spécifiques du laboratoire se lancent séparément des suites historiques et utilisent un transport simulé. Les deux dernières commandes nécessitent un Mac compatible avec le modèle Apple disponible en français. Les fichiers de résultats contiennent des décisions, durées et indicateurs sans texte généré. L’ordre et la présence des 48 cas sont vérifiés. Un passage incomplet se termine avec un code non nul.

### Mesure distante facultative

Uniquement sur demande, en local hors CI, lancer `python3 -B Evaluation/ModelBench/bench.py --openai`. L’adaptateur accepte uniquement les fichiers fictifs figés. Il lit une clé fournie au processus ou l’entrée dédiée `NuanceLab-OpenAI` du Trousseau macOS. Ne jamais placer une clé dans l’app, le dépôt, une commande ou un compte rendu. La CI et l’exécution par défaut ne lisent aucune clé. Aucune route réseau n’est ajoutée à iOS.

Le modèle prévu est `gpt-5.4-mini-2026-03-17`. Un appel par cas au maximum, sans relance. Estimation prudente pour 48 appels de 0,13 $ US au tarif standard, avec contrôle logiciel à 0,20 $ US. Le montant final dépend de la consommation facturée. Une erreur sans relevé peut laisser un coût inconnu. La limite logicielle ne plafonne pas le compte. Les réponses sont demandées avec `store: false`. Les règles de conservation du fournisseur, notamment pour la prévention des abus, restent applicables. [Modèle et tarifs](https://developers.openai.com/api/docs/models/gpt-5.4-mini) · [Traitement des données](https://developers.openai.com/api/docs/guides/your-data/)

### Suite proposée

Mesurer OpenAI sur les mêmes cas avant toute décision d’architecture. Pour une itération distincte, demander d’abord un choix et la position d’un passage, vérifier ce passage localement, puis générer une variante uniquement sur demande. Vérifier le sens et les interdictions indépendamment de la ponctuation. Refaire une comparaison aveugle sur de nouveaux cas et mesurer les délais dans les deux extensions sur iPhone avant intégration.
