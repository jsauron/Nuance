# Atelier 04 · Vérifications et mesures à réaliser

[Décisions](../Product/REWRITING.md) · [Protocole iPhone](IOS_EVALUATION.md) · [Sécurité](../Security/REWRITE_SAFETY.md)

Depuis la racine, lancer swift Scripts/CheckAtelier04.swift. Ce contrôle de structure vérifie références, couverture, paires, pondérations et calcul. Les annotations sont des attentes fictives, pas des prédictions. Ne jamais les utiliser à la fois pour calibrer et valider.

| Corpus | Travail restant |
|---|---|
| [Parcours](../../Evaluation/Atelier04.txt) | Comparer décisions et familles de variantes acceptables |
| [Contrastes](../../Evaluation/RewriteContrastCases.txt) | Changer uniquement le contexte et vérifier le choix |
| [Fidélité](../../Evaluation/SemanticFidelityCases.txt) | Tester les exclusions et produire des mutations de négation, dates, rôles, conditions et promesses avec témoins valides |
| [Abstention](../../Evaluation/AbstentionCases.txt) | Simuler cadence, refus, indisponibilité, import hostile, sélection et session |

## Outillage à construire

Sur appareil, partager extraction et contrat entre analyse du style, génération locale, classement, contrôles et décision. Ordonnanceur annulable, mémoire éphémère bornée, contrôles de fraîcheur et repli hors ligne. Hors extension, prévoir génération de mutations, rejeu synthétique de frappe, comparaison aveugle par paires, étalonnage des poids, simulation d’indisponibilité, contrôle des transitions et régressions, profilage mémoire, CPU, énergie et latence. Aucun contenu personnel. Comparer Swift, petit classifieur, Apple et hybride. Étude distante distincte sur fiction seulement.

## Seuils exploratoires

Séparer les familles de scénarios entre calibration et validation. Annoter plusieurs réponses admissibles. Mesurer sur cas applicables, avec effectifs, erreurs, abstentions et désaccords. Distinguer absence de bon candidat et mauvais classement.

- Génération avec au moins une excellente variante ≥95 %, naturelle ≥95 %, directement utilisable ≥85 %, corrections superficielles présentées comme transformation <2 %.
- Premier choix excellent ≥85 %, présence dans les trois premiers si disponible ≥97 %, préférence aveugle ≥85 %, gain utile ≥90 %, surprotection et sous-protection chacune <5 %.
- Fidélité principale ≥99 %, secondaire ≥98 %, contradictions repérées ≥98 %. Toute erreur critique observée bloque la version. Silence sur messages adaptés ≥98 %, logistiques ≥99 %, fausses alertes importantes <2 %.
- Conserver la cible atelier 02 de premier indice local au p95 ≤150 ms. Tester à part stabilisation visible 150–300 ms et anticipation locale conditionnelle 350–700 ms. Compter la pause dans le délai perçu. Une stabilisation tardive ne valide pas le premier indice.
- Viser travail ajouté synchrone <2 ms, classement Swift <15 ms, contrôles simples <15 ms, candidat en mémoire <50 ms, panneau <100 ms, variante locale <300 ms et génération simple <1 s. Mesurer les cas complexes <2 s séparément sans les compter conformes au budget de 1 s. Vérification spécialisée <100 ms à étudier. Zéro frappe perdue ou écriture périmée. Aucun résultat iPhone revendiqué.
