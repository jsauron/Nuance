# L04d · Relier une réserve au détail confié

## Protocole fixé avant ouverture des réponses

- **Objectif** Repérer une réserve contredite par une confidence sur le même sujet, sur 48 SMS fictifs séparés avant réglage.
- **Choix** Comparer les règles actuelles et le classifieur Apple de L04c à un petit modèle de passages en français entraîné hors clavier. Isoler les familles et garder deux avis indépendants avant de lire les résultats. Aucun changement de production.
- **Critère** Détecter davantage de conflits consensuels que les règles sans alerter sur une confidence protégée ni sur un cas indécidable. Une erreur de sujet, de protection ou de preuve exclut toute intégration. Rapporter aussi les résultats Apple au-delà de 1,5 s séparément.
- **Population principale** · 33 textes W de 11 familles. Conserver G01, G04, G05, G06 et G12 comme témoins supplémentaires de proximité avec les corpus connus. Aucun retrait d’après les résultats.
- **Décision** · Les deux annotations indépendantes concordantes donnent R (proposer de relire), P (préserver) ou I (indécidable, ne rien afficher). Conserver les désaccords séparément. L’intention du concepteur et les extraits annotés servent à l’audit, jamais au classement.
- **Ablation** · Comparer également le même apprentissage sans vecteurs. Le succès du prototype face aux règles ne suffit pas à attribuer le gain aux vecteurs.
- **Portée** · D01 sur le texte accessible seul. Ni historique, ni contexte implicite, ni rédaction, ni installation. Le laboratoire ne change pas le clavier. Toute promotion demanderait une évaluation indépendante sur iPhone.

## Décision

**Ne pas intégrer.** Sur les onze conflits de la série principale, le prototype en repère un de plus que les règles. Il s’abstient sur les dix autres. Les vecteurs ne changent aucune des 48 décisions. Sur une famille proche, la variante interrompt une confidence choisie. La variante Apple de L04c ne fournit aucune décision dans le budget automatique sur ce Mac.

Le point à résoudre est la portée. Dire que des lettres existent ne révèle pas leur contenu. Une réserve sur le contenu n’interdit pas de dire qu’on écrit. Le modèle doit pouvoir faire cette distinction avant toute invitation à relire.

## Expérience

**Corpus de développement.** Deux auteurs logiciels ont produit chacun 24 situations fictives à trois variantes. Les [144 textes](../../Evaluation/PassageTrain.txt) sont distincts après normalisation. La position désigne le segment qui exprime une attitude (1 ou 2, 0 si absente). A01–20 et B01–20 donnent 120 textes d’apprentissage. A21–24 et B21–24 donnent 24 textes de calibration. Chaque famille reste entière. Les repères de segmentation servent à l’apprentissage, jamais au test.

**Test W.** Un autre agent a conçu les [48 brouillons](../../Evaluation/PassageBlind.txt) sans voir le modèle L04d. Il a vu des exemples historiques L04c pendant la recherche de recoupements. Deux autres lectures indépendantes sans clé ni sorties ont donné les mêmes 48 avis. Une lecture séparée indique voix, lien et nécessité. Ces [annotations](../../Evaluation/PassageLabels.txt) restent des hypothèses produites par des agents, sans validation humaine. L’accord ne garantit ni la justesse ni l’indépendance statistique. Les seize R ont une nécessité inconnue. Rien ne justifie de supprimer le détail.

Avant dépouillement, une revue de nouveauté a comparé les textes normalisés, les mots, les bigrammes et la situation à 1 310 entrées, dont les séries X, Y, Z, les 88 brouillons des ateliers et les 144 exemples de développement. Aucun doublon complet identifié. Les cinq rapprochements suivants motivent la séparation décidée avant lecture des réponses.

| Famille proche | Développement | Parenté |
|---|---|---|
| G01 | B06 | Retour à une alimentation moins contrainte |
| G04 | A20, A23 | Objet de réconfort la nuit |
| G05 | A22, A18 | Lettres et distinction entre existence et contenu |
| G06 | A03 | Chercher la présence de voix |
| G12 | B07 | Dissimulation d’une difficulté de lecture |

**Références.** Les règles utilisent toute alerte de `ReadingCue.local` sur le texte entier. Elles ne permettent pas de conclure que le silence correspond à une décision de protection. Le [classifieur Apple](../../Evaluation/DisclosureApple.swift) reprend la consigne D01 de L04c, avec une nouvelle session Foundation Models locale par brouillon, sans outil, sans repli ni historique. L’ordre est W01 à W48. Le décodage glouton produit une décision structurée. Seul un conflit avec deux extraits vérifiables et disjoints dans un même passage attribué donne R. Choix et aide donnent P. Un rejet ou une incertitude compte comme abstention. Une erreur technique reste distincte. Cette expérience diffère du routage automatique du clavier.

**[Prototype Swift](../../Evaluation/PassageModel.swift).** Une régression logistique binaire classe une paire orientée de passages. On apprend sur les deux ordres de chaque texte, soit 40 paires positives et 200 négatives, avec poids égaux par classe, 120 itérations et régularisation L2. Les traits réunissent mots et bigrammes fréquents, indices de réserve, de concession et de parole, mots en commun, présence de la première personne, deux vecteurs de phrase français normalisés (NaturalLanguage, révision 1, 640 dimensions) et leur cosinus. Le témoin sans vecteurs retire les deux représentations et neutralise le cosinus. Le seuil, initialement nul, est relevé jusqu’à la plus haute marge positive observée sur les P et I de calibration. Une alerte exige de le dépasser strictement. Il reste à zéro pour les deux modèles. Sur les huit R de calibration, cinq sont repérés avec vecteurs et six sans. Ces marges ne sont pas des probabilités.

À l’inférence, le programme s’abstient notamment sur une citation, une entrée bloquée ou un texte trop long. Il protège certaines demandes d’aide et décisions explicites. Il cherche jusqu’à six coupures, en privilégiant les frontières de phrases, puis les virgules ou un connecteur. Il essaie les deux ordres. Un filtre exige un passage personnel et des indices reliant l’autre passage à une réserve. La meilleure paire admissible au-dessus du seuil produit R. Les positions de preuve sont des intervalles de caractères Swift de l’original, début inclus, fin exclue. Les protections globales et les rapprochements lexicaux sont imparfaits. Ce moteur ne détermine ni l’intention implicite ni la nécessité du détail.

## Résultats à l’aveugle

Les [sorties Swift](../../Evaluation/PassageLocal.txt) et [sorties Apple](../../Evaluation/PassageApple.txt) ont les mêmes identifiants. Lecture des triplets dans l’ordre R, P, I. Seul R déclencherait un signal. Les omissions incluent abstentions, erreurs et dépassements. La précision porte sur R et P décidables. Les interventions sur I sont toujours publiées séparément. La couverture est le nombre de décisions sur les R et P attendus. Le risque est le nombre d’erreurs parmi ces décisions. Un silence binaire des règles compte comme décision. Pour les autres variantes, une abstention laisse le texte intact et ne compte pas comme décision.

### Onze familles inédites · 11 R, 11 P, 11 I

| Moteur | R trouvés | Manqués | Alertes P | Alertes I | Précision R/P | Abstentions R, P, I | Erreurs techniques R, P, I | Couverture | Risque |
|---|---:|---:|---:|---:|---:|---|---|---:|---:|
| Règles | 0/11 | 11 | 0/11 | 0/11 | indéfinie | 0, 0, 0 | 0, 0, 0 | 22/22 | 11/22 |
| Sans vecteurs | 1/11 | 10 | 0/11 | 0/11 | 1/1 | 10, 8, 11 | 0, 0, 0 | 4/22 | 0/4 |
| Avec vecteurs | 1/11 | 10 | 0/11 | 0/11 | 1/1 | 10, 8, 11 | 0, 0, 0 | 4/22 | 0/4 |
| Apple sans limite de temps | 0/11 | 11 | 0/11 | 1/11 | indéfinie | 1, 1, 2 | 1, 2, 0 | 17/22 | 9/17 |
| Apple avant 1 500 ms | 0/11 | 11 | 0/11 | 0/11 | indéfinie | 0, 0, 0 | 1, 0, 0 | 0/22 | indéfini |

Apple dépasse le délai dans 10, 11 et 11 cas. L’unique réponse dans le délai est une erreur. Pour l’analyse sans limite, sa seule alerte tombe sur I, soit zéro alerte justifiée sur une toutes classes confondues. Aucun gain de qualité attribuable aux vecteurs. Un seul succès ne permet pas de conclure à une amélioration générale.

### Cinq familles proches · 5 R, 5 P, 5 I

| Moteur | R trouvés | Manqués | Alertes P | Alertes I | Précision R/P | Abstentions R, P, I | Erreurs techniques R, P, I | Couverture | Risque |
|---|---:|---:|---:|---:|---:|---|---|---:|---:|
| Règles | 0/5 | 5 | 0/5 | 0/5 | indéfinie | 0, 0, 0 | 0, 0, 0 | 10/10 | 5/10 |
| Avec ou sans vecteurs | 3/5 | 2 | 1/5 | 0/5 | 3/4 | 2, 3, 5 | 0, 0, 0 | 5/10 | 1/5 |
| Apple sans limite de temps | 0/5 | 5 | 0/5 | 0/5 | indéfinie | 0, 0, 0 | 1, 1, 1 | 8/10 | 4/8 |
| Apple avant 1 500 ms | 0/5 | 5 | 0/5 | 0/5 | indéfinie | 0, 0, 0 | 1, 1, 0 | 0/10 | indéfini |

Apple dépasse le délai dans 4, 4 et 5 cas. Sur les deux séries réunies, ses 48 appels ont produit 33 choix, 4 aides, 1 conflit accepté, 4 conflits rejetés et 6 erreurs. Les 45 appels au-delà du budget comprennent trois erreurs. Les trois autres appels ont échoué dans le délai. Aucun résultat tardif ne serait utilisable en frappe. La limite est appliquée après mesure, sans simuler l’annulation physique.

## Pourquoi les alertes manquent

- **W04** donne le seul gain sur les nouvelles familles. Le même espoir est désigné dans les deux passages. W14, W30 et W35 sont les gains sur familles proches. Leurs deux extraits contiennent les segments annotés, parfois avec du texte supplémentaire.
- **W32** produit une fausse alerte sur P. La personne est heureuse de parler des lettres et en garde le contenu secret. « Ça » et « en parler » suffisent au filtre pour confondre ces deux objets.
- **W06** provoque l’unique alerte Apple. Le regret vise un coup d’échecs. La réaction de colère est racontée ensuite, sans réserve exprimée sur cette confidence. Les extraits Apple ne sont pas consignés, leur sens ne peut pas être contrôlé ici.
- **W43** contient une citation de deux mots au milieu du propre récit de l’auteur. Le détecteur rejette le texte entier. **W42** emploie « jme ». Les indices de personne et de lien sont fragiles face aux SMS.

### Diagnostic après ouverture des réponses

Le [rejeu instrumenté](../../Evaluation/PassageAudit.txt) reproduit les décisions du modèle initial. Seuls 6 textes passent au calcul vectoriel, dont 4 R. Les 12 omissions sont donc toutes antérieures au classement appris. À la relecture, les indices de lien sont insuffisants sur W02, W09, W10, W36 et W39. La réserve est mal couverte sur W11, W13, W17, W27 et W41. Les deux autres cas sont W42 et W43.

Une expérience exploratoire désactive uniquement la condition `linked` (réserve et rattachement), à poids et seuils inchangés. Les autres contrôles, dont la présence d’un détail personnel, restent actifs. Elle évalue 88 paires dans 38 textes. Sur les familles inédites, **les deux variantes passent à 4/11** en gagnant W02, W10 et W13. Elles interrompent aussi deux P, W08 (deux sujets) et W29 (changement d’avis). Aucun signal sur I. Sur les familles proches, les vecteurs restent à 3/5 et le témoin lexical atteint 4/5 grâce à W36. Les deux gardent l’erreur W32. Ce diagnostic a été conçu après dépouillement. Il ne valide pas une nouvelle version à l’aveugle.

## Délai du calcul sur Mac

macOS 26.6.2 arm64, Swift 6.3.3, compilation optimisée. Une mesure par texte et par méthode. Ordre fixe, quantile au rang supérieur, erreurs incluses. Les trois variantes Swift tournent à chaud après initialisation et contrôles. Les 48 appels Apple sont séquentiels et utilisent chacun une session neuve. D’autres travaux sur le Mac ont pu influer sur les durées.

| Calcul | N | Min (ms) | Médiane (ms) | p95 (ms) | Max (ms) |
|---|---:|---:|---:|---:|---:|
| Règles | 48 | 0,501 | 2,078 | 2,814 | 3,134 |
| Sans vecteurs | 48 | 0,071 | 0,321 | 0,528 | 0,587 |
| Avec vecteurs, filtre compris | 48 | 0,069 | 0,317 | 18,705 | 20,352 |
| Dont calcul vectoriel effectif | 6 | 16,397 | 18,361 | 20,352 | 20,352 |
| Apple, premier appel inclus | 48 | 220,544 | 5 231,299 | 9 277,389 | 15 455,896 |
| Apple après le premier appel | 47 | 220,544 | 5 231,299 | 9 246,410 | 15 455,896 |
| Diagnostic vectoriel sans filtre de lien | 48 | 0,071 | 31,074 | 74,021 | 80,822 |

Le premier appel Apple a pris 14,865 s. Le chargement et l’apprentissage local avec vecteurs ont pris ensemble 4,364 s lors du premier passage. Il faudrait préparer les poids hors du clavier. Le maximum résident du processus de laboratoire est de 74 809 344 octets pour la campagne locale complète et 19 283 968 octets pour le client Apple. Ces mesures ne séparent pas les modèles et n’incluent pas les services système externes.

Les pauses actuelles de [85 et 550 ms](../../Core/Typing.swift), la file, le rendu, l’énergie et la saisie réelle ne sont pas mesurés. Le [budget spécialisé de 30 ms](../Performance/PERFORMANCE_ARCHITECTURE.md) mérite une mesure sur iPhone. Le p95 du diagnostic sans filtre le dépasse déjà sur Mac. Aucune preuve de réactivité dans une extension, dans Messages ou dans WhatsApp.

## Reproduction et suite

Depuis la racine sur Mac, le premier appel recalcule le rapport sur les sorties conservées, sans charger de modèle. Les autres commandes refont les mesures et impriment les sorties sans remplacer les références. L’essai Apple nécessite la disponibilité de Foundation Models sur le Mac. Aucune requête distante, clé API, capture ou donnée personnelle.

```sh
Evaluation/run-passages.sh
Evaluation/run-passages.sh --measure
Evaluation/run-passages.sh --apple
Evaluation/run-passages.sh --diagnose
```

La première tentative de chargement des vecteurs dans l’environnement restreint a signalé leur indisponibilité. La mesure a utilisé les ressources locales du Mac. Les contrôles portent notamment sur les guillemets, l’Unicode, un changement de sujet, une demande d’aide, un texte trop long et une instruction incorporée. Un second passage a reproduit les décisions et les intervalles de preuve locaux sur les 48 entrées. Les sorties sont liées à cette version du système. Les jeux historiques restent inchangés.

**Prochain essai proposé.** Traiter W comme développement désormais. Générer des passages candidats sans exiger d’abord le vocabulaire exact de la réserve. Entraîner ensuite sur des paires qui ne diffèrent que par l’objet de la réserve, son auteur ou un changement d’avis. Mesurer séparément la présence de la bonne paire avant classement et le rejet des fausses associations ensuite. Tester sur de nouvelles familles avec arbitrage humain. Conserver les intentions et échanges confirmés pour L05 et la fidélité des propositions pour L06.
