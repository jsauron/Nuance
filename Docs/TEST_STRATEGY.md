# Validation par lot

## Boucle de développement

- **T0** · `Scripts/validate.sh quick` vérifie les espaces du diff suivi, les contrats isolés (72 états de sélection, ordre et effacement du contexte, source locale), la syntaxe des sources Swift, celle des scripts shell, le routage et les protections de l’atelier 05. Ce contrôle ne lie pas le SDK iOS.
- **T1** · `Scripts/validate.sh rules` exécute les contrôles Swift et 30 cas fictifs couvrant les cinq étiquettes. Les cas 6, 9 et 12 de chaque groupe gardent leurs identifiants du corpus complet. Pour les spécifications ou la clôture d’un lot, lancer `Scripts/validate.sh full` (ateliers 02 à 06, règles, 200 cas, expériences P04/P07). Le contrôle complet exécute aussi les tests publics ModelBench et Fidelity hors ligne. Il ne nécessite ni clé, ni lot réservé. Les écarts de classification, de fidélité ou de neutralité sur cette référence bloquent les commandes strictes. Examiner chaque écart avant de modifier les attentes.
- **T2** · Une PR en brouillon garde les contrôles hors ligne complets. Après regroupement des changements, la passer en revue déclenche les suites iOS utiles en parallèle. Toute nouvelle révision prête les relance et annule les contrôles obsolètes de cette PR. Revenir en brouillon pour une nouvelle série de changements.
- **T3** · Avant un envoi TestFlight manuel depuis main, les suites hors ligne, app et clavier doivent réussir sur la même révision. L’archive vérifie les deux extensions. Une archive sans envoi ne vaut pas validation T3. Terminer la [recette physique](TESTS.md) avant diffusion élargie.

## Contrôles qualité

Le contrôle obligatoire `validation` compare les résultats attendus à ceux des jobs réels. Il inclut désormais `quality` sur chaque PR, y compris en brouillon. Aucun jeton de signature, texte privé ou accès à un modèle distant n’est nécessaire. Le workflow TestFlight reste séparé.

Sur macOS 26 arm64, utiliser un répertoire temporaire pour les outils de la CI. Le téléchargement public des binaires Homebrew est vérifié par SHA-256 avant exécution. Les quatre versions et empreintes sont dans [tools.sh](../Scripts/quality/tools.sh). Pour changer de version, vérifier la provenance, comparer les deux références avec les mêmes outils et relire les écarts avant fusion. Ces outils ne sont pas embarqués dans iOS.

```sh
tools=$(mktemp -d)
Scripts/quality/tools.sh "$tools"
export PATH="$tools:$PATH"
base=$(git rev-parse origin/main)
Scripts/validate.sh quick
Scripts/quality/check.sh "$base"
```

- **Périmètre.** Ajouter explicitement les nouveaux fichiers du lot à l’index avant le contrôle local. Les fichiers non suivis restent hors de son périmètre. La base doit être un ancêtre de la révision. Le contrôle utilise le résultat de fusion sur GitHub. Un lancement manuel utilise le premier parent.
- **Confidentialité.** Les chemins de certificats, clés et fichiers d’environnement sont refusés dans l’index et les commits introduits. Gitleaks analyse ces commits et le diff de travail, avec masquage des valeurs. Son échec bloque la validation. En cas de détection, arrêter avant publication, traiter localement, révoquer toute clé exposée et ne jamais la copier dans une PR.
- **Dette.** SwiftLint examine complexité cyclomatique, taille, conversions forcées et autres règles explicites, en mode sans SourceKit. SwiftFormat contrôle la mise en forme sans écrire, un fichier à la fois pour limiter les arrêts intermittents observés avec la version 0.64.8. Les deux versions utilisent la même configuration. Si tous les chemins et octets Swift sont identiques, le second diagnostic réutilise le premier dans ce même processus. Les contrôles de secrets, workflows et fichiers protégés restent systématiques. Par fichier et par règle, le nombre de diagnostics ne peut pas croître. Pour la taille et la complexité, chaque valeur en alerte, triée par ordre décroissant, doit aussi rester sous sa valeur de référence ou lui être égale. Une baisse dans un autre fichier ne compense pas une hausse. Le rapport agrégé peut masquer un déplacement dans un même fichier. La revue du diff reste indispensable. Un fichier renommé est traité comme neuf.
- **Automatisation.** actionlint vérifie la syntaxe des workflows. Les tests de routage, de file, de fiche de revue et de dette utilisent des données fictives. Une erreur de mesure ou un outil manquant bloque le job.
- **Temps.** Quand le Core ou son banc change, lancer `Scripts/quality/performance.sh "$base"` à la clôture. La CI l’exécute sur les PR prêtes concernées. Le même banc optimisé alterne les deux versions sur le même Mac avec 100 mesures par longueur et par version. Le résumé sépare le calcul du signal et la construction de la carte locale, avec leur médiane, leur p95 et les nombres d’alertes ou de variantes admises. Les deux durées sont mesurées indépendamment à chaud. Examiner toute régression, répéter avant attribution. Le bruit des machines partagées exclut un seuil arbitraire. Le délai du clavier, la génération et les gestes demandent leurs propres essais.

## Coordination des PR

Un seul coordinateur fait passer les PR en revue et les fusionne. Les autres branches peuvent continuer en brouillon dans leurs worktrees. Les commandes suivantes sont à exécuter depuis la branche relue, avec `gh` connecté au dépôt personnel et `numero` défini. Vérifier la base distante avant toute transition. Ouvrir les PR CLI avec une copie remplie du [modèle](../.github/pull_request_template.md) passée à `gh pr create --draft --body-file`. Les preuves doivent être fictives ou agrégées.

1. Après la revue indépendante et le traitement des remarques, renseigner la fiche de PR, dont le SHA complet de tête. Un motif est requis pour les rubriques sans objet. La CI vérifie la forme du dossier sur la PR prête. Seule la relecture permet de confirmer le fond. Une modification de la description seule ne redéclenche pas les suites. Après correction d’un dossier refusé, repasser en brouillon puis en revue.
2. Contrôler le passage en revue. Exiger le succès de la dernière validation du brouillon avec le marqueur DRAFT vrai sur la tête courante. Une nouvelle validation est requise après passage en revue. Un code 1 demande une attente ou une synchronisation. Le code 2 signale une vérification indisponible. Ne pas poursuivre dans ces deux cas.

```sh
sha=$(python3 -B Scripts/quality/queue.py ready "$numero") &&
  test "$sha" = "$(git rev-parse HEAD)" &&
  gh pr ready "$numero" -R jsauron/Nuance
```

3. Attendre la validation complète. Une autre PR prête et en cours de validation sur la même base garde la priorité. Parmi plusieurs révisions vertes et éligibles, traiter la plus ancienne validation, puis le plus petit numéro en cas d’égalité. Les brouillons, conflits, branches dépassées et échecs ne réservent pas la file. Le contrôle lit l’état GitHub, le dernier workflow de la branche et le journal du job final. Il exige le marqueur `DRAFT: false` et relit la fiche. Les commandes ne verrouillent pas le dépôt. La règle serveur de main reste nécessaire face aux opérations concurrentes.
4. Quand la fusion est autorisée, lier la commande au SHA vérifié, puis confirmer sur GitHub l’état fusionné et comparer les fichiers livrés avec main actualisée. En cas de divergence, arrêter et réexaminer la révision.

```sh
sha=$(python3 -B Scripts/quality/queue.py merge "$numero") &&
  test "$sha" = "$(git rev-parse HEAD)" &&
  gh pr merge "$numero" -R jsauron/Nuance --squash --match-head-commit "$sha"
```

## Matrice des PR prêtes

| Diff complet | Hors ligne | App et tests unitaires | Compilation iPhone | Clavier avec Réglages |
|---|---|---|---|---|
| Docs, README, AGENTS, Evaluation, modèle de PR et fiches de compétences | Oui | — | — | — |
| Tests unitaires seuls | Oui | Oui | — | — |
| Accueil et ressources App | Oui | Oui | Oui | — |
| Éditeur d’essai, Info.plist, Core, extensions, tests UI, CI ou chemin inconnu | Oui | Oui | Oui | Oui |

Seuls `SKILL.md` et `agents/openai.yaml` dans un dossier de compétence nommé sous `.agents/skills/` sont reconnus comme fiches. Tout autre fichier dans cet espace, notamment un script, déclenche les trois suites iOS. Les contrôles qualité et hors ligne restent obligatoires.

Les besoins se cumulent. Le calcul compare la base et le résultat de fusion Git, suppressions comprises. Vérifier localement le diff déjà commité avec `python3 Scripts/plan-ci.py --base origin/main` sur une branche à jour. Le lancement manuel de Nuance validation active toutes les suites. Les workflows individuels restent accessibles pour isoler un incident.

## Revue visuelle

Pour chaque PR qui modifie un rendu ou une interaction, identifier avant développement le lot et les [vues d’atelier obligatoires](Product/Maquettes/README.md). Avant de sortir du brouillon, fournir dans la PR les éléments suivants.

1. Lien vers chaque variante applicable et capture native du même état, avec données fictives uniquement. Indiquer révision, appareil ou simulateur, iOS, largeur, thème et taille de texte. Pour un geste, joindre une séquence ou décrire les étapes et le résultat observé.
2. Comparaison des états concernés en clair et sombre, y compris les transitions, l’accessibilité et les refus d’action. Contrôler selon le cas repos, alerte, conseil, sélection, contexte, accueil et guide.
3. Écarts corrigés, tests associés et vérifications physiques restantes avec leur lot. Corriger tout écart de cible ou obtenir un arbitrage explicite et mettre à jour la référence avant de clore le lot.

La galerie fictive du workflow App iOS attend 104 rendus en clair et sombre. Vérifier le champ sécurisé vide avec option désactivée, le budget initial à zéro et les huit vues auto-on, auto-preview, auto-selected et auto-long. Vérifier également les dix rendus de l’aperçu et des réponses OpenAI manuelles. Les tests automatiques utilisent uniquement des réponses fictives. Pour UX09 et UX10, vérifier les deux listes de repères, le format compact, les bulles et citations, les corrections, la nouvelle vérification après masquage, le mélange d’auteurs et le dépassement de six lignes. La carte couvre également la confidence, l’invitation, la pause, l’explication ouverte, la sélection partielle, le changement de sélection et l’absence de confirmation. Dans l’essai, vérifier la phrase avant et après application, puis annuler. Le parcours vérifie aussi le refus de relire pendant l’édition, puis l’annulation d’un effacement.

Cette revue est manuelle. Une maquette, le GIF du README et des tests de géométrie seuls ne prouvent pas la conformité native. Les PR documentaires seules suivent la matrice ci-dessus.

## Critère de fusion

Vérifier que la PR est prête, à jour, et que le dernier workflow Nuance validation de cette révision a réussi. Le job validation contrôle les résultats attendus et les suites volontairement ignorées. Un contrôle réussi sur brouillon ne suffit pas. Fusion par PR sur le SHA testé. La [règle de main](https://github.com/jsauron/Nuance/settings/rules/30450903) impose une PR à jour et le contrôle validation de GitHub Actions, sans approbation externe obligatoire. Elle interdit la suppression et les poussées forcées.

## Mesure et incidents

Relever durée de file, durée des jobs, révisions annulées et échecs par étape. Comparer des lots de périmètre équivalent. Ne pas annoncer de gain avant mesure. En cas d’échec, conserver la PR ouverte, identifier la première étape en faute et lancer uniquement le diagnostic utile. Aucune trace de saisie réelle. Ne publier ni cache de messages ni clé. Les tests Apple et les [campagnes Nuance Lab](Performance/NUANCE_LAB.md) sur appareil gardent leur protocole propre.

### Ouverture du clavier

Le simulateur peut rouvrir une seule fois par disposition le champ fictif vérifié vide quand le clavier n’est plus visible. Cette reprise est signalée dans le résumé du job. La vérification des positions, la première frappe et le remplacement restent obligatoires. Avant envoi TestFlight, [la vérification du journal](../Scripts/quality/launch.py) exige dans l’ordre la fermeture de Réglages, la confirmation de QWERTY puis AZERTY et le succès XCTest. Un journal incomplet, une reprise ou une deuxième sélection provoque un échec même si la frappe fonctionne ensuite. Un test réussi après reprise ne prouve pas un démarrage à froid fiable.

Sur le simulateur jetable, vérifier `KEYBOARD_SETTINGS_CLOSED` après activation et avant les deux sélections. `LAYOUT_WAIT_MS` mesure la durée de la boucle de vérification XCTest par disposition et par tentative, y compris les requêtes d’accessibilité. Une requête peut finir après l’échéance. Lire ce délai avec `LAYOUT_READY` et les éventuels marqueurs de reprise. Il ne mesure ni la latence de frappe ni le temps d’inférence.

Les jobs app et clavier utilisent [le même protocole](../Scripts/simulator.sh) sur deux machines indépendantes. Choisir un iPhone éteint sur la version iOS 26 la plus récente disponible, avec préférence pour le 17 Pro pour l’app. Pour le clavier, privilégier le profil plein écran iPhone 11 au rendu moins coûteux sur la même version d’iOS. Créer le simulateur si nécessaire. Signaler le repli si le profil manque. Une erreur de création arrête la suite. Comparer les étapes sur le même profil et ne pas extrapoler les résultats à un autre appareil. Compiler les cibles de test, attendre le démarrage du simulateur puis exécuter la suite sur le même appareil sans préouvrir Nuance. Le scénario clavier seul redémarre le même simulateur après la première configuration système et avant que Xcode installe Nuance. L’app et les deux extensions restent vierges. Une erreur de premier démarrage, d’arrêt ou de second démarrage est bloquante. Identifier la première étape en échec avec `SIM_BUILD`, `SIM_BOOT`, `SIM_REBOOT` et `SIM_TEST`. Distinguer le premier lancement de Nuance sur un système initialisé du premier démarrage d’iOS. Les tests locaux de routage utilisent des outils factices. Seule la CI exécute ces parcours sur iOS.
