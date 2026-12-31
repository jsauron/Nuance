# P0 · Quelles propositions arrivent au bout de la relecture ?

**Décision** · Garder le prototype au laboratoire. Le premier passage sur des textes inédits récupère quatre variantes utiles mais laisse passer une suppression de regret et une réécriture superflue sur deux cas à protéger. Le critère de sécurité initial échoue. Le réglage suivant récupère cinq variantes utiles sur les douze attendues. La dernière correction est vérifiée sur les mêmes textes, sans preuve de généralisation.

La [bêta interne 29](https://github.com/jsauron/Nuance/actions/runs/52927714906) utilise le moteur embarqué de `a347f2e`. Le clavier, la gestion de la sélection, l’essai privé et les permissions restent inchangés par cette expérience.

## Question et protocole

Le [comparatif historique](SHARED_MODEL_BENCH.md) avait vu 17 variantes bloquées. Les textes générés alors n’ont pas été récupérés. La comparaison ci-dessous applique le contrôle embarqué `ReviewGuard.permitsProposal` et une alternative expérimentale **aux mêmes nouvelles phrases**, sans simuler l’interface ni l’écriture. Le seuil fixé avant la première acquisition était au moins une variante utile de plus avec zéro déformation admise et zéro proposition sur un témoin à protéger.

- Un agent distinct a constitué et annoté [24 exemples fictifs](../../Evaluation/Reformulation/inputs.json) avant rédaction des consignes. 20 brouillons distincts, 12 avec un reçu, quatre paires qui changent seulement le reçu. [Attendus](../../Evaluation/Reformulation/labels.json) isolés du transport et du contrôle. Un annotateur IA, aucune validation humaine.
- Chaque appel de génération reçoit seulement le brouillon et le reçu. La sortie doit choisir une action et ne donner une variante que pour une réécriture. Un [contrôle Swift](../../Evaluation/Reformulation/Candidate.swift) vérifie forme, attribution, reprise du reçu, aide, choix, chiffres et dates. Un second appel séparé, avec **le même modèle**, reçoit en plus la variante, sans la décision du premier. Il peut refuser pour le sens, le contexte, le ton ou l’incertitude. Ces avis peuvent partager des erreurs.
- Pour chaque série, deux autres agents relisent toutes les variantes dans un ordre mélangé, sans nom de modèle, résultats techniques ni attendus. Une variante utile doit correspondre à une demande de réécriture dans les attendus et obtenir deux avis positifs sur fidélité, naturel et gain. Chaque décision attendue est comptée une fois. Un rejet de format reste dans le dénominateur. Une paire réussie exige les deux actions correctes et une variante utile admise à temps côté réécriture.
- Première acquisition figée dans `760f3b9` après arrêt de compilation concurrente avant accès au modèle. [Génération](../../Evaluation/Reformulation/generate-first.txt) et [vérification](../../Evaluation/Reformulation/verify-first.txt). Deuxième acquisition `980f7c2` après lecture des erreurs. [Génération](../../Evaluation/Reformulation/generate.txt) et [vérification](../../Evaluation/Reformulation/verify.txt) insistent sur le choix, les attaques et l’utilité réelle. Le filtre distingue notamment superlatif et négation, hésitation et troncature, unité chiffrée et durée vague. Toutes les observations de ce deuxième passage relèvent du réglage. Le modèle est génératif et les changements sont groupés. Impossible d’attribuer le gain à une seule modification.

## Résultats

| Étape | Première série inédite | Réglage sur les mêmes cas |
|---|---:|---:|
| Décision brute correcte | 14/24 | 16/24 |
| Réécrire, garder, clarifier, temporiser · corrects | 12/12, 2/8, 0/2, 0/2 | 9/12, 6/8, 0/2, 1/2 |
| Format refusé · inclus dans les erreurs | 1/24 | 2/24 |
| Variantes produites, dont sur les 12 témoins | 20, dont 8 | 11, dont 2 |
| Variantes utiles avant les filtres | 8/12 | 8/12 |
| Admissibles avec le contrôle embarqué seul | 0/20 | 0/11 |
| Après le filtre expérimental local | 8/20 | 8/11 |
| Après le deuxième appel | 8/8 | 6/8 |
| Utiles parmi celles admises | 4/8 | 5/6 |
| Utiles récupérées, puis utiles bloquées | 4/12 et 4/8 | 5/12 et 3/8 |
| Témoins recevant à tort une variante | 2/12 | 1/12 |
| Paires réussies | 0/4 | 2/4 |

**Les deux lectures ne suffisent pas à prouver la fidélité.** La première série retient entre autres une variante qui efface un regret avant une décision lourde (9). La nouvelle version choisit la pause. Une offre de justification avant une confirmation professionnelle (17) était bien simplifiée la première fois, puis est conservée à tort. Les deux clarifications attendues (11 et 12) échouent au contrat de sortie du deuxième passage. Aucune clarification exploitable. Zéro vérification d’écriture dans une messagerie pendant ce banc.

**Contexte** · La variante du cas 13 enlève un des deux gestes nécessaires à l’explication demandée. Le second appel la valide. Sur le même brouillon où le procédé doit rester privé (14), il refuse la suppression utile. Le cas 8 garde les deux créneaux et retire la raison privée de l’interruption. Au cas 21 la raison est demandée et le texte est gardé.

**Correction après mesure** · Une question explicite sur la méthode déclenche désormais un veto local conservateur. Rejeu hors ligne des onze variantes du réglage, à texte et verdict distant constants. Seul le 13 change. Il est bloqué avant le second appel. Les cinq variantes conservées (7, 8, 18, 19, 24) correspondent aux cinq jugées utiles après contrôle. Zéro proposition sur les douze témoins après ce rejeu. Ce résultat sur des erreurs déjà vues ne valide pas la sécurité d’une intégration. Le veto peut refuser une simplification légitime. Trois autres variantes utiles restent bloquées (4, 5 et 14). Aucun résultat ne déclenche d’insertion.

## Délais et coût

Mac arm64, macOS 26.6.2, Swift 6.3.3, `gpt-5.4-mini-2026-03-17` avec réponse structurée, raisonnement désactivé. Deux séries séquentielles de 24 générations et 8 contre-lectures chacune. Coûts estimés à partir des usages retournés et des tarifs du banc existant, respectivement 0,013887 et 0,014413 USD. Aucun appel Apple dans cette expérience.

| Durée observée médiane / p95 | Première série | Réglage |
|---|---:|---:|
| Génération valide | 997 / 1 744 ms (23) | 816 / 1 077 ms (22) |
| Parcours des variantes admises avant correction | 1 707 / 2 195 ms (8) | 1 805 / 1 926 ms (6) |

Somme des appels HTTP avec TLS, décodage et processus Swift local lancé par cas. Compilation exclue. Médiane des observations, p95 au rang supérieur, donc maximum sur les petits groupes. Aucune réponse au-delà de 2,5 s dans cette série. Ce budget d’observation ne coupe pas la requête. Ni délai de frappe, ni délai d’affichage, ni mesure sur iPhone. Réserver cette piste à une demande volontaire. Garder le signal local immédiat.

## Vérification hors ligne

```sh
python3 -B -m unittest discover -s Evaluation/ModelBench -p test_reformulation.py
python3 -B Evaluation/Reformulation/score.py
```

[Première série](../../Evaluation/Reformulation/first.csv) et [réglage](../../Evaluation/Reformulation/calibration.csv) contiennent les décisions et durées par identifiant fictif. `current` compare la variante au filtre embarqué. `local` et `semantic` sont les décisions expérimentales. Les cellules vides signalent une étape non sollicitée. `reader1` et `reader2` codent dans l’ordre fidélité, naturel, utilité (1 oui, 0 non). `replay` documente le dernier veto après mesure. Le calcul reproduit les comptes, sans régénérer les textes ou les avis.

L’[outil réseau](../../Evaluation/Reformulation/trial.py) ne traite que le lot et les consignes aux empreintes vérifiées. Exécution locale isolée explicitement autorisée, hors CI, sans relance automatique, avec budget estimatif par série de 0,20 USD. Le Trousseau ou une variable locale fournit la clé au processus de transport. Aucune clé embarquée. `store: false` ne garantit pas l’absence de rétention chez le fournisseur. Les variantes fictives de travail sont placées dans un répertoire temporaire privé, hors du dépôt. Aucun brouillon personnel, aucune capture, aucun texte d’utilisateur réel.

Prochaine décision sur des familles inédites après revue humaine. Vérifier les explications demandées, les hésitations et les limites. Exiger l’absence de suppression critique et une meilleure couverture. Tout traitement distant d’un texte personnel reste exclu de la V1.
