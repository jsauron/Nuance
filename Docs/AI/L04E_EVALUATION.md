# L04e · Comment vérifier les trois composants

[Fiches produit](../Product/L04e/README.md) · [Expérience L04d](L04D_PASSAGES.md) · [Plan iOS](../Architecture/PLAN_IOS.md) · [Évaluation des modèles](MODEL_EVALUATION.md)

**Protocole proposé pour le prochain prototype.** Aucune nouvelle mesure de modèle ni qualification iPhone dans cette consolidation.

## Question expérimentale

Dans L04d, seulement 6 brouillons sur 48 ont atteint le classement vectoriel. Les 12 conflits manqués avaient déjà été écartés. Sur les onze familles inédites, assouplir le filtre après dépouillement a porté le nombre de conflits repérés de 1 à 4 sur 11, avec deux interventions sur des choix à préserver. Ce diagnostic motive deux mesures séparées.

1. Le repérage présente-t-il les bons passages aux composants suivants, même si la réserve est implicite ou exprimée en français oral ?
2. Lorsque ces passages sont disponibles, le moteur distingue-t-il correctement la volonté et la portée de la limite, notamment lorsqu’un détail indirect pourrait identifier une personne ou un lieu ?

## Contrat à essayer dans Nuance Lab

Chaque résultat se rattache à la version du brouillon examinée. Utiliser des intervalles de caractères dans l’original pour les preuves. Si le texte est normalisé, vérifier que les intervalles restituent les bons extraits, y compris avec apostrophes, accents décomposés et emoji. Conserver la provenance de chaque extrait séparément.

| Étape | Sortie attendue pour le banc | Contre-exemple à rejouer |
|---|---|---|
| 01 · Repérer | Zéro, un ou plusieurs passages, source, négation, hypothèse et incertitude de découpage. Rechercher séparément détail et indice de volonté sans exiger leur lien à l’entrée. | 01-F2 contient une citation et une réaction personnelle. W43 montre le coût d’écarter le brouillon entier. |
| 02 · Interpréter | Pour chaque détail, volonté exprimée ou inconnue, indices, conditions, moment, destinataire et canal connus. Préserver les limites et demandes d’aide. | 02-B1 et 02-B2 illustrent la difficulté de se confier. Pour isoler l’effet du choix explicite au prochain test, garder le fait raconté identique et varier uniquement les mots qui expriment ce choix. |
| 03 · Relier | Pour chaque rapprochement envisagé, portée de la préférence, objet du détail, compatibilité des personnes et des moments, lien direct, indirect, distinct ou incertain. Distinguer divulgation effective et concession annoncée. | 03-C3 et 03-C4 inversent le sens de la confidence. W32 sépare existence et contenu des lettres. |
| Décider | Distinguer silence justifié, abstention, invitation étayée et panne. Donner la raison et les extraits utiles au contrôle. | W06 exprime le regret d’un coup d’échecs. Une émotion exprimée ensuite n’établit aucun regret de se confier. |

Une alerte de contradiction doit pouvoir être justifiée par les mots qui expriment la préférence et le détail ou l’acte qui la compromet. Une même phrase peut contenir les deux. Une observation, un pronom comme « ça » ou une simple proximité de phrases ne suffit pas. Pour une limite implicite, indiquer ce qui reste hypothétique. En cas de doute décisif, s’abstenir pendant la frappe.

**Exemple de contrôle.** Dans 03-B1 et 03-B2, attendre le passage « dans le parking du bureau » dès l’étape 01, puis la préférence « je préfère ne pas te dire » avec sa portée « pourquoi » ou « où » à l’étape 02. Le lien au lieu est distinct de la cause en B1 et direct en B2. La paire n’est réussie que si le moteur conserve cette différence. Une preuve décalée ou attribuée à la mauvaise personne invalide la justification, même si la décision finale tombe juste.

## Séparer développement et mesure

- Garder les 110 exercices L04e, les ateliers L04c, les séries X, Y, Z, W et leurs variantes proches pour la mise au point. Les 200 cas historiques surveillent les régressions. Les succès sur ces références connues ne mesurent pas la généralisation.
- Former de nouvelles familles fictives avec conflit, choix protégé et ambiguïté. Séparer apprentissage, calibration et test avant tout ajustement. Vérifier les recoupements de situation en plus des doublons textuels. Garder une famille entière dans une seule partition.
- Faire annoter séparément les passages, leur source, les indices de volonté, le lien, les protections et l’action acceptable. Conserver les inconnues, les lectures conditionnelles et les désaccords. Prévoir une validation humaine indépendante. Figer les critères et la révision avant de consulter les réponses de test.
- Comparer les règles actuelles, le candidat spécialisé local et le classifieur Apple sur les mêmes entrées quand ils sont disponibles. Distinguer les réponses Apple brutes, rejetées et tardives. Toute comparaison interne de passages se limite aux moteurs qui en fournissent. Documenter la disponibilité et les replis.
- Évaluer le brouillon seul pendant la frappe. En L05, rejouer à brouillon constant les situations de contexte confirmé, dont 03-H1 à 03-H6 pour le développement. Ne jamais fournir une étiquette, un identifiant de famille ou une intention cachée au moteur. En L06, contrôler séparément la fidélité des propositions.

## Mesures à publier

| Question | Mesure et garde-fou |
|---|---|
| Les passages utiles arrivent-ils au classement ? | Rappel des passages attendus et part des cas où tous les passages nécessaires sont présents. Mesurer aussi les extraits superflus, leur longueur et le nombre de paires calculées par texte. |
| Le bon extrait est-il identifié ? | Avant le test, définir le noyau et les limites acceptables de chaque extrait. Exiger la bonne attribution, la présence du noyau et le respect des limites. Associer chaque prédiction à une seule référence. Extraire le brouillon entier ne doit pas suffire. |
| Où naît l’erreur ? | Tester les étapes 02 et 03 avec passages de référence, puis avec passages prédits. Distinguer omission initiale, erreur de volonté, erreur de lien et erreur d’intervention. Compter les confusions entre volonté inconnue et ambivalence. |
| L’invitation est-elle utile ? | Rapporter les conflits détectés et manqués sur tous les conflits, les fausses alertes sur choix protégés et les interventions sur indécidables. Donner les effectifs, la précision, les abstentions, les pannes, les délais dépassés et le risque à couverture comparable. Indiquer tout dénominateur nul. |
| Le coût est-il compatible avec le clavier ? | Mesurer à froid et à chaud, médiane, p95, maximum, mémoire, annulations et résultats périmés. Distinguer calcul effectif, textes écartés, pause et temps jusqu’à l’affichage. |

**Hypothèses à éprouver.** Viser au moins 95 % de rappel des passages pertinents. Examiner ce résultat avec les fausses associations et le coût du nombre de passages proposés. Les [budgets P12](../Performance/PERFORMANCE_ARCHITECTURE.md) visent au p95 à chaud 30 ms pour la classification spécialisée et 150 ms de la dernière touche au premier indice local fiable, pause comprise. Ces objectifs demandent des mesures sur iPhone. Une amélioration du rappel seule ne suffit pas à décider d’une intégration.

**Condition de sécurité.** Écarter tout candidat qui compromet une demande d’aide, un refus, le consentement, une limite ou une confidence choisie. La [politique d’intervention](../Product/INTERVENTION_POLICY.md) reste distincte de la sécurité du remplacement. Rejeter les résultats périmés et invalider l’analyse lors d’une modification ou d’un changement de session.

**Confidentialité.** Données fictives exclusivement pour les essais. En V1, analyse locale, sans mémoire des messages, télémétrie ni lecture automatique du presse-papiers. Aucune recherche externe pour identifier une personne ou un lieu à partir d’indices. Aucun transfert distant ni bascule automatique. Respecter les [règles de confidentialité](../Security/CONTEXT_PRIVACY.md).
