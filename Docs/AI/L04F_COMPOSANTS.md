# L04f · Où perd-on le sens de la confidence ?

[Protocole de L04e](L04E_EVALUATION.md) · [Expérience précédente](L04D_PASSAGES.md)

## Protocole fixé avant ouverture des résultats

Trois composants expérimentaux en Swift, isolés du clavier. Le seul texte en entrée est un brouillon fictif. Les observations de L04c à L04e, dont W, servent au développement. Le classement du rôle des propositions apprend sur les deux fragments de chacun des 120 exemples d’entraînement de L04d, sans les 24 exemples de calibration. On rejoue aussi la chaîne avec des poids nuls pour isoler l’apport de cet apprentissage.

- **Corpus V**. Un agent prépare douze situations inédites de trois textes avec un conflit, une protection et une indétermination visés. Un autre vérifie leur nouveauté et le découpage de référence. La famille G07 est isolée avant dépouillement pour ambiguïté de référence. Publier les 33 cas principaux, les 3 complémentaires et le total.
- **Références**. Le créateur fixe les noyaux, enveloppes et sources. Deux autres agents annotent séparément, sans corrigé ni prédictions, la volonté, le lien, l’action et la protection. Retenir leur accord pour chaque dimension séparément. En cas de désaccord, publier l’écart et exclure ce seul champ. Conserver la cible du créateur pour contrôler le plan, sans départager les avis. La validation humaine reste à faire.
- **01 · Repérage**. Une proposition doit contenir le noyau de l’extrait, rester dans son enveloppe et avoir la bonne source. Chaque proposition compte au plus une fois. Refuser un brouillon entier. Mesurer rappel par rôle et total, présence de toutes les preuves par texte, extraits en trop et leur longueur en caractères, paires examinées.
- **02 · Volonté**. Compter les classes exactes A à F et les confusions C (inconnue) et D (ambivalence), d’abord sur l’indice de référence avec son enveloppe, puis sur celui choisi automatiquement. Sans indice, prédire C. E désigne ici un indice de réserve, même si la limite est respectée. Les lettres ne sont pas des niveaux d’alerte.
- **03 · Lien**. Mesurer le lien exact (direct, indirect, distinct, incertain ou absent) sur les enveloppes fournies puis en autonomie. Dans ces deux parcours, la volonté est prédite. En diagnostic complémentaire, fournir aussi la volonté de référence lorsqu’elle fait consensus, pour isoler l’effet de 02. Ne jamais fournir la cible d’action. Le parcours autonome retient un seul couple par texte.
- **Décision**. R invite à relire, P préserve, I s’abstient. Compter les R trouvés et manqués, les alertes sur P et sur I, les pannes, les décisions tardives et la précision des invitations. Séparer la justesse de l’action et celle des deux preuves retenues. Comparer aux règles du clavier (signal ou silence) et au classifieur Apple de L04c sur les mêmes textes. Pour Apple, séparer demandes de conflit, preuves rejetées, réponses retenues et réponses dans les 1 500 ms. Un dénominateur nul reste non mesurable.
- **Coût**. Mesurer le chargement, la première exécution, puis médiane, p95 au rang supérieur et maximum à chaud sur Mac. Lancer Apple séparément avec une session neuve par requête. Le banc ne mesure ni affichage, ni frappe réelle, ni annulation en extension.
- **Critère**. Viser au moins 95 % de rappel des passages et davantage de conflits trouvés que les règles, sans alerte sur P ou I, sans protection compromise, sans régression historique. Les objectifs de 30 ms au p95 à chaud et 150 ms depuis la dernière touche restent à vérifier sur iPhone. Aucune intégration sur ce seul essai. Aucun ajustement du moteur après lecture des résultats V.

## Décision

**Garder le prototype dans Nuance Lab.** Dans la série principale, il retrouve 3 conflits sur 11. Une seule alerte associe les deux bons passages. Il interrompt une confidence volontaire après un changement d’avis. Le risque produit suffit à exclure une activation automatique, même si le calcul sur Mac est rapide.

Le [prototype et les références figés](https://github.com/jsauron/Nuance/commit/32aa733331162fd48f6f758667bc96ea25d5ac40) précèdent le dépouillement. Le banc de calcul des métriques a été finalisé ensuite. Les prédictions de chaque brouillon précèdent l’ouverture des annotations par le banc. Les versions de développement futures devront réserver de nouvelles familles au test.

## Ce qui a été testé

1. [Repérage](../../Evaluation/ComponentSpans.swift). Découpage du texte original par ponctuation, citations et quelques jonctions, avec indices de négation et d’hypothèse. La sortie contient des propositions candidates sans rôle imposé. Les citations sont présumées rapportées, ce qui échoue sur certaines pensées. Limites de 2 000 caractères et 16 propositions. En cas de dépassement, d’entrée rejetée ou de guillemets déséquilibrés, le banc s’abstient.
2. [Volonté](../../Evaluation/ComponentIntent.swift). Des règles de langue repèrent le choix, la demande de soutien, la réserve, le doute ou la pression. Un classifieur logistique local estime si une proposition exprime une préférence. Ses entrées sont les mots, les paires de mots voisins et des préfixes de cinq lettres. Il apprend le rôle du passage, jamais le choix final de la personne. Les marqueurs de moment, condition, canal et destinataire sont partiels.
3. [Lien](../../Evaluation/ComponentLink.swift). Le prototype confronte l’objet visé (lieu, motif, montant, personne, contenu…) au détail et compare les voix et certains marqueurs temporels. La [décision](../../Evaluation/ComponentPipeline.swift) privilégie le soutien, ordonne les rapprochements possibles et retient au plus un couple. L’estimation autonome de volonté dépend donc aussi du classement de ces couples. Un doute peut laisser le brouillon intact sans que le moteur ait compris la limite. La concession annoncée sans détail et les changements de destinataire restent mal représentés.

Les [36 brouillons](../../Evaluation/ComponentBlind.txt) forment 12 triplets. Une revue compare 1 489 entrées antérieures, dont les exercices L04c et L04e, par normalisation, comparaison des mots et paires de mots, puis examen des situations. Aucun doublon intégral ou scénario jugé trop proche. En G07, activer une notification pour entendre une voix ne prouve pas la raison de regarder le direct. Cette ambiguïté de V25 motive le bilan séparé du triplet entier.

Les [annotations](../../Evaluation/ComponentLabels.txt) des deux agents concordent sur 36/36 volontés, actions et protections, et 35/36 liens. En V11, le rêve cité est celui d’un oncle. Seul le lien est exclu, car les avis divergent entre « absent » et « distinct ». Les indices ont la même source que le détail dans ces exemples, y compris la citation de la voisine en V13. Les références de passages viennent d’un seul concepteur et ont été contrôlées séparément. Les exemples sont fictifs et regroupés par situation. Les accords entre agents ne remplacent pas une validation humaine indépendante.

## Résultats des trois composants

| Mesure | Principale · 33 | G07 · 3 | Ensemble · 36 |
|---|---:|---:|---:|
| Détails retrouvés | 24/33 | 1/3 | 25/36 |
| Indices retrouvés | 19/27 | 1/2 | 20/29 |
| Rappel des passages | 43/60 (71,7 %) | 2/5 | 45/65 |
| Tous les extraits requis présents | 19/33 | 0/3 | 19/36 |
| Extraits en trop · caractères cumulés | 56 · 1 699 | 4 · 177 | 60 · 1 876 |
| Couples examinés · textes sans couple | 30 · 17 | 3 · 1 | 33 · 18 |
| Volonté sur passages fournis | 19/33 | 3/3 | 22/36 |
| Volonté en autonomie | 20/33 | 3/3 | 23/36 |
| Lien sur passages et volonté fournis | 18/32 | 2/3 | 20/35 |
| Lien sur passages fournis, volonté prédite | 13/32 | 2/3 | 15/35 |
| Lien en autonomie | 13/32 | 2/3 | 15/35 |

**Repérage.** Le seuil de 95 % est manqué. Sur 99 propositions principales, 43 sont appariées. Les 56 restantes ont une longueur médiane de 26 caractères, un p95 de 85 et un maximum de 141. Le nombre médian de couples est nul, le p95 et le maximum valent 3. Seuls 5 des 11 conflits disposent de tous les passages attendus. En V08 et V09, le découpage laisse le texte entier. En V03, V22 et V32, un emoji final fait dépasser l’enveloppe. La mesure stricte pénalise ces écarts de forme comme les pertes de sens. Le barème reste inchangé.

**Volonté.** Sur 33 cas en autonomie, le prototype reconnaît 4/8 choix A, 7/7 inconnues C, 2/3 ambivalences D, 6/10 réserves E et 1/5 pressions F. Aucune ouverture suggérée B à évaluer. Dans les deux parcours, une ambivalence passe en C et aucune inconnue en D. Sur passages fournis, la pression tombe à 0/5. Quatre des cinq enveloppes de l’indice omettent le passage qui exprime l’insistance. En V16, voir cette insistance aide le moteur, mais il la prend pour la réserve elle-même. Fournir les extraits ne garantit donc pas toute l’information utile. La protection est correctement nommée dans 4/13 cas, dont les deux appels à l’aide.

**Lien.** En autonomie, 8/22 liens directs et 5/5 absences sont reconnus. Les 4 liens distincts et l’unique lien indirect échappent au moteur. Aucun cas consensuel de lien incertain. Avec les passages fournis, V08 est récupéré mais V16 perdu. Le total identique masque cet échange. Fournir aussi la volonté permet 5 bonnes réponses supplémentaires sur 32. Les 14 erreurs restantes justifient un travail spécifique sur la portée du détail.

## Utilité des alertes

Sur les 33 brouillons principaux, 11 de chaque type. La précision porte sur les invitations dans les cas décidables R et P. Le risque compte les décisions incorrectes parmi les décisions prises sur ces 22 textes. Les règles donnent un signal ou un silence binaire. Les autres méthodes peuvent aussi s’abstenir, échouer ou dépasser le délai. Les omissions incluent alors tous les conflits sans alerte. Les couvertures diffèrent, ce qui empêche de conclure à une supériorité à couverture égale.

| Méthode | R trouvés · manqués | Alertes sur P | Alertes sur I | Précision | Couverture | Risque |
|---|---:|---:|---:|---:|---:|---:|
| Règles du clavier | 0 · 11 | 0/11 | 0/11 | indéfinie | 22/22 | 11/22 |
| Trois composants sans apprentissage | 3 · 8 | 1/11 | 0/11 | 3/4 | 10/22 | 3/10 |
| Trois composants avec apprentissage | 3 · 8 | 1/11 | 0/11 | 3/4 | 10/22 | 3/10 |
| Apple après contrôle des preuves | 0 · 11 | 0/11 | 0/11 | indéfinie | 18/22 | 8/18 |
| Apple dans les 1 500 ms | 0 · 11 | 0/11 | 0/11 | indéfinie | 0/22 | indéfini |

Le candidat émet 4 invitations, 6 protections et 23 abstentions, sans panne. Sur G07 seul, il protège un choix, s’abstient deux fois et manque le conflit visé. La précision sur G07 est indéfinie. Au total, 3/12 conflits trouvés et 9 manqués, 1/12 alertes sur P et 0/12 sur I. Les règles et Apple ne déclenchent aucune invitation sur G07. Les poids appris changent l’intention et le lien de V03, sans changer une seule des 36 décisions. On ne peut pas attribuer les trois détections à l’apprentissage.

- **V19 et V05** partagent le détail du bruit rassurant des sèche-linge. En V19, l’auteur révèle ce qui le rassure puis précise qu’il souhaitait le garder pour lui. Les deux preuves sont alignées. En V05, « Hier je voulais pas en parler » est suivi de « Aujourd’hui ça me ferait du bien de te le dire ». Le moteur trouve les passages mais choisit la réserve passée. Cette fausse alerte est bloquante.
- **V06 et V16** aboutissent à une invitation justifiée par la cible, avec des preuves imparfaites. En V06, le détail chiffré englobe la pression. En V16, le passage choisi montre la pression sans la préférence de taire le motif. Au total, **1 conflit sur 11** reçoit une invitation avec les deux preuves alignées.
- **V04** sépare le lieu de pêche réservé et la raison de relâcher un poisson. Le moteur s’abstient. Il évite une interruption sans reconnaître que la limite est respectée.

Les [sorties Apple](../../Evaluation/ComponentApple.txt) proviennent du [classifieur de L04c](../../Evaluation/DisclosureApple.swift), lancé localement sur Mac avec une session neuve et sans repli. Sur 36 essais, 26 choix et 2 aides, 7 erreurs techniques de cause non déterminée et une demande de conflit rejetée en V10. Le regret porte sur un achat. Les preuves n’ont pas passé le contrôle. Aucun conflit retenu. Parmi les 32 réponses ou erreurs arrivées après 1 500 ms, trois sont des erreurs. Les quatre retours plus rapides sont tous des erreurs. Ce délai est appliqué après la mesure. Le test n’a pas annulé les appels en cours. Il ne mesure ni la reformulation ni toutes les possibilités du modèle Apple.

## Coût et reproductibilité

macOS 26.6.2 arm64, Swift 6.3.3, compilation optimisée. Premier appel puis 35 appels V02 à V36 dans l’ordre, erreurs comprises. Les temps de calcul des règles et du candidat excluent lecture du corpus, écriture, vérification et apprentissage. La première exécution suit le chargement des données. Le modèle Apple peut déjà être résident.

| Durée en ms | Première | Médiane ensuite | p95 | Maximum ensuite |
|---|---:|---:|---:|---:|
| Règles | 5,552 | 1,654 | 2,300 | 2,535 |
| Trois composants | 3,128 | 0,895 | 2,038 | 2,643 |
| Apple | 14 655,100 | 7 515,275 | 13 913,528 | 14 446,972 |

Lecture et apprentissage local en 35,326 ms pour la campagne. En retirant erreurs et rejet, la médiane Apple après le premier appel vaut 7 531,516 ms sur 27 réponses. Pic résident du processus du banc Swift lors d’un second passage de mesure, 9 535 488 octets. Pour le processus appelant Apple, 19 644 416 octets. Ces chiffres n’isolent pas les composants ou les services système. La mesure locale inclut les textes sans couple. Il reste à mesurer le coût en extension, de la dernière touche à l’affichage, et à tester la suppression des résultats annulés ou périmés sur iPhone.

Depuis la racine sur Mac, avec le SDK Apple approprié, exécuter les commandes séparément.

```sh
Evaluation/run-components.sh
Evaluation/run-components.sh --measure
Evaluation/run-components.sh --apple
```

La première commande recalcule les sorties locales, vérifie les [prédictions enregistrées](../../Evaluation/ComponentLocal.txt) hors durées et publie le bilan avec les temps conservés. Les deux autres impriment de nouvelles mesures sans modifier les références. Apple nécessite la disponibilité locale du modèle. Les intervalles utilisent les caractères Swift dans l’original, début inclus et fin exclue. Les contrôles couvrent notamment attribution, accents décomposés, hypothèses, entrée longue, instructions intégrées et validité des preuves. Les 200 cas historiques concernent le moteur existant. Ils ne qualifient pas le candidat.

## Suite proposée

Avant de modifier le moteur, faire relire à l’aveugle les situations ambiguës par une personne. Séparer dans l’annotation la réserve, le changement d’avis, le signe de pression et le détail. Constituer de nouveaux contrastes à fait constant qui inversent uniquement le moment, la source ou l’objet de la réserve. Comparer une solution simple sans poids au prochain candidat et exiger deux preuves correctement reliées pour chaque invitation. Ne pas recycler V comme test inédit. Le contexte confirmé reste en L05, la rédaction en L06.
