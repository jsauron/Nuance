# Étapes 2 à 5 · Relecture locale et limites observées

[Objectif produit](../Product/VISION.md) · [Détection](../Product/DETECTION_CRITERIA.md) · [Contexte](../Product/CONTEXT.md) · [Fidélité](SEMANTIC_FIDELITY.md)

## Ce que fait le clavier

Le même code Swift sert à l’app et aux deux extensions. Le banc et les jeux fictifs restent hors des cibles iOS. La relecture ne modifie jamais le champ à elle seule.

| Étape | Chemin | Limite |
|---|---|---|
| 2 · Diagnostic | [LocalDecision](../../Core/LocalDecision.swift) sépare absence de variante, effet du contexte, rejet et proposition. Le [banc](../../Evaluation/LocalPipeline.swift) contrôle le signal, la carte et les conditions de remplacement. | Les décomptes sont produits hors clavier. Aucun journal de saisie. Une sélection simulée ne prouve aucune insertion sur iPhone. |
| 3 · D01 à D16 | [LocalFinding](../../Core/ReserveGuidance.swift) relie un passage aux indications du bandeau. [ReserveSignal](../../Core/ReserveSignals.swift) complète les règles existantes par des motifs et des associations de deux ou trois indices dans une fenêtre de vingt mots. | Complément limité à 600 caractères, 4 800 octets et 90 mots par phrase pour l’index. Les formulations et les changements d’avis reconnus sont bornés. |
| 4 · C01 à C12 | [ConversationEvidence](../../Core/ConversationEvidence.swift) distingue l’auteur, une réponse déjà fournie, un accord incertain après un refus, une confirmation promise et des changements de réserve. [SituationFocus](../../Core/SituationFocus.swift) traite quelques objectifs explicites de confirmation, d’explication et de soutien. | Aucun historique, confiance ou délai supposé. Une note ambiguë reste sans interprétation locale. Une note copiée sans étiquette peut ressembler à un objectif personnel. La proximité et le style implicites restent à évaluer. |
| 5 · R01 à R12 | [ReserveRewrite](../../Core/ReserveRewrite.swift) recherche une proposition autonome déjà exprimée. [ReviewGuard](../../Core/ReviewGuard.swift) vérifie la paire complète et la carte répète ce contrôle. | Ce moteur ne sait pas rédiger librement. Si la fidélité est incertaine, Nuance laisse le choix entre relire, expliciter sa décision ou garder ses mots. |

Une demande d’aide ou une limite reconnue prime sur la répétition. Une concession apparente sous pression appelle une clarification, sans variante. Une reformulation peut enlever une attaque tout en gardant la limite. Le complément de réserve n’est proposé qu’en l’absence de tours importés et de note privée, avec une intention compatible. Les contrôles de disponibilité, les délais et l’annulation de la voie Apple restent distincts.

Exemples fictifs vérifiés

- « Je me répète, si le client confirme, je pourrais envoyer le devis jeudi. » devient « Si le client confirme, je pourrais envoyer le devis jeudi. » Condition, possibilité et échéance restent visibles.
- « Tu es lamentable, je refuse les insultes. » donne « Je refuse les insultes. » La limite reste immédiate.
- « Je veux plus te voir. » appelle une clarification. Le clavier évite de décider dans quel sens lire « plus ».

## Reproduire

Depuis la racine sur Mac équipé de Swift, lancer `Evaluation/run-pipeline.sh --compare` avec l’historique Git de la base `71d0ff29ec70388436ece8427395ae444402a5c1`. Le mode sans argument, inclus dans `Scripts/validate.sh full`, n’a pas besoin de cet historique. Les deux moteurs tournent avec `RULES_ONLY` sur les mêmes données. Le script refuse les autres arguments. Il imprime des comptes, des numéros de colonnes et des codes fictifs. Il ne lance aucun modèle.

Compléter avec `Scripts/benchmark.sh --contrasts`, `Evaluation/run-context.sh` et `Scripts/quality/performance.sh 71d0ff29ec70388436ece8427395ae444402a5c1`. Les contrôles documentaires des ateliers mesurent la présence des décisions. Ils ne mesurent pas le niveau de compréhension atteint.

## Résultats sur Mac arm64, Swift 6.3.3

Une alerte correspond à un bandeau différent de l’état neutre, quelle que soit sa couleur. Les exemples à relire ne prescrivent pas tous une variante. Une omission est comptée même si la relecture manuelle trouve une autre façon de dire la même chose.

| Jeu | Alertes attendues repérées avant → après | Alertes sur les témoins après | Omissions après |
|---|---:|---:|---:|
| Développement connu, 16 groupes | 13/32 → 32/32 | 0/32 | 0/32 |
| Contrastes connus | 0/16 → 2/16 | 0/16 | 14/16 |
| Transfert, formulations nouvelles | 0/16 → 1/16 | 0/16 | 15/16 |
| Transfert, variantes orales apparentées | 0/16 → 0/16 | 0/16 | 16/16 |

Le [jeu de transfert](../../Evaluation/TransferV1.txt) a été rédigé séparément à partir des critères, sans lecture du moteur. Empreinte SHA-256 avant la première mesure `eafba467bca624ffaba464a47e19a076a43fab49f6fb0211201eff6cdb224074`. Une seule annotation. Les variantes d’une même famille ne sont pas indépendantes. Les corrections de sécurité ultérieures ont été guidées par les contre-exemples de revue. Le jeu est désormais connu et ne devra pas servir de test final pour le choix d’un modèle.

- Sur le transfert, le rappel est de 1/32. La précision de 1/1 repose sur une seule alerte. Ces données ne permettent aucune estimation fiable de l’usage réel. Trente des 31 omissions et 29 des 32 témoins sont éligibles à la classification automatique après la pause, si le clavier et le modèle le permettent. Éligibilité, exécution et pertinence sont trois mesures distinctes.
- Le moteur de base et le candidat proposent chacun une seule variante affichable sur les 32 nouveaux cas à relire. Sur les huit transformations ciblées, le nombre de versions exactement attendues passe de 0 à 8. Ces huit contrôles de développement ont été choisis pour tester les opérations ajoutées. La carte refuse les changements de champ, de texte, de sélection et les bords manquants.
- Le banc L05 distingue deux situations sur six lorsque l’auteur d’un tour change. Les 16 paires historiques en contexte libre restent indifférenciées. L’objectif explicite et le texte libre arbitraire doivent rester séparés dans les évaluations.
- Les 200 cas historiques et les 337 contrôles restent conformes. Les tests de délai, de rejet et de contradiction utilisent des réponses synthétiques. Les essais de sécurité ont conduit à restreindre les pauses en cas de relance, protéger les demandes d’aide et les refus, traiter les citations et contrôler les deux bords du texte avant une sélection tardive.

### Régression de présentation

La première exécution iOS de la PR 58 a identifié deux assertions en échec dans un même test de carte. Le filtre « Dire mon ressenti » masquait aussi la première version d’une question de confirmation fidèle. Le contrôle prend désormais en compte ce type de question reconnu, en l’absence d’extrait ou de situation libre. La seconde version reste masquée et les protections de limite et de choix restent prioritaires. Le cas est reproduit séparément dans [LocalDecisionTests](../../Tests/LocalDecisionTests.swift) et le test du panneau demeure inchangé.

## Temps de détection

Deux passages du banc optimisé, 100 mesures par taille et par version. Les cinq exemples de chaque groupe sont synthétiques et réutilisés. Sur les textes courts, les deux mesures montrent un surcoût. Sur les textes longs, l’écart est variable. La seconde passe de détection s’arrête au-delà de 600 caractères. L’analyse principale traite toujours les textes plus longs dans la limite de 2 000 caractères.

| Longueur | Médiane avant → après, seconde mesure | p95 avant → après, première mesure | p95 avant → après, seconde mesure |
|---|---:|---:|---:|
| Jusqu’à 80 caractères | 0,350 → 0,533 ms | 0,662 → 1,126 ms | 0,631 → 1,190 ms |
| 1 900 à 2 000 caractères | 14,705 → 14,850 ms | 24,598 → 41,848 ms | 23,971 → 25,247 ms |

Le coût sur les textes courts augmente d’environ une demi-milliseconde au p95. Ce banc exclut la saisie, la pause de 85 ms, le rendu et l’inférence. Avant tout élargissement du lexique, mesurer sur iPhone la plage intermédiaire, le premier appel et le coût de l’analyse des textes longs.

## Suite

Conserver les règles comme protection locale et référence mesurable. Pour la comparaison ultérieure, geler de nouvelles familles de situations, garder les annotations hors de la requête et distinguer résultat brut et résultat après les mêmes protections. Relever séparément les modèles indisponibles, délais dépassés, sorties rejetées, contresens et variantes réellement utiles. Un conseil qui affaiblit une limite doit bloquer son adoption. Prévoir une revue humaine des formulations et les mesures dans les deux extensions sur iPhone. Aucun flux distant ni secret ajouté ici.
