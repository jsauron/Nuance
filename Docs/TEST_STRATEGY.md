# Validation par lot

## Boucle de développement

- **T0** · `Scripts/validate.sh quick` vérifie les espaces du diff suivi, les contrats isolés (72 états de sélection, ordre et effacement du contexte, source locale), la syntaxe des sources Swift, celle des scripts shell, le routage et les protections de l’atelier 05. Ce contrôle ne lie pas le SDK iOS.
- **T1** · `Scripts/validate.sh rules` exécute les contrôles Swift et 30 cas fictifs couvrant les cinq étiquettes. Les cas 6, 9 et 12 de chaque groupe gardent leurs identifiants du corpus complet. Pour les spécifications ou la clôture d’un lot, lancer `Scripts/validate.sh full` (ateliers 02 à 06, règles, 200 cas, expériences P04/P07). Les écarts de classification, de fidélité ou de neutralité sur cette référence bloquent les commandes strictes. Examiner chaque écart avant de modifier les attentes.
- **T2** · Une PR en brouillon garde les contrôles hors ligne complets. Après regroupement des changements, la passer en revue déclenche les suites iOS utiles en parallèle. Toute nouvelle révision prête les relance et annule les contrôles obsolètes de cette PR. Revenir en brouillon pour une nouvelle série de changements.
- **T3** · Avant un envoi TestFlight manuel depuis main, les suites hors ligne, app et clavier doivent réussir sur la même révision. L’archive vérifie les deux extensions. Une archive sans envoi ne vaut pas validation T3. Terminer la [recette physique](TESTS.md) avant diffusion élargie.

## Matrice des PR prêtes

| Diff complet | Hors ligne | App et tests unitaires | Compilation iPhone | Clavier avec Réglages |
|---|---|---|---|---|
| Docs, README, AGENTS, Evaluation | Oui | — | — | — |
| Tests unitaires seuls | Oui | Oui | — | — |
| Accueil et ressources App | Oui | Oui | Oui | — |
| Éditeur d’essai, Info.plist, Core, extensions, tests UI, CI ou chemin inconnu | Oui | Oui | Oui | Oui |

Les besoins se cumulent. Le calcul compare la base et le résultat de fusion Git, suppressions comprises. Vérifier localement le diff déjà commité avec `python3 Scripts/plan-ci.py --base origin/main` sur une branche à jour. Le lancement manuel de Nuance validation active toutes les suites. Les workflows individuels restent accessibles pour isoler un incident.

## Revue visuelle

Pour chaque PR qui modifie un rendu ou une interaction, identifier avant développement le lot et les [vues d’atelier obligatoires](Product/Maquettes/README.md). Avant de sortir du brouillon, fournir dans la PR les éléments suivants.

1. Lien vers chaque variante applicable et capture native du même état, avec données fictives uniquement. Indiquer révision, appareil ou simulateur, iOS, largeur, thème et taille de texte. Pour un geste, joindre une séquence ou décrire les étapes et le résultat observé.
2. Comparaison des états concernés en clair et sombre, y compris les transitions, l’accessibilité et les refus d’action. Contrôler selon le cas repos, alerte, conseil, sélection, contexte, accueil et guide.
3. Écarts corrigés, tests associés et vérifications physiques restantes avec leur lot. Corriger tout écart de cible ou obtenir un arbitrage explicite et mettre à jour la référence avant de clore le lot.

Cette revue est manuelle. Une maquette, le GIF du README et des tests de géométrie seuls ne prouvent pas la conformité native. Les PR documentaires seules suivent la matrice ci-dessus.

## Critère de fusion

Vérifier que la PR est prête, à jour, et que le dernier workflow Nuance validation de cette révision a réussi. Le job validation contrôle les résultats attendus et les suites volontairement ignorées. Un contrôle réussi sur brouillon ne suffit pas. Fusion par PR sur le SHA testé. La [règle de main](https://github.com/jsauron/Nuance/settings/rules/30450903) impose une PR à jour et le contrôle validation de GitHub Actions, sans approbation externe obligatoire. Elle interdit la suppression et les poussées forcées.

## Mesure et incidents

Relever durée de file, durée des jobs, révisions annulées et échecs par étape. Comparer des lots de périmètre équivalent. Ne pas annoncer de gain avant mesure. En cas d’échec, conserver la PR ouverte, identifier la première étape en faute et lancer uniquement le diagnostic utile. Aucune trace de saisie réelle. Ne publier ni cache de messages ni clé. Les tests Apple et les [campagnes Nuance Lab](Performance/NUANCE_LAB.md) sur appareil gardent leur protocole propre.

### Ouverture du clavier

Le simulateur peut rouvrir une seule fois par disposition le champ fictif vérifié vide quand le clavier n’est plus visible. Cette reprise est signalée dans le résumé du job. La vérification des positions, la première frappe et le remplacement restent obligatoires. Avant envoi TestFlight, une reprise ou une deuxième sélection provoque un échec même si la frappe fonctionne ensuite. Un test réussi après reprise ne prouve pas un démarrage à froid fiable.
