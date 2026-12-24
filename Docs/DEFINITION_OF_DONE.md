# Definition of Done · Nuance

Utiliser cette liste pour renseigner le [modèle de PR](../.github/pull_request_template.md). Cocher uniquement ce qui est prouvé. Indiquer « sans objet » avec le motif ou « bloqué » avec la preuve manquante. Un contrôle requis encore inconnu empêche de déclarer l’étape acquise.

## 1. Lot prêt pour revue

- [ ] Appliquer les [contrôles qualité](TEST_STRATEGY.md#contrôles-qualité). Joindre le bilan de la revue indépendante et de ses corrections sur la révision finale. Distinguer technique, utilité produit, qualité IA et limites des preuves.

- [ ] Identifier le [lot](Architecture/PLAN_IOS.md), la révision, le comportement attendu et un cas où Nuance doit s’abstenir si pertinent. Comparer le résultat au critère fixé avant le changement.
- [ ] Relire le diff complet, créations et suppressions comprises. Justifier les [fichiers protégés](../AGENTS.md#fichiers-protégés) touchés. Exclure secrets, données réelles et modifications étrangères.
- [ ] Exécuter `Scripts/validate.sh quick`, puis `Scripts/validate.sh rules` pour le moteur et `Scripts/validate.sh full` à la clôture. Consigner les échecs et les limites selon la [stratégie de tests](TEST_STRATEGY.md). Le contrôle complet inclut les ateliers 02 à 06.
- [ ] Si le clavier ou le brouillon change, vérifier hors ligne, bascule AZERTY/QWERTY, Unicode, texte long ou tronqué, sélection absente ou modifiée, résultat tardif et maintien de l’original sans accord.
- [ ] Si les données ou le moteur changent, vérifier isolation, effacement, repli local et provenance. Mesurer les erreurs et la fidélité sur exemples fictifs en séparant développement et évaluation indépendante.
- [ ] Si l’interface ou un geste change, joindre les [comparaisons natives](TEST_STRATEGY.md#revue-visuelle) et traiter les écarts avant revue.
- [ ] Mettre à jour les documents concernés et le [point de reprise](PROJECT_STATE.md) si les preuves ou blocages évoluent. Distinguer objectif produit, résultat observé et essai restant.

## 2. PR fusionnable

- [ ] Vérifier [la file](TEST_STRATEGY.md#coordination-des-pr) avant la mise en revue puis avant fusion. Confirmer le succès des jobs qualité et hors ligne ainsi que des suites iOS sélectionnées.

- [ ] Confirmer la base main à jour, la PR sortie du brouillon, le SHA courant et les suites attendues sur le diff complet. Vérifier le dernier contrôle Nuance validation réussi sur cette révision prête. Justifier les suites ignorées.
- [ ] Résoudre les blocages de revue. Refaire ces vérifications après toute nouvelle révision. Une fusion autorisée porte sur le SHA vérifié.

## 3. Validation sur appareil et livraison, si prévues

- [ ] Pour toute conclusion sur iPhone, joindre la [recette physique](TESTS.md) avec modèle, iOS, build, hôte et résultats. Laisser ouvertes les exigences physiques du lot tant que la preuve manque.
- [ ] Pour TestFlight, vérifier les trois suites sur la même révision de main, le démarrage direct des deux claviers, l’archive et le statut Apple. Distinguer archive, envoi, disponibilité interne et recette physique. Terminer la recette avant diffusion élargie.

## Compte rendu à copier

| Étape et SHA | Attendu | Observé et preuve | Environnement | Reste à vérifier |
| --- | --- | --- | --- | --- |
| | | | | |
