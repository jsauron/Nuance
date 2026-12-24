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

## Critère de fusion

Vérifier que la PR est prête, à jour, et que le dernier workflow Nuance validation de cette révision a réussi. Le job validation contrôle les résultats attendus et les suites volontairement ignorées. Un contrôle réussi sur brouillon ne suffit pas. Fusion par PR sur le SHA testé. La protection serveur des branches est un réglage GitHub distinct.

## Mesure et incidents

Relever durée de file, durée des jobs, révisions annulées et échecs par étape. Comparer des lots de périmètre équivalent. Ne pas annoncer de gain avant mesure. En cas d’échec, conserver la PR ouverte, identifier la première étape en faute et lancer uniquement le diagnostic utile. Aucune trace de saisie réelle. Ne publier ni cache de messages ni clé. Les tests Apple et les [campagnes Nuance Lab](Performance/NUANCE_LAB.md) sur appareil gardent leur protocole propre.

### Ouverture du clavier

Le simulateur peut rouvrir une seule fois par disposition le champ fictif vérifié vide quand le clavier n’est plus visible. Cette reprise est signalée dans le résumé du job. La vérification des positions, la première frappe et le remplacement restent obligatoires. Avant envoi TestFlight, une reprise ou une deuxième sélection provoque un échec même si la frappe fonctionne ensuite. Un test réussi après reprise ne prouve pas un démarrage à froid fiable.
