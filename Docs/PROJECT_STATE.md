# Nuance · Point de reprise

[Definition of Done et preuves à joindre](DEFINITION_OF_DONE.md)

[Plan par lot](Architecture/PLAN_IOS.md) · [Stratégie de tests](TEST_STRATEGY.md) · [Décisions produit](Product/VISION.md) · [Objectifs de performance](Performance/PERFORMANCE_ARCHITECTURE.md)

## État du développement

- **Première ouverture sur simulateur.** La [PR 50](https://github.com/jsauron/Nuance/actions/runs/51819989874) a vérifié les deux dispositions en une sélection. Sur le [build 23](https://github.com/jsauron/Nuance/actions/runs/51821886804), le parcours a d’abord échoué dans Réglages. Sur la reprise, la grille QWERTY a été construite en 76 ms puis déconnectée avant apparition. Seule la réouverture du champ vide a permis la frappe. Aucun envoi. La suite ouvre désormais Général après le retour dans Réglages. Pour isoler la concurrence des interrogations d’accessibilité, elle laisse les six premières secondes après le début du geste sans nouvelle interrogation, dans le budget existant. Comparer SIM_FOCUS, SIM_STAGE et SIM_SERVICE avec les confirmations des lettres. Les traces sont limitées au simulateur de diagnostic. Une réussite isolée ne qualifie pas l’iPhone.

- **Interface native avant L04h.** Le bandeau des deux dispositions porte le signal sur le logo, avec les complétions à côté. La carte n’autorise un remplacement que sur sélection vérifiée. Une restauration est proposée pendant dix secondes après confirmation par l’hôte, sur resélection exacte. Une seconde version suppose deux formulations réelles et admissibles.
- Relation et intention restent actives dans le brouillon. L’extrait facultatif nécessite une vérification manuelle et disparaît à la relecture, au changement de champ, après 120 secondes d’inactivité, au bout de dix minutes au plus ou à la fermeture. Seuls les deux choix peuvent être mémorisés sur demande. Les règles exploitent les tours explicitement attribués, sans déduire les auteurs.
- Le lancement manuel du workflow **App iOS** génère une galerie de 34 rendus fictifs clairs et sombres. Le clavier y est rendu par UIKit hors messagerie. La suite clavier séparée active les extensions dans un champ du simulateur. Sur appareil, il reste à mesurer la frappe, à vérifier les champs Messages et WhatsApp et à tester le modèle Apple.

- [Accueil et guide](https://github.com/jsauron/Nuance/pull/13), [séparation des suites](https://github.com/jsauron/Nuance/pull/14) et [apostrophe AZERTY](https://github.com/jsauron/Nuance/pull/16) intégrés.
- [Sélection des dispositions](https://github.com/jsauron/Nuance/pull/15) réussie sur un simulateur après des échecs intermittents. Vérifier sur iPhone physique. Aucun résultat de simulateur ne mesure la vitesse de frappe réelle.
- Les spécifications des ateliers ne constituent pas une implémentation. La référence de régression utilise des cas fictifs connus. La qualité sur des cas inédits et la disponibilité réelle de Foundation Models dans les extensions restent à établir.
- Aucun modèle distant en V1. Aucun texte utilisateur dans les jeux de tests, les journaux ou les artefacts.

## Validation avant L04c

Appliquer le [modèle de PR](../.github/pull_request_template.md), les [contrôles qualité](TEST_STRATEGY.md#contrôles-qualité) et la [coordination des PR](TEST_STRATEGY.md#coordination-des-pr). La mesure initiale sur la base `f8beced` relève 48 diagnostics SwiftLint, dont 18 de complexité, et 838 écarts SwiftFormat avec les règles versionnées. Réduire cette dette dans les modules concernés, en isolant les gros reformatages. Les profils Swift et la comparaison de durée ne changent aucune logique du clavier.

## File de travail

Pour chaque lot, consulter les [correctifs UX et critères de sortie L01–L08](Architecture/PLAN_IOS.md#correctifs-ux-par-lot) et les [maquettes obligatoires](Product/Maquettes/README.md). Les résultats historiques L02 et L03 restent acquis sur leur périmètre. Le suivi commence par la sécurité du brouillon et la frappe, puis par UX04 C et UX05 D avec le test du bandeau.

[Priorités IA et critères de sortie par lot](Architecture/PLAN_IOS.md#priorités-ia-par-lot) · [Roadmap P0–P3](ROADMAP.md)

| Lot | Périmètre et propriétaire du code | Prérequis | Preuve attendue |
|---|---|---|---|
| L01 | Infrastructure, scripts, contrats du moteur | [CI par lots et contrats séparés](https://github.com/jsauron/Nuance/pull/18) | Matrice par PR, référence locale et invariants de séparation |
| L02 | Clavier, saisie et gestes | Base P0.2a | P0.2b, deux pouces, erreurs et p95 sur appareil |
| L03 | Design et accessibilité | Géométrie stabilisée en L02 | UX15 en clair et sombre, VoiceOver, texte agrandi |
| L04 | Détection | L01 | P1 · D01–D16, calibration, faux positifs et omissions sur jeu indépendant |
| L05 | Contexte | Contrats L01 | P1 · C01–C12, imports hostiles, attribution, effacement et isolation des sessions |
| L06 | Rédaction | L04 et L05 | P1 · R01–R12, fidélité, abstention sélective, risque–couverture et contre-exemples |
| L07 | Orchestration et performance | L04–L06 | P1 · Annulation, source réelle, budgets P01–P12. P2 · Quantification conditionnelle |
| L08 | Intégration | L02–L07 | P1 · Recette physique, robustesse de bout en bout et contrôles de livraison |

[L02 · Frappe](https://github.com/jsauron/Nuance/pull/19) couvre les gestes qui se chevauchent, la complétion et les tests synthétiques. [Campagne iOS](https://github.com/jsauron/Nuance/actions/runs/51636169183) réussie avec réouverture du champ vide pour QWERTY. AZERTY direct. Avant TestFlight, vérifier le démarrage direct des deux claviers et mesurer le p95 sur iPhone. Les quatre frappes synthétiques en mémoire ont pris 0,56 ms en médiane et 1,54 ms au p95 sur ce simulateur. Ces mesures excluent le système de saisie hôte.

[Nuance Lab · Contrastes](AI/CONTRASTS_V1.md) documente les limites du premier signal local. Le jeu de développement des formulations indirectes reste séparé de la série figée.

[L03](https://github.com/jsauron/Nuance/pull/21) introduit un bandeau de hauteur stable, les libellés accessibles, les couleurs de relecture et l’annulation des modifications du contexte. La grille est prête dès la réapparition de la vue. [Campagne iOS L03](https://github.com/jsauron/Nuance/actions/runs/51642224585) réussie. QWERTY puis AZERTY au premier essai sans reprise, retour à la saisie, annulation des modifications de contexte et remplacement contrôlé. Service Apple inaccessible dans le simulateur. Sur cette exécution, quatre frappes simulées en mémoire ont pris 0,33 ms en médiane et 5,47 ms au p95. Ce dernier chiffre dépasse celui de L02. Deux exécutions de CI ne suffisent pas à attribuer cet écart au code. Les tests UIKit vérifient les positions et valeurs accessibles. La lecture audio VoiceOver, le rendu physique et la bascule dans les messageries nécessitent encore un iPhone.

[Préparation L04](AI/L04_DIAGNOSTIC.md) réalisée hors des cibles iOS. Les résultats Mac écartent pour le premier signal le classificateur Apple génératif actuel et la comparaison aux deux moyennes de vecteurs seule. Les deux essais de diagnostic restent hors du moteur embarqué.

[L04a](https://github.com/jsauron/Nuance/pull/25) protège les citations explicites, les lignes de citation et quelques formes de discours rapporté ou nié. Les règles examinent séparément les fragments extérieurs sans les concaténer. Sur les 64 brouillons de développement, les deux fausses alertes sur citations disparaissent, les 30 omissions subsistent. Les 200 cas historiques passent. Les apostrophes simples ne délimitent pas une citation. En cas de fermeture isolée ou de plus de huit fragments, le système s’abstient. L’attribution libre et la portée grammaticale restent des heuristiques.

[Validation iOS de L04a](https://github.com/jsauron/Nuance/actions/runs/51658691927) réussie sur simulateur. QWERTY demande la réouverture du champ vide, AZERTY démarre directement. Les essais précédents ont aussi connu un [échec du test XCTest pendant la recherche des applications actives](https://github.com/jsauron/Nuance/actions/runs/51653278399) et un [délai dépassé au lancement de l’application](https://github.com/jsauron/Nuance/actions/runs/51655844932). Le démarrage à froid reste à vérifier avant TestFlight.

[L04b · Classificateur local](AI/L04_CLASSIFIER.md) compare les règles, un modèle Core ML et deux combinaisons sur des cas fictifs. Le test séparé de 64 textes donne 13 alertes utiles sur 32 et une fausse alerte pour la combinaison, contre 4 sur 32 et aucune fausse alerte pour les règles. Un refus ferme est aussi signalé à tort sur le jeu de développement. Le modèle est écarté du clavier. Avant toute intégration, distinguer demande et répétition, refus maintenu et concession, puis constituer une série indépendante à double annotation. Les temps du laboratoire sur Mac ne qualifient pas la frappe sur iPhone.

[L04c · Premier diagnostic D01](AI/L04C_DISCLOSURE.md) sur 18 cas fictifs. Les règles manquent les six cas à relire. La combinaison en détecte quatre et intervient aussi sur deux textes protégés et deux cas indécidables. Elle reste hors du clavier. Voir la suite ci-dessous.

[L04c · Intention et actes de parole](AI/L04C_VOLITION.md). Deux séries supplémentaires de 36 brouillons fictifs à double annotation. Sur sa série inédite, la première variante Swift manque 12 conflits sur 12. La seconde en repère 1 sur 12 sans alerte P ou I, mais confond deux sujets dans un contrôle complémentaire. Aucun conflit accepté par la variante Apple sur Mac dans la première série. Aucune intégration.

[L04c · Référentiel produit consolidé](Product/L04c/README.md). Les quatre ateliers valident 31 principes et 98 cas fictifs sur l’intimité, la volonté, la contradiction et la nécessité du détail. Ils couvrent 88 brouillons distincts. Réserver ces cas au développement. La vigilance et la réserve ont chacune leur propre règle C par défaut. Aucune modification du moteur installé.

[L04d · Comparaison par passages](AI/L04D_PASSAGES.md). Sur 33 brouillons fictifs de 11 familles nouvelles, le prototype repère 1 conflit sur 11, les règles et le classifieur Apple de L04c sur Mac aucun. Les vecteurs ne changent aucune des 48 décisions. Une fausse alerte sur une confidence choisie dans les 15 textes complémentaires interdit toute intégration. Le diagnostic sans filtre repère 4 conflits sur 11 et interrompt deux confidences à préserver. Aucun changement du clavier.

[L04e · Trois composants validés au niveau produit](Product/L04e/README.md). Les 110 exercices fictifs et 29 principes couvrent le repérage, l’intention et le lien avec la réserve. Sensibilité interne D. Vigilance C par défaut et D pour les observations numériques, l’investissement affectif potentiellement dévoilé à son insu, les concessions sous pression et les informations privées indirectement identifiables. Aucune modification du clavier.

[L04f · Trois composants évalués séparément](AI/L04F_COMPOSANTS.md). Parmi 33 brouillons inédits et fictifs, le prototype retrouve 43/60 passages, reconnaît 20/33 intentions et 13/32 liens en autonomie. Sur 3 conflits détectés, un seul a deux preuves alignées. Une fausse alerte sur un changement d’avis exclut l’intégration. Sur Mac, le p95 local à chaud vaut 2,038 ms et le classifieur Apple ne livre aucune réponse exploitable dans les 1 500 ms. Aucune conclusion sur iPhone.

[L04g · Temporalité et intentions multiples](Product/L04g/README.md). Les six ateliers valident 342 cas fictifs et 72 principes. T02-G ajoute un exercice de frappe en six étapes. La vigilance C/D, la pause E, les limites de l’accord et les priorités de protection sont des décisions produit. Aucun nouveau modèle dans l’app ou les extensions.

**Bêta intermédiaire** · Le [dernier envoi avant L04g](https://github.com/jsauron/Nuance/actions/runs/51231429551) portait sur le build 19. Après fusion, vérifier les trois suites de livraison sur main et le démarrage des deux extensions sans reprise avant envoi interne. Sur iPhone, comparer la frappe rapide, l’apostrophe AZERTY, le bandeau, le changement de clavier et le remplacement d’une sélection dans [Notes, Messages et WhatsApp](TESTS.md). Distinguer envoi, traitement Apple et tests sur appareil.

**Suite L04** · Faire relire les annotations, isoler pression et changement d’avis puis tester la portée de la réserve sur de nouvelles familles. Conserver les frontières des citations courtes même si leur contenu est écarté. Réserver les séries W et V et les exercices L04e et L04g au développement. Les six cas L04e 03-H1 à 03-H6 relèvent de la relecture avec contexte confirmé en L05. La fidélité des propositions reste à vérifier en L06.

**Diagnostic de livraison** · Le [build 20](https://github.com/jsauron/Nuance/actions/runs/51722113434) s’est arrêté avant l’archive. Sur simulateur iPhone 17 Pro, QWERTY a inséré puis effacé une lettre. Le service AZERTY s’est déconnecté après la sélection, avant la reprise du champ vide et l’expiration du délai d’accessibilité. La [validation précédente](https://github.com/jsauron/Nuance/actions/runs/51658691927) avait nécessité une reprise pour QWERTY. Le test ferme désormais Réglages après l’activation pour isoler sa session d’automatisation. Comparer les deux premières sélections sur simulateur vierge. Un succès ponctuel ne suffit pas à attribuer la cause ni à conclure sur iPhone.

La [première expérience](https://github.com/jsauron/Nuance/actions/runs/51725858812) a écarté la fermeture de Réglages comme solution suffisante. Les deux tests d’accueil ont échoué au lancement par Xcode. Le scénario clavier a nécessité une deuxième sélection QWERTY et une réouverture pour AZERTY. En [séparant compilation, démarrage et exécution](https://github.com/jsauron/Nuance/actions/runs/51730670854), l’app et les tests de calques passent sur iOS 26.5. Les deux extensions évitent désormais la création des calques et chemins de bordure inutilisés sur les lettres. QWERTY reste sélectionné sans contrôles et le service se déconnecte après réouverture. Les gains sur appareil restent à mesurer.

Le [test sur Intel](https://github.com/jsauron/Nuance/actions/runs/51777580273) a expiré après 22 minutes sans valider la bascule. Retour à Apple Silicon sans allonger les délais. Au premier affichage des deux extensions, seuls la grille de frappe et son bandeau sont nécessaires. Le panneau de relecture et de contexte se construit une fois à la première ouverture. Vérifier son absence initiale, son ouverture immédiate et sa réutilisation à plusieurs tailles. Les traces `SIM_SERVICE` indiquent heure, disposition et événement sans recopier le contenu du journal système.

Le [parcours après montage différé](https://github.com/jsauron/Nuance/actions/runs/51781571854) valide les deux sélections directes, la frappe, le panneau et son retour. La sonde Apple apparaît mais son état final reste non confirmé. Le diagnostic fictif doit rester affiché pendant les notifications du même champ. Changer de document, quitter la carte ou fermer le clavier invalide la sonde. Vérifier le libellé final et le texte intact, y compris en cas de repli local.

La [bascule suivante](https://github.com/jsauron/Nuance/actions/runs/51785796563) a bloqué près de 46 s dans le geste de sélection AZERTY avant la vérification de la grille. Surveiller la durée du geste séparément de la boucle de disponibilité. La grille alphabétique inactive reste attachée au contrôleur à sa fermeture avec casse réinitialisée. Le changement de session continue à effacer les gestes, les propositions et le contexte. Les pages de chiffres, symboles et émojis et les grilles en édition privée sont démontées. L’index de développement est désactivé pour les deux simulateurs jetables.

Comparer les horodatages monotones en millisecondes de `SWITCH_TAP`, `SIM_STAGE` (chargement, grille, apparition, document, activation, fermeture), `LAYOUT_READY` et `SWITCH_CONFIRMED` sur le même simulateur. Les étapes internes sont émises uniquement par la compilation de diagnostic du scénario clavier. Une étape manquante ne prouve pas un blocage. Seules les assertions de frappe prouvent l’insertion dans le champ fictif.

[Diagnostic isolé](https://github.com/jsauron/Nuance/actions/runs/51789472325) · Sur iPhone 17 Pro simulé iOS 26.5, 11 018 ms avant le chargement QWERTY, 38 464 ms avant AZERTY, puis montage du clavier en 139 et 266 ms. Déconnexion avant apparition. Fermeture QWERTY en 2 ms. Après reprise, frappe, contexte et remplacement réussis, service Apple inaccessible. Cette exécution reste insuffisante pour livrer. Isoler la charge de simulation en changeant uniquement le profil du clavier sur le même runtime et en observant les compteurs de pagination du Mac. Ne pas déduire une cause mémoire de ces seuls compteurs.

Après la [PR 48](https://github.com/jsauron/Nuance/pull/48), sur iPhone 11 simulé sous iOS 26.5, [l’essai isolé](https://github.com/jsauron/Nuance/actions/runs/51792334000) a réussi au premier geste. La [validation de la PR](https://github.com/jsauron/Nuance/actions/runs/51793982075) a nécessité une deuxième sélection AZERTY et le [build 21](https://github.com/jsauron/Nuance/actions/runs/51799158430) une réouverture pour QWERTY. Aucun envoi. Pour ces deux reprises, les grilles ont été créées sans apparition du clavier. Les reprises surviennent sur des dispositions différentes. Un profil plus léger ne suffit pas. Isoler la première configuration d’iOS en redémarrant le simulateur clavier avant toute installation de Nuance. Garder le refus de livraison en cas de reprise.

Réserver KeyboardViewController.swift à une seule branche à la fois. Préparer les nouveaux cas de Nuance Lab sans retoucher les règles sur le jeu indépendant. Mettre à jour les preuves et les blocages à chaque fin de lot.
