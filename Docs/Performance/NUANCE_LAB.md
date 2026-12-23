# Nuance Lab · Qualification P11

[Budgets P12](PERFORMANCE_ARCHITECTURE.md) · [Corpus et méthode](../AI/MODEL_EVALUATION.md) · [Sécurité](../Security/REWRITE_SAFETY.md)

## Disponible dans le dépôt

Les boutons de diagnostic actuels évaluent une question fictive dans l’app et séparément dans le clavier. Les trois campagnes ci-dessous restent à développer. Exécuter depuis la racine `Scripts/atelier06.sh` pour vérifier les spécifications 02 à 06, les règles hors ligne et reproduire les essais P04 et P07, sans modèle Apple ni requête réseau.

### Référence exploratoire sur Mac arm64, Swift 6.3.3, règles de 97a7c42

- P04 · Simulation de 86 caractères. À 65, 120 et 235 ms par touche, les occasions locales fixes/adaptatives sont 18/18, 86/18 et 86/21. Les occasions Apple sont 1/2, 1/2 et 1/1 avant filtre de pertinence. Ce calcul ne mesure ni appels effectifs, ni batterie, ni latence visible.
- P07 · [200 cas historiques](../../Evaluation/Scenarios.txt), dix groupes exclus tour à tour, doublons textuels en minuscules retirés de l’apprentissage. Décision binaire sur le seul brouillon par proximité aux deux centroïdes de trigrammes normalisés. VP/FN/FP/VN obtenus pour Swift 64/0/0/136, trigrammes 50/14/26/110, union 64/0/26/110, intersection 50/14/0/136. p95 observé de 49,708 µs pour les trigrammes seuls, entraînement exclu. Les règles ont déjà été travaillées sur ce corpus. Aucune preuve de généralisation ni de pertinence des catégories. Mesures variables, aucun seuil de durée sur machine de CI.
- Autres essais ponctuels de l’atelier, sans reproduction automatique dans ce script. Sur textes courts, détection locale p95 de 0,91 ms. Sur une série longue, 22,82 ms contre 1,48 ms sur le seul suffixe de 96 caractères, avec décisions divergentes. Quatre classifications Apple sur deux exemples ont pris 15,67 à 19,43 s, aucune retenue. Une simulation de moteur occupé a atteint environ 696 ms d’attente. Ces observations ne qualifient pas l’iPhone.

## Campagnes proposées

Diagnostic rapide de 15–30 s, campagne complète de 2–5 min et investigation de 15–30 min, durées à calibrer. Lancement volontaire, arrêt possible, données fictives seulement. Un bouton dans Réglages lance les essais internes à l’app. Répéter séparément dans chaque extension avec le clavier actif. Afficher les essais non exécutés et les motifs d’échec. Ne pas présenter une règle locale comme réponse Apple.

| ID | Scénario | Contrôle |
|---|---|---|
| B01 | Disponibilité | Langue, appel effectif, réponse validée, secours hors ligne dans chaque processus |
| B02 | Frappe | AZERTY/QWERTY, deux pouces, doubles lettres, accents, rotation, curseur, comparaison Apple avec et sans IA Nuance |
| B03 | Détection | D01–D16 sur scénarios inédits, faux positifs, convergence incrémentale et complète |
| B04 | Contexte | C01–C12, locuteurs, changement d’intention, navigation interne et expiration |
| B05 | Rédaction | R01–R12, fidélité, transformation utile, naturel et réserve en comparaison aveugle |
| B06 | Protections | Consentement, soutien, refus, sécurité, confidentialité et confiance choisie |
| B07 | Anticipation | Plans réutilisés, invalidés ou inutiles, gain après appui et coût |
| B08 | Remplacement | Sélection complète, partielle, Unicode, modifiée, tronquée ou absente, double pression et insertion non confirmée |
| B09 | Concurrence | Moteur bloqué, annulation tardive, délais inversés, fermeture et changement de champ |
| B10 | Mémoire | Pics OCR, modèle et cache, cent ouvertures, références après fermeture, diagnostics de terminaison |
| B11 | Énergie | Instruments sur appareil, 15 minutes de frappe, repos, économie d’énergie et récupération thermique |
| B12 | Confidentialité | Aucune persistance privée, aucun accès complet, aucune réutilisation intersession ni sortie réseau |

## Décision de livraison

- Mesurer du contact au rendu et de la demande à la proposition utilisable. Distinguer temps d’attente, calcul et confirmation de l’hôte. Publier effectifs, médiane, p95, p99 si effectif suffisant, erreurs, abstentions, annulations et dépassements. Séparer appels initiaux et à chaud. Comparer uniquement versions sur corpus, environnement et appareil comparables.
- Cibles sur données inédites avec incertitude par famille. Précision ≥ 92 %, rappel ≥ 90 %, rappel des expositions importantes ≥ 95 %, fausses alertes ≤ 3 % des messages ordinaires. Fidélité ≥ 98 %, style ≥ 90 %, utilité ≥ 85 %, ponctuation seule < 5 % quand le fond doit changer. Évaluer l’intérêt du classificateur contre les règles seules.
- Bloquer si crash reproductible, perte ou duplication de touche sur séquence valide, écriture incorrecte, altération critique, résultat obsolète appliqué ou fuite. Une mesure manquante reste non vérifiée. Exiger compilation et essais physiques regroupés dans Notes, Messages et WhatsApp avant qualification stable. Ne jamais envoyer les messages de test.
- Rapport facultatif local et effaçable limité à version, environnement, moteur, version du corpus et agrégats fictifs. Export volontaire seulement. Aucun identifiant permanent, message, capture, vecteur personnel ou journal de frappe. Calibration facultative à l’aveugle, conserver uniquement les préférences explicitement validées.

## Ordre de développement

P0 instrumenter puis stabiliser frappe et remplacement. Isoler sessions et concurrence, détection adaptative, préparation, rédaction et validation. Qualifier Apple, ressources et diagnostics. P1 tester le classificateur, la bibliothèque enrichie et éventuellement une comparaison distante séparée sur exemples fictifs. P2 spécialisation si gain démontré. Branche et PR par lot, contrôles avant fusion et TestFlight par lots.
