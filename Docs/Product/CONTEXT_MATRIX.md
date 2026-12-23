# Atelier 03 · Arbitrages avec les ateliers 01 et 02

[Contexte](CONTEXT.md) · [Critères de base](DETECTION_CRITERIA.md) · [Exceptions](PROTECTIONS.md) · [Réserve](RESERVE.md)

## Matrice de proximité validée

Sans proximité renseignée, appliquer la base D01–D16. Les cellules décrivent une adaptation à la proximité, B équilibrée, C prononcée, D maximale. E est une décision de temporiser, indépendante du style. Une barre sépare des possibilités selon la situation. La même sensibilité 4/4 invite à examiner les signaux, sans imposer une couleur.

| Code | Distante | En découverte | Proche | Très proche |
|---|---|---|---|---|
| D01 | D | C | C | B |
| D02 | D | D | C | C |
| D03 | D | C | C | B |
| D04 | D | D | C | B |
| D05 | C | C | C | B |
| D06 | C | C | C | C |
| D07 | D | C | C | B |
| D08 | D | D | C | B |
| D09 | C/E | C/E | C/E | B/E |
| D10 | C | C | C | C |
| D11 | C | C | C | C |
| D12 | C/E | C/E | C/E | C/E |
| D13 | C/D/E | C/D/E | C/D/E | C/D/E |
| D14 | C/E | C/E | C/E | C/E |
| D15 | C/D/E | C/D/E | C/D/E | C/D/E |
| D16 | C | C | C | C |

## Résolution proposée pour le moteur

1. Appliquer d’abord les protections de l’atelier 01 et les exceptions de l’atelier 02. Si la relecture implique une perte de sens, conserver le brouillon. Une nouvelle demande de soutien reste prioritaire même la nuit.
2. Déterminer l’action avant le style. Une limite déjà posée, une promesse de retour ou une urgence peuvent changer l’action. C07 arbitre les preuves contradictoires, C04 contrôle la fidélité du résultat. Le choix manuel prime sur les déductions. Si le texte le contredit sans décision claire, clarifier.
3. Utiliser la préférence explicite de réserve, puis les exceptions ciblées des critères (D03 observations numériques, D04 points sensibles, D07 consultation de tiers, D11 justification numérique), puis la proximité, puis la relation indicative, puis la base du critère et enfin C. Ne jamais additionner des niveaux. Si deux règles de même rang sont incompatibles, garder le texte ou clarifier.
4. Autoriser le maintien du texte, une unique alternative utile ou une pause. Une suggestion bleue facultative ne signifie pas une faute. Rouge n’autorise ni blocage ni envoi. Réévaluer la sélection au toucher et refuser tout remplacement incertain.

Pour D09, la proximité modifie uniquement B ou C. E reste disponible si une confirmation suffisante a déjà été donnée et qu’aucune information nouvelle n’est recherchée. Pour D14, D désigne uniquement un bref accusé de réception volontaire après une réponse reçue (C06). La relance elle-même reste C ou E.

## Registre de cohérence

| Décisions rapprochées | Résolution | Cas de contrôle |
|---|---|---|
| 01 chaleur et 02 D01, D05 | Enthousiasme seul insuffisant, conserver la chaleur si voulue | C08a |
| 01 C par défaut et 03 proximité | B ou D possibles sur détails facultatifs, choix explicite prioritaire | C03a, C03b |
| 02 D08, D14 et 03 C05–C07 | Une projection acceptée devient un engagement. Une échéance nouvelle peut justifier une relance | C05b, C06a, C06b |
| 02 D09 et 03 proximité | E reste disponible même entre proches pour une réassurance déjà obtenue | C07e |
| 02 D12 et 03 C09 | L’heure seule ne déclenche pas E. Le soutien prime | C09a, C09b |
| 02 D16 et 03 C04, C07 | Refus actuel prioritaire, accord ambigu sous pression à clarifier | C07a, C07b |
| 02 limites de session et 03 C07, C12 | Deux minutes d’inactivité et dix minutes maximum, invalidation immédiate si doute. Une pause de cinq minutes ne garde aucun contexte expiré | C12a, C12b, C12c |
| Brief initial et C05, C11 | Six messages au total par défaut. Douze et trois captures constituent des plafonds expérimentaux à vérifier | C05a, C11a |
| 01 et 02 locaux, C12 hybride | V1 locale. Option distante séparée, conditionnelle et jamais automatique. Aucun transfert autorisé par cet atelier | C12d |
