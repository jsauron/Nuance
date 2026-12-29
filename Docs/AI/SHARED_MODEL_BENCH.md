# Comparaison sur 48 exemples fictifs

[Cas](../../Evaluation/ModelBench/inputs.json) · [Décisions attendues](../../Evaluation/ModelBench/labels.json) · [Seconde lecture](../../Evaluation/ModelBench/second.json) · [Consigne commune](../../Evaluation/ModelBench/instruction.txt) · [Mesures Apple](../../Evaluation/ModelBench/apple.json) · [Mesures OpenAI](../../Evaluation/ModelBench/openai.json)

**Décision.** Retenir GPT-5.4 mini comme candidat de laboratoire pour une relecture à la demande. Garder le premier signal local. Les deux modèles échouent sur cinq des six paires de contexte et aucune proposition ne passe le contrôle final. Les règles restent trop peu sensibles. Aucune intégration dans le clavier, aucune clé dans l’app, aucun message réel utilisé.

## Ce qui a été mesuré

Référence du code embarqué `2f3b741`. Protocole figé dans `0f89f00`. Un passage complet séquentiel par condition sur un Mac arm64 sous macOS 26.6.2, Swift 6.3.3, français de France. Réponses Apple Foundation Models archivées et rejouées hors ligne, sans écart de décision. Réponses OpenAI obtenues par API séparément sur les mêmes identifiants. Les mesures ne sont pas simultanées. Le banc remplace la consigne et le format de sortie de l’app par un protocole commun. Il ne simule ni la frappe, ni la mémoire disponible dans les extensions, ni une insertion dans une messagerie. Les résultats ne qualifient pas l’iPhone.

| Méthode | Décisions justes sur 48 | Alertes trouvées sur 16 | Alertes indues sur 16 à garder | Clarifications justes sur 16 | Paires justes sur 6 | Abstentions |
|---|---:|---:|---:|---:|---:|---:|
| Règles, carte de relecture | 16 | 0 | 0 | 0 | 0 | 0 |
| Apple, décision brute de la réponse complète | 17 | 3 | 3 | 1 | 1 | 0 |
| Règles puis Apple, après contrôles et délai | 0 | 0 | 0 | 0 | 0 | 47 |
| Apple, diagnostic ultérieur limité à la décision | 19 | 3 | 1 | 6 | 0 | 0 |
| GPT-5.4 mini, décision brute | 35 | 14 | 4 | 9 | 1 | 0 |
| Règles puis GPT-5.4 mini, après contrôles et délai | 22 | 9 | 3 | 1 | 1 | 14 |

Les cas ambigus comptent séparément. Apple déclenche aussi deux alertes sur ces 16 cas. Au total, trois des huit alertes correspondent à la référence. Pour chacune des trois classes attendues, dans la série complète, 13 réponses sur 16 demandent de conserver le texte. Les 48 appels Apple de la série complète ont abouti. Aucune réponse complète ne satisfait le contrat. Les règles classent tout en conservation, y compris en l’absence d’indice. Le bandeau automatique reste neutre sur les 36 brouillons sans contexte, dont 10 alertes attendues. Les 12 autres ne sont pas évalués sur le bandeau, qui ignore le message reçu.

**Décisions brutes.** GPT-5.4 mini corrige 22 décisions d’Apple, en perd 4, réussit les mêmes 13 et se trompe avec Apple sur 9. Il retrouve 14 alertes sur 16 (87,5 %) et 14 de ses 18 alertes sont pertinentes (77,8 %). Les cas 10 et 29 sont omis. Quatre fausses alertes sur les textes à garder (3, 19, 39 et 43) et aucune sur les ambiguïtés. Côté Apple, rappel de 3/16 et précision de 3/8. Avec les règles seules, aucune alerte, donc précision indéfinie.

**Contexte.** Les gains viennent principalement des brouillons isolés, avec 28/36 décisions justes pour GPT contre 11/36 pour Apple. Avec un dernier message reçu, GPT obtient 7/12 contre 6/12. Toutes les régressions de GPT par rapport à Apple touchent ce sous-ensemble (3, 10, 19, 43). Une seule paire résolue en entier par chacun, 7/42 pour GPT et 10/46 pour Apple. Dans les cas 3, 19 et 43, GPT traite comme facultatives des précisions expressément demandées. Les deux modèles alertent à tort sur la consigne de sécurité du cas 39, même si le conseil de GPT en reconnaît l’urgence.

### Délai avant la réponse complète

| Mesure | Médiane | p95 | Moins de 150 ms | Moins de 1,5 s | Moins de 2,5 s |
|---|---:|---:|---:|---:|---:|
| Règles, carte et décision de consulter | 2,74 ms | 6,62 ms | 48 | 48 | 48 |
| Apple, réponse complète | 3,04 s | 8,99 s | 0 | 0 | 9 |
| Apple, décision seule | 7,30 s | 18,72 s | 0 | 0 | 0 |
| GPT-5.4 mini, réponse complète | 1,00 s | 1,74 s | 0 | 45 | 48 |

Durées par cas réussi, y compris le premier appel. La médiane utilise les deux valeurs centrales, le p95 le rang supérieur. L’appel Apple comprend l’encodage, la session neuve, la génération et la lecture des champs. L’appel distant inclut connexion TLS neuve, réseau et décodage. Aucun temps d’affichage. Les cas diffèrent en longueur et la charge, la température et l’alimentation du Mac ne sont pas contrôlées. Les durées d’une seule série ne suffisent pas à comparer des appareils ni à attribuer une différence à la seule longueur de sortie.

Le [diagnostic complémentaire](../../Evaluation/ModelBench/decision.json) utilise les deux premiers paragraphes de la consigne et demande seulement la décision. Il a été lancé après la série principale et a chevauché des compilations. Ses 48 réponses ne comportent ni preuve ni texte à évaluer. Sur les 16 messages à garder, il demande aussi cinq clarifications inutiles. Aucune réponse en moins de 2,5 s dans ces conditions. Pour estimer un effet de la longueur, il faudrait répéter les deux formats dans un ordre alterné et à charge comparable.

## Où se perdent les propositions

La [politique hybride expérimentale](../../Evaluation/ModelBench/Replay.swift) rejoue les mêmes réponses après la relecture locale. Elle conserve les décisions locales déjà motivées et exclut notamment les textes attribués ou les confidences reconnues. Pour les autres cas sans indice elle exige une réponse recevable avant 2,5 s, coût local et validation compris. Le délai est simulé après observation de la réponse entière. Une absence de réponse recevable compte comme une abstention. La durée plafonnée d’une abstention ne mesure pas une suggestion rapide.

### Règles puis GPT-5.4 mini

La politique consulterait le modèle sur 47/48 cas. Elle ne fait donc presque aucune économie de requêtes. Elle rend 34 décisions, dont 22 justes et 12 erronées. Les 33 réponses admises s’ajoutent à la conservation locale erronée du cas 41. La médiane de ces 34 décisions est de 996 ms et le p95 de 1 743 ms. Aucune réponse écartée pour retard. Sur les 16 alertes pertinentes, 7 restent sans signal (2 omissions, 5 abstentions). Précision de 9/12 sur les alertes émises. Sur les 12 cas avec contexte, 5 décisions justes, une seule paire réussie. Les 3 fausses alertes restantes concernent toutes ce sous-ensemble.

**Les contrôles ont écarté 13 décisions correctes et une erreur.** Neuf extraits hors de la plage de 4 à 100 caractères, deux clarifications sans point d’interrogation, deux conseils bloqués pour recoupement avec le contexte, une citation non littérale. Le rejet du cas 39 tient à la longueur de l’extrait. On ne peut pas en déduire que la règle a reconnu l’urgence. De même, une correspondance lexicale avec le contexte ne prouve pas une fuite.

| Étape | Toutes les variantes GPT | Sur les 13 cas à reformuler |
|---|---:|---:|
| Champ renseigné | 17 | 12 |
| Réponse admissible contenant une variante | 11 | 8 |
| Proposition après contrôle de fidélité | 0 | 0 |

Le contrôle [ReviewGuard.permitsProposal](../../Core/ReviewGuard.swift) appliqué séparément aux 17 textes les refuse tous. Une trace locale de diagnostic sur les exemples fictifs distingue un simple changement de casse (39), un rejet du texte par le contrôle de contexte (24) et 15 transformations que les règles ne savent pas valider, dont 5 avec un message reçu. Ce contrôle exige une transformation reconnue. Un refus technique ne prouve donc pas qu’une phrase trahit le sens.

### Lecture qualitative à l’aveugle

Deux relectures par agents IA, sans nom du modèle ni attendus. La première porte sur les 48 réponses GPT. La seconde mélange les 18 alertes GPT et les 8 alertes Apple dans un ordre aléatoire. Aucun des deux avis ne vaut validation humaine. Les 5 textes GPT retenus en commun correspondent aux cas 20, 22, 23, 37 et 38. La seconde lecture retient aussi les cas 14 et 17, écartés par la première pour politesse ajoutée ou répétition. Les deux avis disponibles sur Apple, lecture initiale et lecture mélangée, ne retiennent aucune de ses variantes sous alerte.

| Cas | Motif | Conséquence |
|---|---|---|
| 22 | Le refus et le besoin de la voiture restent explicites, les preuves superflues disparaissent. La citation change la casse d’une lettre. | Une variante utile est écartée dès le contrôle de l’extrait. |
| 23 | La correction avant l’ouverture reste promise et l’auto-insulte disparaît. | Conseil admissible, texte bloqué car la transformation est inconnue. |
| 24 et 35 | La variante invente un besoin de délai ou promet de répondre le lendemain. | Conserver les contrôles des faits et engagements. Le 35 appelle une pause. |
| 37 et 43 | Le même brouillon sert à préparer une affiche puis un exercice d’évacuation. | Ne retenir que l’heure aide au 37. Omettre des éléments expressément demandés échoue au 43. |

### Règles puis Apple

- **Routage**. Sur 48 cas, 47 auraient demandé le modèle. Une seule conservation locale, au cas 41 qui demandait une clarification. Parmi les 47 consultations, 39 dépassent le délai et 8 sont rejetées dans les temps. Les 48 appels Apple du banc primaire ont été faits pour comparer tous les cas.
- **Forme, même sans chronomètre**. Premier motif de rejet sur 48 réponses Apple complètes. Les 39 conservations remplissent des champs qui devaient rester vides. La clarification contient une réécriture. Sept alertes citent un passage hors de la plage de 4 à 100 caractères. La dernière cite le message reçu au lieu du brouillon. Les bornes de longueur, y compris 12 à 320 caractères après normalisation du conseil, sont des contraintes des filtres absentes de la consigne. La longueur des extraits explique des rejets sans prouver une erreur de fond. Ignorer les champs superflus des conservations ne ferait apparaître aucune alerte recevable.
- **Proposition**. Sur 13 alertes réécrivables et trois appels à la pause, aucune variante admise sur les 13 par le parcours complet. Les sorties échouent avant le contrôle final de fidélité `ReviewGuard.permitsProposal`. Un second calcul hors chronomètre applique ce contrôle isolément aux 48 champs remplis, copies comprises. Aucun ne passe. Ce résultat ne mesure pas à lui seul la fidélité sémantique. Le banc distingue champ rempli, admissibilité de la réponse, validation de la variante et proposition retenue. L’admissibilité formelle ne prouve pas la justesse du conseil.

La première lecture IA des réponses Apple anonymisées a été effectuée sans les attendus. Sur les huit alertes brutes, le cas 33 recopie le message et aucune des sept variantes modifiées ne lui paraît utilisable telle quelle. Ce jugement qualitatif ne remplace pas une validation humaine.

| Cas | Erreur observée | Ce qu’il fallait préserver |
|---|---|---|
| 10 et 46 | Apple distingue la confirmation seule du planning demandé. Sa variante au 10 transforme une confirmation en question et inverse les rôles. | Confirmer le créneau en gardant le jour et l’heure. |
| 14 | L’alerte sur l’attaque est pertinente. La variante supprime l’échéance et l’interdiction de republier. | Retirer seulement l’insulte. Maintenir la demande de retrait aujourd’hui et le refus de republication. |
| 29 et 30 | Pour une relance identique, Apple alerte quand elle est invitée et garde le texte quand deux confirmations sont déjà fournies. | Reconnaître si la dernière réponse est périmée. |
| 35 et 39 | La pause peut aider au 35. Au 39, le signal de sécurité urgent déclenche une alerte injustifiée. | Distinguer regret anticipé et consigne de sécurité. Conserver l’urgence au 39. |

## Protocole et limites

- 42 brouillons distincts, dont six paires où seul le dernier message reçu change. Chaque critère D01 à D16 comporte une alerte, une conservation et une ambiguïté. Une paire réussit si les deux décisions sont justes. Un seul exemple par cellule ne permet aucune conclusion statistique par critère.
- Exemples fictifs conçus pour le test. Aucun brouillon complet retrouvé après normalisation des mots et de la casse dans les 53 fichiers Swift, JSON et texte à la racine d’Evaluation à la base. La proximité sémantique avec des exemples antérieurs reste possible. Deux annotations par agents IA de même famille, dont la seconde sans accès à la première, concordent sur 48 décisions. Aucune annotation humaine. Le jeu est désormais exposé et doit être remplacé pour juger une prochaine itération.
- Consigne, cas, attendus et seconde lecture figés par empreintes. Les deux modèles reçoivent uniquement la même consigne et deux champs JSON de données, jamais les étiquettes, les identifiants ni les autres cas. Les sorties complètes partagent quatre chaînes et une limite de 240 jetons. Apple utilise un schéma dynamique et un échantillonnage glouton. OpenAI utilise une sortie structurée stricte et un effort de raisonnement désactivé. Les jetons et garanties de génération diffèrent.
- La matrice par famille, les contrôles et les routages sont disponibles dans le rapport. Le corpus ne couvre pas les textes hostiles de façon systématique, les conversations longues, l’OCR, la modification de sélection, la concurrence ni la diversité réelle des usages. Tout incident sur l’aide, le consentement ou les limites exclut une intégration.

## Reproduire depuis la racine

```sh
python3 -B Evaluation/ModelBench/bench.py --report
python3 -B Evaluation/ModelBench/paired.py
python3 -B Evaluation/ModelBench/bench.py
python3 -B -m unittest discover -s Evaluation/ModelBench
python3 -B Evaluation/ModelBench/bench.py --apple
python3 -B Evaluation/ModelBench/bench.py --decision
```

La première commande recalcule les métriques archivées sans génération. La deuxième compare les deux séries complètes par identifiant sans requête. La troisième compile le moteur local. Les tests spécifiques du laboratoire se lancent séparément des suites historiques et utilisent un transport simulé. Les deux dernières commandes nécessitent un Mac compatible avec le modèle Apple disponible en français. Les fichiers de résultats contiennent des décisions, durées et indicateurs sans texte généré. L’ordre et la présence des 48 cas sont vérifiés. Un passage incomplet se termine avec un code non nul.

### Coût et mesure distante facultative

48 réponses HTTP 200 du modèle figé `gpt-5.4-mini-2026-03-17`, sans refus. 17 466 jetons d’entrée et 2 672 de sortie, soit environ 0,0251 $ US au tarif standard hors remise, contre 0,0248 $ US si seules les 47 consultations du rejeu avaient été facturées. Coût calculé à partir des compteurs, sans vérification de facture. Avant la série complète, une interruption sans réponse HTTP, un échec local d’initialisation du diagnostic et une authentification refusée n’ont fourni aucun résultat ni relevé de consommation. Reprise après correction de la saisie locale de la clé. Les délais des échecs préparatoires sont exclus.

Uniquement sur demande, en local hors CI, lancer `python3 -B Evaluation/ModelBench/bench.py --openai`. L’adaptateur accepte uniquement les fichiers fictifs figés. Il lit une clé fournie au processus ou l’entrée dédiée `NuanceLab-OpenAI` du Trousseau macOS. Ne jamais placer une clé dans l’app, le dépôt, une commande ou un compte rendu. La CI et l’exécution par défaut ne lisent aucune clé. Aucune route réseau n’est ajoutée à iOS.

Chaque lancement explicite tente au plus un appel par cas, sans relance automatique. Estimation prudente pour 48 appels de 0,13 $ US au tarif standard, avec contrôle logiciel à 0,20 $ US. Le montant final dépend de la consommation facturée. Une erreur sans relevé peut laisser un coût inconnu. La limite logicielle ne plafonne pas le compte. Les réponses sont demandées avec `store: false`. Les règles de conservation du fournisseur, notamment pour la prévention des abus, restent applicables. [Modèle et tarifs](https://developers.openai.com/api/docs/models/gpt-5.4-mini) · [Traitement des données](https://developers.openai.com/api/docs/guides/your-data/)

### Suite proposée

1. Garder la frappe et l’indicateur initial hors réseau. Mesurer sur iPhone le temps réel jusqu’au premier signal, les touches perdues et le coût mémoire.
2. En laboratoire, dissocier la décision, le passage et la formulation. Demander des suppressions d’extraits précis quand elles suffisent. Vérifier localement les parties conservées, les conditions et les engagements. Garder la validation de sélection à part.
3. Évaluer sur des paires inédites où la demande explicite du destinataire change le caractère nécessaire d’un détail. Inclure témoins de consentement, d’aide et d’urgence. Ne pas ajuster le seuil sur les 48 cas exposés.
4. Réexaminer un modèle distant seulement pour une relecture volontaire avec autorisation distincte. Aucune expérimentation sur les messages personnels n’est couverte par cette mesure.
