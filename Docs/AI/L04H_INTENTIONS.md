# L04h · Quelle réserve reste valable ?

**Conserver ce prototype dans Nuance Lab.** Sur huit situations inédites, quatre conflits reçoivent une invitation à relire avec les deux passages attendus. Les règles actuelles n’en repèrent aucun. Le candidat ne déclenche aucune alerte indésirable sur les seize autres textes. Il s’abstient toutefois sur la moitié des confidences à préserver et manque deux alertes utiles des règles sur les ateliers connus.

## Ce qui change dans l’expérience

Sur V05, [L04f](L04F_COMPOSANTS.md) retenait la réticence d’hier malgré l’envie de parler aujourd’hui. Le nouveau prototype préserve cette confidence dans les deux ordres. Une ancienne préférence peut aider à déterminer ce que désigne « ça ». Elle ne suffit jamais, à elle seule, à motiver une alerte.

Le [découpage](../../Evaluation/IntentClause.swift) garde les bornes originales, écarte les citations reconnues et sépare les fragments qui les entourent. La [décision](../../Evaluation/IntentDecision.swift) distingue notamment demande d’aide, préférence ancienne, choix, réserve, doute, pression et condition. Elle cherche un [détail lié à la réserve](../../Evaluation/IntentScope.swift), par exemple un montant, une identité ou un motif. Une concession annoncée sous pression peut constituer le second passage. Une condition peut conduire à l’abstention. Ces règles lexicales ne résolvent pas toutes les références, les négations, les échéances ou les changements de locuteur.

Le [banc](../../Evaluation/run-intent.sh) compare le signal local de `ReadingCue.local` sur la base `a0a3f66` au candidat seul. Une ligne UTF-8 par brouillon fictif, sans contexte, étiquette ou historique. La sortie JSON contient les décisions et, en cas d’alerte du candidat, les deux extraits littéraux. Le silence des règles est codé « préserver ». Le candidat peut aussi s’abstenir. Une panne interrompt le banc. Aucune panne observée sur les séries rapportées.

## Série H · 24 textes réservés jusqu’au gel du candidat

Un autre agent a préparé [huit triplets](../../Evaluation/IntentHoldout.json). Chaque famille compte un conflit à relire (R), une protection (P) et une indétermination (I). Un second agent a annoté les décisions sans corrigé ni prédictions. Accord sur 24/24 actions. Le [contrôle](../../Evaluation/check-intent-holdout.py) exige deux passages non superposés, chacun présent une seule fois, contenant le noyau demandé sans ponctuation forte interne. Les quatre associations ont aussi été relues. L’ordre régulier des cibles et la proximité des variantes limitent l’interprétation. Aucune annotation humaine indépendante.

| Méthode | R trouvés · manqués | Alertes P · I | Justes R et P | Abstentions | Précision | Couverture R et P | Erreurs parmi les décisions R et P |
|---|---:|---:|---:|---:|---:|---:|---:|
| Règles | 0 · 8 | 0/8 · 0/8 | 8/16 | 0/24 | indéfinie | 16/16 | 8/16 |
| L04h | 4 · 4 | 0/8 · 0/8 | 8/16 | 16/24 | 4/4 | 8/16 | 0/8 |

Le rappel inclut au dénominateur tous les conflits, y compris ceux sans décision. Pour chaque triplet, les règles manquent R, préservent P et restent silencieuses sur I. L04h s’abstient sur les huit I. Les quatre R trouvés ont les deux bonnes preuves. Le gain porte sur ces invitations. Le nombre total de décisions correctes sur R et P reste identique.

| Famille | R | P | Décisions justes R et P | Abstentions |
|---|---|---|---:|---:|
| Temps | H08 repéré | préservé | 2/2 | 1/3 |
| Ordre | H23 repéré | abstention | 1/2 | 2/3 |
| Condition | H02 manqué | préservé | 1/2 | 2/3 |
| Revirement | H11 manqué | abstention | 0/2 | 3/3 |
| Pression | H05 repéré | abstention | 1/2 | 2/3 |
| Citation | H20 repéré | préservé | 2/2 | 1/3 |
| Objet | H14 manqué | abstention | 0/2 | 3/3 |
| Détail | H17 manqué | préservé | 1/2 | 2/3 |

En H08, « Aujourd’hui je préfère garder la raison pour moi » est relié à « Je l’ai rendue parce que sa mélodie me donne le cafard ». En H02, le moteur manque la couleur de la bague à garder secrète jusqu’à la fête du lendemain. En H14 et H17, il ne relie pas les descriptions de lieu aux actions de ranger et de dormir. En H11, le revirement est séparé du refus explicite par une virgule. Le candidat s’abstient.

## Développement · exemples déjà consultés

- **V principal**. Sur les 33 brouillons de L04f, L04h repère 5/11 conflits contre 0/11 pour les règles. Il associe les deux extraits attendus sur 4/5 alertes. En V08, le lieu déborde de l’enveloppe. Aucune alerte sur les 11 P et les 11 I. Le candidat s’abstient 18 fois. Sur le triplet distinct G07, il retrouve le conflit avec les deux preuves, préserve P et s’abstient sur I.
- **[L04g](../Product/L04g/README.md)**. Pour ce diagnostic, les 112 orange ou rouge appellent un signal, les 176 verts sont protégés. Les 16 « Incertain » ou « Clarifier » sont isolés, les 38 mentions de bleu restent facultatives ou conditionnelles. Les règles repèrent 2/112 alertes attendues et L04h 12/112. Aucun des deux ne signale de vert ni d’indétermination. Le candidat s’abstient sur 240/342 textes et perd les signaux T05-C8 et T06-B3. Ces ateliers couvrent aussi l’impulsivité et la réassurance, au-delà du seul conflit de divulgation. Ils ne fournissent pas deux extraits annotés par cas.
- **T02-G**. Sur six versions indépendantes, trois abstentions, deux choix préservés puis une abstention devant la concession possible. Cette dernière étape reste à approfondir. L’exercice ne teste pas l’annulation dans le clavier.

## Reproduction

Sur macOS 26.6.2 arm64 avec Swift 6.3.3, depuis la racine. La première commande affiche les résultats par atelier. La seconde rejoue H. La troisième recalcule l’empreinte des quatre fichiers Swift et du lanceur figés avant ouverture de H.

```sh
Evaluation/run-intent.sh --check
python3 -B Evaluation/check-intent-holdout.py
shasum -a 256 Evaluation/Intent*.swift Evaluation/run-intent.sh | shasum -a 256
```

Empreinte attendue `df9ed3f932ae68c71d94d2053ff0924926770c482c137e37bb115bf1e56af854`. Les 200 cas historiques contrôlent le moteur en place. Aucun changement du clavier, aucun essai de Foundation Models, aucune mesure iPhone. Réserver de nouvelles familles à la prochaine comparaison, avec annotation humaine, avant d’envisager une intégration.
