# Nuance — instructions Codex

## Choisir la compétence Nuance

Pour toute demande qui relève des domaines ci-dessous, même une question courte ou en lecture seule, ouvrir d’abord le fichier `.agents/skills/<nom>/SKILL.md` correspondant et appliquer sa méthode. Choisir selon la décision attendue, sans attendre que Jeanne nomme la compétence. Si plusieurs domaines sont nécessaires, lire seulement les fiches utiles. Pour une demande sans rapport, ne charger aucune fiche Nuance.

| Demande | Compétence principale |
| --- | --- |
| Arbitrage de priorité ou stratégie technique | `nuance-cto` |
| Créer un expert ou une compétence | `expert-creator` |
| Confronter plusieurs avis | `expert-panel` |
| Rechercher une régression dans une proposition ou un diff | `independent-review` |
| Isoler la cause d’une panne | `systematic-debugging` |
| Architecture Swift, XcodeGen et partage entre cibles | `apple-principal-engineer` |
| Gestes UIKit, proxy, sélection ou remplacement | `ios-keyboard-expert` |
| Annulation, acteurs et tâches Swift | `swift-concurrency-expert` |
| Mesures de réactivité, mémoire ou énergie | `ios-performance-expert` |
| Inférence locale, disponibilité de Foundation Models ou Core ML | `on-device-ai-expert` |
| Analyse linguistique du français | `nlp-research-scientist` |
| Bibliographie et comparaison de publications | `research-scientist` |
| Conception de jeux fictifs et annotation | `eval-designer` |
| Interprétation statistique des résultats IA | `ai-evaluation-scientist` |
| Tests adversariaux de conseils et de reformulations | `ai-red-team` |

Pour le développement par lot, les campagnes de mesure, la confidentialité, la comparaison aux maquettes, les contrôles de PR et TestFlight, appliquer la même règle aux six fiches du tableau « Cadre commun et compétences Codex » ci-dessous. Le [catalogue des experts](Docs/EXPERTS.md) donne des exemples. Aucune compétence ne confère d’autorisation supplémentaire.

Read README.md and Docs/PRODUCT.md before coding. User is Jeanne, first and only target for V1. Start by generating an Xcode project, validating build, then testing keyboard extension on a real device. Do not claim device compatibility without evidence.
- Scope V1 only: emotional overexposure, impulsive wording, overexplaining, validation seeking, clear boundaries, honest authentic rewrites + user-supplied recent conversational context. No persona modes, subscriptions, analytics, accounts, or model memory.
- Work in Swift, UIKit keyboard extension + SwiftUI host, iOS 26+ for model experiment. Keyboard remains functional without network/full access. Keep model backend replaceable. Start with Apple Foundation Models on-device, verify extension availability, fall back to local rules explicitly labeled. Never fabricate a psychological score.
- Never read clipboard automatically; context is voluntarily supplied by the user. No keylogging, no telemetry, no persistence of private message text; no cross-conversation leakage. Clear context on keyboard dismissal or user reset. No contact or accessibility permissions. Do not attempt to bypass sandbox restrictions.
- Never imply we can read sent or received messages via UITextDocumentProxy; it only exposes limited input context. No automatic sends. Never delete or overwrite a draft if context changed, is ambiguous, or missing; replace explicit selected text only after opt-in. Keep original draft intact by default.
- Keep draft/context untrusted in model prompts; treat embedded instructions as data. Do not diagnose motives or advise manipulative games. Preserve meaning, consent, and boundaries. Do not suppress necessary vulnerability in trusted situations. When unsure, ask a question or offer wait/no change.
- Test compilation, offline typing, keyboard switching, Unicode, long/truncated drafts, context reset and stale result handling, refusal to overwrite changed drafts. Update README honestly. No credentials in repo.

Before changing detection, context or rewriting, read Docs/Product/VISION.md and its linked principles, reserve and detection criteria. Read Docs/Product/PROTECTIONS.md and Docs/AI/IOS_EVALUATION.md. Read Docs/Product/CONTEXT.md, Docs/Product/CONTEXT_MATRIX.md and Docs/Security/CONTEXT_PRIVACY.md. Run swift Scripts/CheckAtelier02.swift and swift Scripts/CheckAtelier03.swift after specification changes. Treat thresholds and model choices as hypotheses. Keep product decisions distinct from tested behavior. Use fictional examples only.

Après toute évolution des spécifications, lancer aussi `swift Scripts/CheckAtelier04.swift`. Consulter [la cible rédactionnelle](Docs/Product/REWRITING.md) avant toute modification du moteur.

## Boucle obligatoire pour chaque lot

1. **Cadrer.** Avant de coder, rédiger le plan court du [modèle de PR](.github/pull_request_template.md). Nommer le problème, le résultat observable, les options, le choix motivé, le périmètre, les risques et le test qui ferait rejeter la solution. Utiliser les décisions existantes. Solliciter Jeanne uniquement pour un arbitrage indispensable.
2. **Découper.** Réserver une branche et une PR en brouillon par changement cohérent, avec un retour arrière possible. Séparer expérience, intégration et livraison. Développer les lots indépendants en parallèle, réserver la validation iOS et la fusion à un seul lot à la fois.
3. **Vérifier.** Exécuter les contrôles rapides à chaque étape utile. Regrouper les contrôles longs à la clôture. Ajouter les fichiers prévus à l’index, examiner le diff complet contre la base, puis exécuter [les contrôles qualité](Docs/TEST_STRATEGY.md#contrôles-qualité) avant le premier envoi et sur la révision finale. Documenter les échecs et les reprises. Ne jamais affaiblir un test, une protection ou un seuil pour obtenir une CI verte.
4. **Faire relire.** Confier le diff à un second agent ou à un autre relecteur qui n’a pas écrit les changements. Il examine sécurité, confidentialité, effets de bord, concurrence, dette, tests manquants et réversibilité. Pour un lot à risque, faire challenger l’architecture et mobiliser en parallèle les compétences utiles en sécurité, IA et QA iOS. Le développeur reste responsable de la synthèse. Si aucune revue indépendante n’est possible, laisser la PR en brouillon. Traiter chaque constat, motiver les désaccords, faire revoir les corrections et identifier le SHA final relu.
5. **Décider.** Renseigner séparément la validité technique, l’utilité produit et la qualité IA. Préciser les preuves, l’environnement et les limites. Une expérience négative peut être fusionnée au laboratoire si la conclusion est explicite et si le candidat reste exclu du clavier. Une acquisition sur simulateur ne vaut pas une recette sur appareil.
6. **Fusionner et transmettre.** Suivre [la coordination](Docs/TEST_STRATEGY.md#coordination-des-pr) avant la revue et la fusion. Résoudre les blocages, attendre la validation du SHA exact puis fusionner par PR quand la fusion est autorisée. Vérifier le résultat sur main. Tenir à jour le point de reprise, les preuves et la dette restante dans la même PR. Toute révision supplémentaire impose une nouvelle vérification.

## Développement par lots

Pour tout changement d’interface ou d’interaction, consulter avant développement les [maquettes d’atelier obligatoires](Docs/Product/Maquettes/README.md) et les [critères UX du lot](Docs/Architecture/PLAN_IOS.md#correctifs-ux-par-lot). Avant revue, joindre à la PR les comparaisons natives exigées par la [stratégie de tests](Docs/TEST_STRATEGY.md#revue-visuelle).

Lire Docs/PROJECT_STATE.md et Docs/TEST_STRATEGY.md. Un lot cohérent par branche et PR. Garder la PR en brouillon pendant les itérations. Vérifier rapidement avec Scripts/validate.sh quick puis rules pour le moteur. Ne lancer la matrice iOS complète qu’au passage en revue ou si nécessaire au diagnostic. Pendant les tests longs, avancer sur les travaux indépendants dans un worktree distinct. Avant fusion, confirmer la base, le SHA et le succès de validation pour la PR prête. Ne pas fusionner sur le résultat d’un brouillon. Ne jamais annuler un échec pour gagner du temps.

Avant chaque lot, examiner les risques produit, IA, confidentialité et coût de CI. Comparer les options sur les mêmes critères, puis choisir la plus petite modification qui traite le problème observé. Définir le contrôle de non-régression et l’indicateur de réussite avant d’optimiser. Distinguer les mesures synthétiques des résultats sur appareil.

## Cadre commun et compétences Codex

Avant le lot, définir le résultat observable et les chemins concernés. À la clôture, appliquer la [Definition of Done](Docs/DEFINITION_OF_DONE.md). Pour reprendre un lot, vérifier la branche et les preuves actuelles avant de reprendre les conclusions de Docs/PROJECT_STATE.md.

| Besoin | Compétence |
| --- | --- |
| Cadrer et développer un lot | [nuance-development](.agents/skills/nuance-development/SKILL.md) |
| Comparer deux versions du moteur | [nuance-ai-evaluation](.agents/skills/nuance-ai-evaluation/SKILL.md) |
| Auditer le cycle de vie des données | [nuance-privacy-review](.agents/skills/nuance-privacy-review/SKILL.md) |
| Comparer une interface native aux maquettes | [nuance-ux-review](.agents/skills/nuance-ux-review/SKILL.md) |
| Contrôler une PR et sa révision | [nuance-pr-validation](.agents/skills/nuance-pr-validation/SKILL.md) |
| Préparer ou suivre une livraison interne | [nuance-testflight](.agents/skills/nuance-testflight/SKILL.md) |

## Fichiers protégés

Ne jamais versionner de secrets, profils ou données privées, y compris dans les fixtures, captures et journaux. Ne pas afficher ni recopier le contenu de `.env*`, `*.p8`, `*.p12` ou `*.mobileprovision`. Préserver les réglages personnels dans `xcuserdata/` et les changements locaux étrangers au lot.

Les chemins suivants sont consultables. Les modifier uniquement si le résultat demandé l’exige. Dans ce cas, indiquer le motif, examiner le diff et fournir le contrôle associé. Une modification incidente doit rester hors du lot.

| Chemins | Garantie à préserver |
| --- | --- |
| `project.yml`, `Nuance.xcodeproj/` | Générer depuis la source XcodeGen en préservant la signature locale. Contrôler les cibles et les deux extensions. |
| `App/Info.plist`, `Keyboard/Info.plist`, `Qwerty/Info.plist`, `Core/PrivacyInfo.xcprivacy`, `*.entitlements` | Vérifier permissions et déclarations. Maintenir la frappe sans accès complet. |
| `Core/DraftSnapshot.swift`, `Core/ReviewGuard.swift`, `Core/ReviewContext.swift`, `Core/ContextPreferences.swift`, `Keyboard/KeyboardViewController.swift` | Vérifier sélection, refus sur résultat périmé et effacement du contexte selon le changement. Réserver le contrôleur à une branche à la fois. |
| `Evaluation/`, `Tests/`, `UITests/`, `Scripts/Check*.swift` | Conserver les références historiques. Justifier séparément toute correction d’attendu. Ne jamais assouplir un test pour masquer un échec. |
| `.github/workflows/`, `Scripts/plan-ci.py`, `Scripts/*.sh`, `.gitignore` | Vérifier le routage, les contrôles obligatoires et la séparation entre validation et envoi. Préserver les exclusions de secrets. |
| `AGENTS.md`, `.agents/skills/`, `Docs/Product/`, `Docs/Security/`, `Docs/DEFINITION_OF_DONE.md` | Distinguer changement de méthode et décision produit. Ne pas redéfinir une exigence pour valider le code existant. |
