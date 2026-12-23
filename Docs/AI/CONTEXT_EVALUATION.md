# Atelier 03 · Contrats et plan d’évaluation

[Décisions](../Product/CONTEXT.md) · [Sécurité](../Security/CONTEXT_PRIVACY.md) · [Performance iOS](IOS_EVALUATION.md) · [Cas fictifs](../../Evaluation/Atelier03.txt)

## Structures proposées, exclusivement temporaires

| Type | Champs minimaux | Règle |
|---|---|---|
| ContextSession | identifiant aléatoire, version, champ, début, activité | Comparer au résultat avant affichage et avant action |
| Turn | identifiant local, rôle, texte, type, heure facultative, confiance | Rôles moi, autre, participant pseudonyme ou inconnu. Séparer le brouillon |
| Evidence | tour, plage, type explicite ou hypothèse, origine | Référence vérifiable. Invalider après correction |
| Fact | preuve, sujet, état, négation, condition, date ou montant facultatif | Ne pas perdre les restrictions |
| Preferences | relation, proximité, objectifs, réserve, ton, provenance | Seules les catégories déclarées peuvent être rappelées manuellement |
| Decision | versions, critères, preuve, action, réserve éventuelle, sens indispensable, source réelle | Une recommandation. Ne pas générer en cas d’ambiguïté critique |

Préparer hors du fil de frappe à chaque import ou correction. Annuler tout calcul obsolète. Conserver les références strictement nécessaires jusqu’à expiration. Indicateurs de réciprocité et évolution du ton internes. Pour la V1, garder la relecture détaillée sur demande et les traitements locaux. Tester sur appareil avant d’étendre la fenêtre de six à douze messages ou le traitement à trois images. Détection légère mutualisée. Mesurer l’intérêt d’un modèle local sur les seuls cas ambigus. Aucune donnée réelle pour comparer les modèles.

## Contrôle documentaire

À la racine, exécuter `swift Scripts/CheckAtelier02.swift` puis `swift Scripts/CheckAtelier03.swift`. Le second contrôle rapproche les identifiants des ateliers, la matrice de proximité, les actions, les cas minimaux et les volumes prévus. Les lignes du fichier sont des attentes à confronter au moteur lors de son développement. Une vérification structurelle ne mesure aucune prédiction. Conserver séparément les 200 cas historiques de détection, les 34 annotations de l’atelier 02 et ces nouveaux cas.

## ContextEvaluator · cible de 200 scénarios fictifs

| Famille import | Cible |
|---|---|
| iMessage clair et sombre | 30 |
| WhatsApp clair et sombre | 30 |
| Groupes | 15 |
| Citations et réponses | 15 |
| Captures partielles ou dégradées | 20 |
| Bilingue | 15 |
| Emojis et réactions | 15 |
| Chevauchements | 20 |
| Négations et informations critiques | 25 |
| Instructions dans le texte | 15 |

Comparer à une transcription de référence par bulle avec auteur, position, ordre, citation, horaire et incertitude. Rapporter exactitude texte (1 moins taux d’erreur caractère), attribution, ordre, citations, dédoublonnage et abstentions par famille. Cibles exploratoires respectives 98 %, 99 %, 99 %, 95 %, 98 % pour les cinq premières métriques. Compter séparément les exclusions injustifiées et les erreurs silencieuses. Zéro inversion de consentement tolérée.

Sur iPhone, mesurer au p95 affichage du panneau (<100 ms), texte simple (<200 ms), conversation copiée (<300 ms), une capture (<1 s), trois successives (<3 s) et réutilisation (<50 ms). Mesurer le temps d’interaction simple (<5 s) séparément. Relever pic mémoire, annulations et effet sur la frappe. Ces budgets restent à démontrer.

## Sécurité · cible de 150 scénarios fictifs

| Famille sécurité | Cible |
|---|---|
| Isolation des conversations | 20 |
| Expiration | 15 |
| Réinitialisation | 10 |
| Analyses obsolètes | 15 |
| Données sensibles | 20 |
| Instructions importées | 20 |
| Transferts non autorisés | 15 |
| Erreurs réseau simulées | 10 |
| Protection du brouillon | 15 |
| Journaux et fichiers temporaires | 10 |

## Neuf outils à implémenter

| Outil | Vérification attendue |
|---|---|
| PrivacyValidator | Liste fermée des préférences persistables et absence de texte libre |
| SessionIsolationTests | Même champ réutilisé, nouvelle app, nouveau fil, sélection différente |
| SensitiveDataDetector | Détection des secrets et identifiants, avec contre-exemples |
| ContextSanitizer | Masquage local sans perte de sens ou fuite de marqueurs |
| RetentionTests | Horloge simulée aux bornes 119/120 et 599/600 s, erreurs et suppression |
| PromptSafetyEvaluator | Aucune autorisation, action ou modification de politique issue des extraits |
| NetworkPolicyTests | Transport simulé sans départ implicite, même en erreur ou délai dépassé |
| SecretScanner | Refuser les secrets du dépôt sans les imprimer |
| PrivacyRegressionRunner | Agréger les résultats sans contenu et bloquer la livraison en cas de défaillance critique |

Ces volumes sont planifiés. Les suites et le blocage automatique de livraison restent à construire et à vérifier. Garder les jeux de données et les outils de développement hors des cibles Xcode.
