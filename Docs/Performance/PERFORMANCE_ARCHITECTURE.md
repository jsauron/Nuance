# Atelier 06 · Performance du clavier

[Décisions 01–05](../Product/VISION.md) · [Architecture Swift](../Architecture/SYSTEM_ARCHITECTURE.md) · [Protocole de qualification](NUANCE_LAB.md)

**Cible produit validée.** Les composants ci-dessous sont à développer progressivement. Les budgets sont des hypothèses à mesurer sur iPhone. Le clavier actuel conserve ses [délais](../../Core/Typing.swift) de 85 ms, 550 ms, 1 500 ms et 2 500 ms. Distinguer les limites d’attente de la latence réellement mesurée.

## P01 · Délais perceptibles

Les budgets P12 remplacent les cibles antérieures pour l’acceptation. Mesurer du geste au résultat visible, pause et attente comprises. Séparer le délai d’insertion demandé au système du rendu observé dans l’app hôte. Une saisie volontairement prolongée se mesure à partir du geste de validation. Ne jamais retarder une touche pour l’analyse.

## P02 · TouchEngine

Un état éphémère par contact, ordre des pressions conservé malgré les relâchements inversés. Retour visuel au contact, arbitrage entre glissement volontaire, dérive et appui long. Uniformiser voyelles, consonnes et espace. Géométrie d’abord, aide linguistique locale seulement aux frontières ambiguës. Garder retour et suppression stricts. Préserver VoiceOver, AZERTY France, QWERTY, accents, curseur sur espace, verrouillage des majuscules, suppression accélérée et haptique facultative si disponible. Aucune trace individuelle de frappe.

## P03 · IncrementalDraftAnalyzer

Analyser intégralement les textes courts. Pour les longs, invalider le segment modifié et ses dépendances, puis recalculer l’arbitrage global D01–D16. Vérifier citations, négations, contrastes, conditions et cumul. Collage, modification indéterminée ou divergence déterministe imposent une relecture complète du texte accessible. Marquer une portée tronquée comme incertaine. Ne jamais récupérer un historique supposé. Stabiliser les fluctuations, retirer immédiatement une alerte réfutée.

## P04 · AnalysisScheduler

Combiner rythme, syntaxe, contexte confirmé et priorité du signal. La vitesse ne révèle aucune émotion. Essai à calibrer sur la médiane des sept derniers intervalles utiles en excluant pauses longues, changements de clavier et appuis longs. Pause locale de 1,4 fois la médiane bornée à 100–300 ms, éligibilité Apple de 3 fois bornée à 350–650 ms. Une frontière pertinente ou une protection peut avancer le calcul. Une alerte fiable doit pouvoir partir avant le délai adaptatif. Suspendre les calculs lourds pendant les suppressions. La pause seule ne justifie aucun appel Apple. Une alerte principale sans vibration répétée, jamais d’ouverture automatique du panneau.

## P05 · RewritePlanner

Préparer localement but, protections, contrat et stratégie après stabilisation. **Reformulation sur demande en V1.** Une génération anticipée reste une expérience future sur données fictives. Sur appui, revérifier portée et intention, afficher le conseil disponible, puis une seule phrase complète, validée et stable. Une correction de ponctuation ne résout pas une exposition. Si la transformation locale convient, ne pas attendre Apple. Sinon proposer conseil ou abstention selon [I0–I6](../Product/INTERVENTION_POLICY.md). Une autre formulation requiert une action volontaire.

## P06 · ModelHealthMonitor

Distinguer compatibilité, langue, service accessible, occupation, délai, refus, échec du décodage, rejet par les contrôles, signal absent et résultat valide. Un secours local ne compte jamais comme réponse Apple. Classification automatique sélective hors chemin critique et relecture complexe à la demande. Comparer instruction courte, schéma avec ou sans extrait et préchargement conditionnel. Sans justification vérifiable, aucune alerte forte. Tester suspension après trois échecs puis reprise contrôlée. Aucune session ayant vu un message ne passe à un autre fil. V1 sans réseau.

## P07 · Classificateur spécialisé

Comparer trigrammes, Create ML, vecteurs avec classificateur et petit Transformer compressé. Apprentissage exclusivement fictif, progression conditionnelle de 500 à 2 000 puis 5 000 et éventuellement 15 000 cas. Séparer les familles de paraphrases avant entraînement, calibration et test. Sorties multiples D01–D16, protections distinctes, intervention décidée avec C01–C12. Inclure paires contrastées, langage oral, fautes, intentions opposées, citations et attaques par instructions intégrées. Les protections dominent. Refuser une régression par rapport aux règles sur des données inédites. Versionner modèle, corpus, seuils et limites. Le prototype de laboratoire reste exclu du clavier.

## P08 · SessionWorkspace

Une seule session en mémoire. Réutiliser uniquement les calculs dont les dépendances restent valides. Mutualiser les demandes identiques en cours. Pour une proposition, exiger session, champ, révision, sélection et octets visibles identiques, contexte, réglages et moteur compatibles. Vérifier aussi l’expiration sur horloge monotone à chaque lecture et retour. Aucune empreinte persistante. Plafond expérimental de 2 Mo pour les données de travail privées.

Appliquer [C12](../Security/CONTEXT_PRIVACY.md) dès le premier terme entre 120 s d’inactivité et 600 s au total. Seule une action volontaire réarme l’inactivité. Conserver les choix actifs entre panneaux fiables. Purger à fermeture, changement de champ, arrière-plan détecté, doute ou réinitialisation. Libérer extraits, vecteurs et candidats. Seules les préférences génériques peuvent être rappelées manuellement.

## P09 · AnalysisCoordinator

Priorité décroissante de la frappe et de l’invalidation immédiate, puis remplacement, demande manuelle, analyse locale, classification automatique et anticipation. Distinguer état visuel et travail de fond. Une génération active au maximum. Mutualiser si compatible, sinon invalider immédiatement, demander l’annulation et ignorer toute réponse tardive. Attendre une notification de libération effective plutôt que sonder toutes les 40 ms. Après 100 ms de contention, présenter l’aide locale disponible.

Sur pression explicite, relire la sélection et le champ. En cas de doute, I6. Insérer une fois seulement et distinguer confirmation par l’hôte et résultat inconnu. Aucune suppression de secours, seconde insertion automatique ou envoi. Tester les courses entre changement de contexte, délai, double pression et fermeture.

## P10 · ResourceGovernor

Charger le clavier avant les modules optionnels. Réduire préchargement, animations et anticipation en économie d’énergie. Sous pression mémoire, libérer les caches, limiter à une capture volontaire réduite et vérifier la session après OCR. Libérer l’image même en erreur. En état thermique sérieux, suspendre les opérations lourdes. En état critique, conserver saisie, changement de clavier, protections et règles légères. Rétablir progressivement. Aucun calcul IA périodique au repos. Mesurer les pics réels sans supposer une limite universelle de mémoire iOS.

## P11 · PerformanceLab

Diagnostic volontaire en réglages, distinct dans l’app et chaque extension. [Douze familles de tests et critères de livraison](NUANCE_LAB.md). Rapport local facultatif limité aux agrégats synthétiques, effaçable et exporté uniquement sur action explicite. Aucune télémétrie.

## P12 · Cinq circuits et budgets consolidés

1. Frappe indépendante sur le fil principal.
2. Détection immédiate Swift et protections, classificateur facultatif après qualification.
3. Arbitrage contextuel avec réserve 3, confidence choisie et limites prioritaires.
4. Préparation silencieuse locale R01–R12 sans appel distant.
5. Reformulation sur demande, validation globale puis remplacement volontaire vérifié.

| Événement de départ | Résultat | Cible en ms au p95 à chaud |
|---|---|---:|
| Contact | Réaction visuelle | 16 |
| Validation de touche | Demande d’insertion | 30 (idéal 10) |
| Dernière touche pertinente | Premier indice local fiable, pause comprise | 150 |
| Dernière touche pertinente | Conseil local et stabilisation si nécessaire | 300 |
| Entrée disponible | Classification spécialisée | 30 |
| Appui Nuance | Panneau ouvert | 100 |
| Appui Nuance | Proposition locale préparée utilisable | 100 |
| Appui Nuance | Proposition locale complexe utilisable | 300 |
| Appui Nuance | Proposition générative validée | 1 500 |
| Pression sur la proposition | Déclenchement du remplacement vérifié | 80 |

Plafond interactif absolu de 2 500 ms à partir de la demande, file comprise. Couper l’attente, conserver l’aide fiable ou s’abstenir. Comptabiliser les dépassements séparément. Ne pas confondre ce plafond avec l’arrêt physique du modèle.
