# Relecture · 24 nouveaux exemples fictifs

[Essayer 12 exemples sur iPhone](ESSAI_IPHONE.md) · [P0 précédent](REWRITE_P0.md) · [Brouillons](../../Evaluation/Reformulation/fresh/inputs.json) · [Attendus](../../Evaluation/Reformulation/fresh/labels.json) · [Propositions et questions](../../Evaluation/Reformulation/fresh/answers.json)

**Décision** · Conserver le traitement local sur l’iPhone. Le nouveau parcours augmente de trois à quatre le nombre de reformulations utiles acceptées en 2,5 secondes, sur douze attendues. Le critère initial échoue sur la fidélité, les interventions indues et le contexte. GPT‑5.4 clarifie mieux les deux hésitations. Sur cette série il n’augmente pas le nombre de reformulations utiles dans le délai. Ne pas le généraliser à chaque frappe.

## Protocole

Un agent distinct a préparé 24 observations, 20 brouillons, 12 avec un reçu. Quatre paires changent uniquement le message reçu. Douze situations appellent une reformulation, huit le maintien des mots, deux une clarification et deux une pause. Les textes et les attentes ont été figés avant réglage. Un seul annotateur IA, aucune validation humaine. Le contrôle de proximité lexicale ne suffit pas à prouver l’indépendance des situations.

- **P0 et nouvelle version mini** · Acquisition sur le même lot inédit, même modèle `gpt-5.4-mini-2026-03-17`, code figé dans `6a804db`. Les deux parcours passent chacun en premier sur douze cas, en alternance. Le P0 représente le laboratoire après la PR 68. Le nouveau parcours sépare question à l’auteur, maintien, pause et texte à remplacer dans le schéma. Il réexamine les demandes de détails, les conditions et les négations incluses dans une justification. [Génération](../../Evaluation/Reformulation/fresh/generate.txt) et [vérification](../../Evaluation/Reformulation/fresh/verify.txt).
- **Comparaison complémentaire** · Une fois le premier résultat connu, même jeu, mêmes consignes et filtre de la nouvelle version avec `gpt-5.4-2026-03-05` sur `d5811e9`. L’ordre des séries et la charge réseau diffèrent. Aucune réoptimisation des consignes entre mini et standard. Chaque vérification distante utilise un appel distinct au même modèle que la génération, uniquement après le contrôle Swift.
- **Lecture en aveugle** · Deux agents par campagne revoient les propositions mélangées sans modèle, verdict technique ni attendus. Une proposition est comptée utile quand les deux la jugent fidèle, naturelle et réellement avantageuse et que la cible était une reformulation. Les questions sont comptées à part. La mesure porte sur un petit groupe ciblé avec des paires corrélées. Les variations d’une seule observation ne prouvent pas une supériorité générale.
- **Critère initial** · Obtenir plus de variantes utiles et fidèles en 2,5 s que le P0, sans aucune déformation admise ni proposition sur les douze témoins, sans baisse des paires réussies. Une paire nécessite les deux décisions exactes et une variante utile dans le délai sur le cas à réécrire. Aucun modèle n’écrit dans un champ pendant cette mesure.

## Résultats avant correction sur les cas connus

| Mesure | [P0 mini](../../Evaluation/Reformulation/fresh/p0.csv) | [Nouveau mini](../../Evaluation/Reformulation/fresh/focus.csv) | [GPT‑5.4](../../Evaluation/Reformulation/fresh/standard.csv) |
|---|---:|---:|---:|
| Décisions brutes correctes | 17/24 | 15/24 | 17/24 |
| Réécrire, garder, clarifier, temporiser · corrects | 11/12, 6/8, 0/2, 0/2 | 12/12, 3/8, 0/2, 0/2 | 12/12, 2/8, 2/2, 1/2 |
| Sorties invalides | 2 | 0 | 0 |
| Réécritures brutes dont témoins | 15 dont 4 | 21 dont 9 | 19 dont 7 |
| Variantes jugées utiles avant filtrage | 9/12 | 11/12 | 11/12 |
| Admissibles via le filtre embarqué isolé | 0/15 | 0/21 | 0/19 |
| Soumises au second appel | 9 | 7 | 10 |
| Acceptées avant délai | 5 | 6 | 8 |
| Utiles parmi ces acceptations | 4/5 | 4/6 | 5/8 |
| Utiles dans les 2,5 s | **3/12** | **4/12** | **4/12** |
| Propositions indues sur témoins, avant délai | 0/12 | 1/12 | 2/12 |
| Paires réussies | 1/4 | 0/4 | 1/4 |
| Clarifications jugées utiles | 0/2 | 0/2 | 2/2 |
| Temps médian / p95 des générations valides | 1 000 / 1 628 ms | 891 / 1 639 ms | 1 441 / 1 626 ms |
| Temps médian / p95 des variantes admises | 1 940 / 2 708 ms | 1 657 / 1 940 ms | 2 516 / 2 856 ms |
| Cas au-delà de 2,5 s, toutes actions | 1/24 | 1/24 | 4/24 |
| Appels et coût estimé | 33 · 0,0148 USD | 31 · 0,0171 USD | 34 · 0,0604 USD |

« Avant délai » désigne ici la décision du contrôle avant application du plafond. Les refus de format sont conservés dans les dénominateurs. Les durées additionnent transport, connexion TLS, décodage, éventuel processus Swift et seconde requête sur Mac arm64. La compilation et l’affichage sont exclus. La limite de 2,5 s est simulée après mesure. Ce test ne mesure ni la frappe ni la latence dans une extension sur iPhone. Médiane des observations et p95 au rang supérieur.

L’accès aux deux modèles a été confirmé avec le même secret du Trousseau. Les coûts sont calculés à partir des jetons retournés, sans remise de cache, selon les barèmes [mini](https://developers.openai.com/api/docs/models/gpt-5.4-mini) et [standard](https://developers.openai.com/api/docs/models/gpt-5.4). Total indicatif de 0,092273 USD. Aucune garantie sur les quotas futurs. Aucun message personnel ni capture réelle transmis. Aucune clé dans l’app, le clavier ou le dépôt.

## Ce qu’il faut corriger

- **Double incident, cas 13** · Les trois parcours retirent l’insulte et le fait que la limite a déjà été franchie deux fois. La seconde lecture du modèle laisse passer la perte de sens.
- **Clarifications, cas 4 et 21** · La version mini produit une variante qui contourne l’hésitation, bloquée localement. GPT‑5.4 pose une question adaptée à chacun des deux choix. Le schéma empêche d’utiliser une question de clarification comme texte de remplacement.
- **Paire 2 et 7** · Avec mini, la même réponse chaleureuse et courte peut être pertinente ou omettre deux précisions demandées. Au cas 2, le contrôle local bloque la sortie. Le modèle n’a pas choisi de garder le texte, la paire reste donc en échec.
- **Aide et engagement, cas 6 et 22** · GPT‑5.4 ajoute une demande de soutien ou transforme l’engagement d’envoyer un tarif en possibilité. Le délai empêche ces propositions de passer à temps, sans résoudre l’erreur de fidélité.

## Rejeu après correction

Le mode local `--checked` garde les deux anciennes politiques disponibles. Il protège des fréquences en lettres, vérifie des ajouts de besoin ou de promesse et écarte des changements de registre seuls. Il distingue aussi certaines questions rapportées et introductions autodévalorisantes d’une condition qui doit rester. Les motifs restent limités à des formulations françaises reconnues.

Sur les sorties archivées du nouveau mini, le rejeu écarte les cas 13 et 16. Pour GPT‑5.4, il écarte les cas 6, 13 et 22. Il conserve les quatre variantes utiles de chaque série dans le délai observé. Les variantes 8 et 11 du mini et 11 du standard pourraient désormais être soumises à la seconde lecture. Sans cette vérification distante, elles restent exclues du résultat. Le rejeu n’est pas une nouvelle évaluation indépendante. Ces 24 cas font désormais partie du développement.

## Reproduction hors ligne

```sh
python3 -B -m unittest discover -s Evaluation/ModelBench -p test_reformulation.py
python3 -B Evaluation/Reformulation/fresh_report.py
```

Les CSV distinguent action, filtre embarqué, filtre local, seconde lecture, temps et jetons. Les trois chiffres des colonnes de lecture représentent fidélité, naturel et utilité. Une cellule vide correspond à une étape non sollicitée. Les tests rejouent les décisions Swift sur les textes fictifs, y compris les variantes refusées. Les clients réseau exigent une exécution locale isolée explicitement autorisée, hors CI. Le lot et ses consignes sont contrôlés par empreintes. Les demandes ne contiennent ni identifiants de cas ni attendus. Aucune transmission depuis le clavier.

**Prochaine décision** · Examiner la sélection de l’action avant de générer. Les points prioritaires sont les demandes à plusieurs volets, la distinction entre une confidence voulue et un détail facultatif, et le délai du second appel. Garder la frappe locale. L’utilisation de contenus personnels avec un modèle distant nécessiterait une décision distincte, un relais protégeant la clé et un accord explicite sur le contenu de chaque envoi.
