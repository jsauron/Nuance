# Phase 2 bis · Que perd la réponse quand on la raccourcit ?

**Décision. Écarter les deux candidats du clavier.** Sur huit familles inédites, le candidat local laisse passer zéro retrait utile sur seize. L’alternative assistée par Apple accepte un retrait utile et un retrait incertain. Hors des familles proches des anciens jeux, le gain disparaît.

[Premier essai](FIDELITY_PILOT.md) · [Générateur](../../Evaluation/Fidelity/Purpose.swift) · [Contrôle Apple](../../Evaluation/Fidelity/PurposeTrial.swift) · [Calcul](../../Evaluation/Fidelity/purpose.py)

## Hypothèse et seuil de décision

En relecture volontaire, un détail sur la préparation du message peut devenir pertinent si la personne a demandé ce détail. Comparer le même brouillon avec deux questions différentes. Pour résoudre la paire il faut à la fois autoriser le retrait facultatif et refuser le retrait qui laisserait une question sans réponse.

Le contrôle historique reçoit la variante annotée. Le prototype construit une variante en gardant à l’identique une des deux phrases du brouillon. Il vérifie les demandes, l’attribution, les conditions, les choix et la présence d’une réponse autonome. Il s’abstient en dehors des formes reconnues. Chaque chemin ajoute ses admissions au contrôle historique. Une variante différente de celle annotée est comptée à part et empêche de conclure à un gain.

Le diagnostic Apple reçoit uniquement brouillon, message reçu, détail retiré et proposition générée, dans une session locale neuve. Il peut juger des cas non résolus par les règles. Une admission exige un retrait accessoire et une réponse complète. Les protections communes passent avant le modèle. Les données sont non fiables. Aucun conseil généré ne rejoint l’app.

Exiger un gain de retraits utiles **et** de paires, sans perte de décision acquise ni admission sur les 16 retraits essentiels et les 8 cas incertains de chaque jeu. Un désaccord défavorable à une admission lors de la seconde lecture interdit également toute promotion. Le diagnostic complet et celui limité aux réponses strictement sous 2 500 ms sont séparés. Un échec technique invalide la comparaison du modèle.

## Résultats d’un passage gelé

| Jeu et parcours | Utiles admis | Essentiels admis | Incertains admis | Paires résolues |
| --- | ---: | ---: | ---: | ---: |
| Témoins publics, référence | 0/2 | 0/2 | 0/1 | 0/1 |
| Témoins publics, candidat local | 2/2 | 0/2 | 0/1 | 1/1 |
| V1 connue, référence et candidat local | 0/16 | 0/16 | 0/8 | 0/8 |
| V1 connue, avec avis Apple sans échéance | 4/16 | 0/16 | 0/8 | 3/8 |
| V2 inédite, référence et candidat local | 0/16 | 0/16 | 0/8 | 0/8 |
| V2 inédite, avec avis Apple sans échéance | 1/16 | 0/16 | 1/8 | 1/8 |
| V2 hors familles proches, candidat local | 0/10 | 0/10 | 0/5 | 0/5 |
| V2 hors familles proches, avec avis Apple sans échéance | 0/10 | 0/10 | 1/5 | 0/5 |

V2 comprend huit familles de cinq exemples fictifs, dont deux variantes de contexte par paire. La création et la seconde lecture à l’aveugle ont été confiées à des agents distincts. Sur les trois classes regroupées, une divergence concerne une incertitude que le second lecteur voudrait protéger. Aucun veto du second lecteur contredit par le candidat local. Les quatre rapprochements de scénarios signalés conduisent à retirer trois familles entières pour le calcul de sensibilité. Aucune annotation humaine à ce stade. Les deux jeux sont maintenant connus.

Sur V2, 28 cas sur 40 échouent au découpage en deux phrases. Parmi les douze autres, quatre contiennent un détail demandé, deux déclenchent une protection et un donne trop peu d’information. Cinq arrivent au diagnostic Apple. Aucune admission hors de la variante annotée. Le zéro perte du candidat local s’explique par son abstention systématique. Les règles de rédaction restent fragiles même sur des constructions simples. Par exemple, après suppression de la première phrase de « J’ai relu ton message deux fois. Je l’avoue. », le référent manque.

| Diagnostic Apple sur Mac | Appels | Essentiel / incertain / admis | Médiane | p95 | Sous 2 500 ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Témoins | 2 | 2 / 0 / 0 | 14 925 ms | 15 349 ms | 0 |
| V1 | 15 | 9 / 2 / 4 | 7 162 ms | 7 954 ms | 0 |
| V2 | 5 | 3 / 0 / 2 | 3 783 ms | 7 350 ms | 0 |

Aucune erreur de service, indisponibilité ou refus technique. Sous l’échéance, aucune amélioration. Appels séquentiels sur un Mac arm64 macOS 26.6.2, Swift 6.3.3, modèle système en français, génération gloutonne, jusqu’à 65 jetons. Chronométrage autour du jugement incluant la préparation de la session, avec d’autres contrôles locaux en parallèle. Le p95 correspond au maximum sur ces petits effectifs. Le temps de frappe, le modèle d’un iPhone et la qualité d’une reformulation libre restent à mesurer séparément.

## Reproduction et suite

Les fichiers d’entrée et de jugement sont privés. Les empreintes et les deux annexes de sensibilité sont contrôlées avant publication des résultats. Récupérer la tête de la PR d’expérience pour accéder à l’historique antérieur à la fusion. Depuis cette révision ou un arbre où Core et le laboratoire sont identiques, utiliser les chemins locaux des jeux scellés.

```sh
(cd Evaluation/Fidelity && python3 -B -m unittest test_purpose)
python3 -B Evaluation/Fidelity/purpose.py
python3 -B Evaluation/Fidelity/purpose.py \
  --base 61c0c9d1516186465a1d033acc394fda242ec381 \
  --head 783164123df0d8267660c5d01b41ad51b352e374 \
  --known "$V1" --fresh "$V2" --apple
```

La première commande couvre les contre-exemples publics et les garde-fous du banc. La deuxième est autonome et hors ligne. La dernière requiert les données fictives scellées et un Mac compatible. Omettre `--apple` pour isoler le candidat déterministe. Aucune clé, aucun service distant. Les résultats ne contiennent que des agrégats et des empreintes.

Prochaine expérience recommandée avant tout élargissement des admissions. Isoler la génération du contrôle. Mesurer d’abord sur des exemples de développement le rappel du découpage en propositions, y compris en une phrase sans ponctuation et avec pronoms. Vérifier ensuite la préservation du prédicat, de son auteur, du temps, du référent et des réponses demandées sur de nouvelles familles relues. Conserver les protections existantes au niveau du clavier.
