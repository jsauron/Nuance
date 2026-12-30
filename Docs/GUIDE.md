# Nuance · Guide technique

[Retour à la présentation](../README.md)

## Captures du simulateur

<p align="center">
  <a href="Images/accueil.png"><img src="Images/accueil.png" width="32%" alt="Accueil de Nuance avec la carte Pro et le bouton Activer le clavier"></a>
  <a href="Images/signal.png"><img src="Images/signal.png" width="32%" alt="Essai privé avec le clavier AZERTY de Nuance et un brouillon fictif"></a>
  <a href="Images/conseil.png"><img src="Images/conseil.png" width="32%" alt="Carte de relecture ouverte dans le clavier Nuance"></a>
</p>

*Captures du simulateur iOS 26 avec des exemples fictifs. Clique sur une image pour l’agrandir.*

**Sur l’accueil**, tu peux tester trois exemples préécrits. Dans la carte « Pro », touche « Tu as eu le temps de regarder mon dossier ? » pour essayer la relance plus directe, puis « Annuler » pour retrouver le texte initial.

**Dans l’essai privé**, le clavier relit « Tu m’en veux ? Promis ? ». Le bandeau orange « À relire » invite à préciser ce que tu attends de la réponse.

**Dans la carte de relecture**, le clavier propose « Est-ce que tu m’en veux pour quelque chose ? » si tu souhaites comprendre la raison. La mention « Règles locales · sans IA » indique la source de ce conseil. Tu peux sélectionner le passage à remplacer ou toucher « Garder mes mots ».

## État du prototype

[UX15 · Parcours validés et plan d’intégration iOS](Product/UX15.md) décrit la cible. Le code source comprend le guide, les trois cartes et le bandeau adaptatif.

Projet natif iOS 26+, hôte SwiftUI et deux claviers UIKit. Voir le [dernier envoi documenté](PROJECT_STATE.md). La révision P0 est décrite dans [le suivi produit](ROADMAP.md). Le Mac de préparation utilise les Command Line Tools. Xcode complet est nécessaire pour les essais iOS, localement ou via GitHub Actions.

## Vérifier l’IA dans la nouvelle version

Dans le clavier, choisir Réglages → Tester l’IA du clavier. Le test demande au modèle une réponse fictive, sans utiliser le brouillon. Le test mesure une détection fictive de réassurance. « Signal reconnu », « Signal manqué » ou « Réponse écartée » et le temps du modèle sont affichés. Ce test n’envoie rien et ne mesure pas la latence des touches. Comparer au test de l’app dans Confidentialité en cas d’échec. Le statut de l’app ne suffit pas à confirmer le fonctionnement du clavier. Une réponse trop lente ou insuffisamment fidèle peut être écartée même après un test positif. La source affichée distingue aussi les variantes locales des variantes générées.

## Installation

1. Installer Xcode avec le SDK iOS 26 ou ultérieur et terminer son premier lancement. Exécuter ./Scripts/build-ios.sh pour compiler sans signature. Pour ajouter XCTest, définir SIMULATOR_ID avec l’UUID d’un simulateur iOS 26 installé.
2. Ouvrir Nuance.xcodeproj. Pour Nuance, NuanceKeyboard et NuanceQwerty, choisir la même équipe dans Signing & Capabilities. Les identifiants proposés sont fr.jeannesauron.nuance et les suffixes .keyboard et .qwerty. Adapter les identifiants si indisponibles. Le projet est déjà généré. Après modification des sources ajoutées ou des cibles dans project.yml, xcodegen generate recrée le projet et peut écraser les réglages locaux de signature.
3. Brancher l’iPhone déverrouillé, accepter la confiance et activer le mode développeur si demandé. Choisir le schéma Nuance puis l’iPhone et lancer Run.
4. Sur l’iPhone, ouvrir Réglages › Général › Clavier › Claviers › Ajouter un clavier › Nuance. Choisir AZERTY, QWERTY ou les deux selon les options proposées par iOS. Dans Notes, maintenir 🌐 et choisir Nuance. Vérifier le bouton Nuance, les trois couches de Contexte et l’icône clavier. Après une pause de frappe de 85 ms, une règle locale peut afficher une question et un repère coloré avec son libellé. Seul un appui lance l’analyse détaillée. Les règles ne comprennent pas toutes les formulations. Tester « Tu m’en veux ? » sans accès complet dans Notes, puis Messages et WhatsApp avec des exemples fictifs. Suivre Docs/TESTS.md.

## Relecture et frappe

La relecture distingue un ressenti exprimé avec une incertitude de la simple correction de forme. Les règles ne condensent que certaines combinaisons complètes, sans ajouter de cause ni de demande. La ponctuation et les apostrophes seules ne comptent pas comme une reformulation IA. Les conseils restent à relire. Le calcul du signal local se fait hors de la boucle de saisie avec vérification du brouillon au retour. La latence en saisie rapide dans Messages et WhatsApp doit être mesurée sur iPhone. La carte indique la source, avec le temps de relecture accessible via VoiceOver, sans journal. Certaines variantes locales sont proposées immédiatement quand le contexte libre est vide. Sans sélection, la carte invite à sélectionner le texte. Le déplacement des poignées conserve la proposition si le texte visible complet reste identique. Un remplacement est confirmé seulement si le contenu renvoyé par la messagerie correspond au résultat attendu. Si iOS masque les bords, le clavier refuse le remplacement. Une copie locale de 60 secondes est proposée uniquement sur demande si le clavier dispose déjà de l’accès complet. Pas de seconde insertion automatique.

Pour mesurer séparément les règles locales et les appels Apple sur des cas fictifs sur Mac, compiler avec `swiftc -O Core/*.swift Scripts/Latency.swift -o /tmp/nuance-latency` puis lancer `/tmp/nuance-latency`. Le temps du moteur exclut les délais de frappe et le rendu.

## Utilisation

Le clavier utilise des touches en relief dessinées avec UIKit et une carte en verre dépoli. Le bouton bleu Nuance lance la relecture. Les suggestions disponibles restent accessibles pendant un signal. Le bandeau conserve sa hauteur, y compris avec « À relire » en orange ou « Pause » en rouge. La relecture peut citer un passage vérifié dans le brouillon. Les réglages système de contraste et de transparence sont pris en compte. Le texte des cartes suit la taille système, avec une taille plafonnée pour le bandeau et des lettres fixes pour préserver la grille. En cas de signal, son halo pulse deux fois sauf si Réduire les animations est activé. Le clavier suit l’apparence iOS et utilise la hauteur fournie par le système. En AZERTY, l’apostrophe se trouve à droite du N. Sous 123, « ? » est au milieu de la troisième rangée, entre la virgule et le point d’exclamation. Les symboles sont sous 123 puis #+=. La touche 123 revient aux chiffres. Maintenir une lettre pour ses accents. Le bouton sourire ouvre une palette locale réduite. La disposition est personnalisée et le clavier système reste accessible via le globe.

- Écrire puis sélectionner le passage avant de toucher Nuance. Sans sélection, iOS peut ne fournir qu’un fragment autour du curseur. Le clavier n’accède pas aux bulles des conversations. Au-delà de 2 000 caractères, sélectionner un extrait.
- Après 85 ms de pause, le clavier affiche l’indice des règles locales. Après 550 ms, il tente une classification automatique avec Apple Foundation Models sur l’appareil (5 mots minimum, 24 à 2 000 caractères, hors sélection). Une alerte IA doit être étayée par un extrait retrouvé dans le texte. Dans le build 13, une décision sans alerte peut retirer l’indice initial. Le correctif suivant réserve l’IA automatique aux textes sans signal local ni limite reconnue, avec plusieurs propositions ou au moins dix mots. La source affichée distingue « IA Apple » et « Règles locales ». Un changement de texte, de champ, de sélection ou de vue invalide la réponse. L’analyse détaillée avec contexte et reformulation reste sur demande. La classification automatique n’utilise ni contexte importé ni presse-papiers. Disponibilité et latence dans l’extension à vérifier sur iPhone. Les règles locales sont indiquées en cas d’indisponibilité ou de résultat invalide. Elles utilisent quelques formulations prédéfinies et ne comprennent pas toutes les nuances. Relire toute suggestion.
- Icône à trois couches → Relation et Intention, puis un seul texte facultatif. Écrire, coller du texte ou copier une capture puis toucher l’icône de collage de Capture. Vérifier le texte reconnu et retirer les informations privées inutiles avant analyse. Le collage dépend des autorisations iOS. Le clavier ne demande pas l’accès complet.
- Appliquer confirme la relation et l’intention pour le même brouillon. La session expire après deux minutes d’inactivité ou dix minutes au total. Dans le panneau d’import, Annuler ou le bouton Clavier abandonne les modifications en cours. Pendant la saisie d’une note privée, la croix annule la saisie et Valider revient à l’aperçu. Un extrait libre reste à confirmer. Fermer le clavier efface le contexte.
- Toucher directement la phrase bleue remplace uniquement une sélection inchangée et vérifiable. Après une relecture sans sélection, sélectionner exactement le texte relu dans un champ sans autre contenu pour activer la phrase. Si iOS ne permet pas la vérification, le brouillon reste intact. Dans Essai privé, le bouton modifie seulement le brouillon de l’app.
- Aucun stockage de messages, journal de frappe, appel réseau applicatif ou lecture automatique du presse-papiers dans le code Nuance. Le presse-papiers système reste sous le contrôle d’iOS.

## Essai réel du modèle sur Mac

Avec un brouillon fictif, le service Apple a renvoyé une erreur dans l’environnement restreint, puis produit une réponse sur le Mac hors de cet environnement. Une proposition perdait la crainte exprimée. Une vérification ciblée sur l’exemple du brief permet de revenir aux règles locales. Elle ne garantit pas la fidélité de toutes les générations. Aucun essai de modèle sur iPhone à ce stade.

## Compilation distante

Dans GitHub Actions, sélectionner iOS puis Run workflow. Le Mac hébergé exécute les contrôles Swift, compile pour iPhone et vérifie que le binaire du clavier est intégré. L’archive non signée est disponible trois jours si la compilation réussit. L’installation sur iPhone exige une signature Apple. Ce workflow ne publie rien sur TestFlight.

## Découvrir Nuance

L’accueil propose trois exemples fictifs rédigés à l’avance. Balayer ou utiliser les flèches, toucher une proposition puis Annuler. « Activer le clavier » ouvre le guide. « Terminé » mémorise uniquement la fin du guide et affiche « Essayer Nuance ». Le guide reste accessible. Ce choix ne vérifie pas l’activation iOS.

Dans l’essai privé, ouvre **Contexte** pour choisir la relation et l’intention et vérifier un extrait facultatif. **Appliquer le contexte** confirme les choix sans modifier le brouillon. **Annuler** restaure les repères et l’extrait précédents. La relecture est indisponible tant que l’aperçu est ouvert. Pour retrouver les deux repères plus tard, active la mémorisation avant de confirmer. Ils restent à réactiver manuellement. Aucun extrait ne fait partie de ces préférences.

L’extrait sert à une seule relecture. La session de contexte expire après deux minutes d’inactivité ou dix minutes au total. Le brouillon reste alors dans l’essai. Vider le champ efface aussi le contexte en cours. L’app essaie de repérer une réécriture importante mais ne peut pas déduire un changement de sujet. Utilise **Effacer la session** avant un nouvel échange. Après un remplacement, **Annuler le remplacement** rétablit le brouillon si le texte est inchangé et l’annulation encore disponible. Quitter l’essai ou passer en arrière-plan efface le brouillon, l’annulation et le contexte temporaire.

Les deux extensions partagent le code UIKit. La variante QWERTY utilise la condition de compilation QWERTY et demande un profil App Store distinct pour fr.jeannesauron.nuance.qwerty (secret GitHub QWERTY_PROFILE). La présentation des deux choix dans Réglages et le clavier QWERTY restent à valider sur iOS.

### Qualité des conseils en cours de validation

Le moteur local croise certains indices, dont une hésitation après un détail intime, et distingue une invitation à parler d’une répétition dans les messages importés. L’IA locale doit proposer une action et justifier les alertes par un extrait du brouillon. Des contrôles rejettent certaines reformulations qui modifient une négation, une question, un chiffre ou une émotion explicite. Ces contrôles sont heuristiques et ne garantissent pas la fidélité du texte. Vérifier chaque proposition avant tout remplacement.

Repères du clavier en cours de validation : bleu pour Nuance, violet pour Intimité, jaune pour Réserve, orange pour À clarifier, rouge pour Pause. Ces couleurs indiquent un sujet de relecture, sans note psychologique. Le bouton bleu Nuance reste disponible à tout moment. La touche ↵ demande un saut de ligne.

### Gestes et aides à la frappe (à valider sur appareil)

La reprise de frappe interrompt la répétition d’Effacer. Une touche suivante valide l’accent en cours et un ancien geste ne doit plus annuler le nouveau. Les [essais de frappe](TESTS.md) distinguent les actions simulées du délai sur iPhone.

- Le clavier permet de modifier le bloc de contexte sans écrire dans le brouillon.
- Maintenir une lettre compatible puis glisser vers une variante. Maintenir espace puis glisser horizontalement pour déplacer le curseur.
- Le correcteur UIKit propose jusqu’à trois mots (détection français/anglais indépendante de la disposition, choix manuel dans ⚙). Sans sélection, seules les propositions qui complètent le préfixe par ajout sont affichées. Pour modifier ce qui est déjà écrit, sélectionner explicitement le mot puis toucher la correction. Aucun remplacement automatique des frappes. Les alertes ont priorité.
- Un retour haptique léger est demandé à l’apparition de Pause, au maximum une fois toutes les huit secondes. Son fonctionnement dans une extension reste à confirmer.
- Une version courte est proposée sur demande quand une formulation plus concise est identifiée. Vérifier le sens avant tout remplacement.

### Contexte et reprise manuelle

Dans la bulle, choisir éventuellement une relation et une intention. Mémoriser enregistre uniquement ces deux choix dans les préférences locales du composant actif. L’app, AZERTY et QWERTY sont séparés. Reprendre est manuel, sans identification de la conversation. Oublier retire les choix mémorisés. Effacer vide seulement la session. Un changement de fil peut ne pas être signalé par iOS, donc fermer le panneau avant de changer de fil.

Le contexte accepte 2 000 caractères. Les règles peuvent exploiter un échange confirmé si chaque ligne commence par « Moi · » ou « Message reçu · », dans la limite de trois messages par auteur et 1 000 caractères par message. Sinon, le texte reste une note libre pour l’IA locale. Aucune ligne ancienne n’est écartée pour tenir dans ce quota.

Dans l’essai, choisis une capture dans Photos si besoin. Vision lit le texte sur l’iPhone. Vérifie les noms, les auteurs et l’ordre avant de confirmer. Une modification de l’aperçu ou du brouillon invalide une lecture d’image en cours. Pour transférer l’extrait avant la relecture, touche **Copier le contexte pour le clavier**, puis **Coller** dans le contexte du clavier. Cette copie indépendante reste dans le presse-papiers local pendant deux minutes maximum, même si tu fermes l’essai. La capture originale reste dans Photos.

### Réglages, sécurité et évaluation

- Les options ⚙ de chaque clavier permettent de choisir la langue du correcteur, de couper les vibrations et les aperçus, de vérifier les autorisations et la disponibilité de l’IA, et d’oublier les choix du clavier. L’app a ses propres préférences. L’expiration facultative empêche la reprise après 24 heures et supprime la paire au prochain accès. Aucun texte de conversation dans les préférences.
- Double appui sur Majuscule, maintien d’Effacer, espace double en fin de texte et ponctuation française sont à vérifier sur matériel. Le raccourci point ne vise que l’espace immédiatement ajouté par le clavier avec le même document et un contexte identique. Le proxy ne fournit pas de transaction atomique.
- Une phrase courte sélectionnée peut recevoir une suggestion orthographique multiterme, uniquement sur validation. Le modèle local est limité à une génération à la fois par processus. La détection d’instructions suspectes et le filtrage des citations privées restent heuristiques.
- La capture est lue localement, avec regroupement approximatif, filtrage des bords et masquage de certains numéros, liens et courriels. Vérifier les noms, les auteurs et les extraits restants. L’utilisateur choisit seul de copier les messages validés vers le presse-papiers système local.
- Voir Docs/TESTS.md et Evaluation/Scenarios.txt pour la campagne de 200 conversations fictives. Les performances et le trafic réel sur iPhone restent à mesurer. Voir Evaluation/Resultats-13.md.

## Mesures P0

Une détection automatique Apple dispose de 1,5 s après son lancement. Toute réponse plus tardive est ignorée. La relecture détaillée limite l’attente à 2,5 s depuis la demande, calcul local compris. Une réponse tardive du modèle est écartée. Ces limites ne garantissent pas la vitesse du modèle. La comparaison du préchargement est réservée au banc d’essai Mac, sans utilisation en production.

```sh
swiftc -O -D DETECTION_BENCH Core/*.swift Scripts/DetectionLatency.swift -o /tmp/nuance-detection
/tmp/nuance-detection
```

## Atelier 03 · Cible produit

Le [registre des décisions](Product/VISION.md) relie les six ateliers. La [matrice contextuelle](Product/CONTEXT_MATRIX.md), les [règles de confidentialité](Security/CONTEXT_PRIVACY.md) et le [protocole d’évaluation](AI/CONTEXT_EVALUATION.md) décrivent la cible. Cette consolidation documentaire conserve le délai actuel de deux minutes du clavier. La session adaptative, la fenêtre étendue, les nouveaux contrôles de sécurité et les analyses contextuelles avancées restent à développer. Aucun service distant activé.

Contrôles documentaires depuis la racine avec `swift Scripts/CheckAtelier02.swift` et `swift Scripts/CheckAtelier03.swift`. Ils vérifient les spécifications et la couverture des exemples. La qualité des prédictions doit être testée séparément.

## Atelier 04 · Cible rédactionnelle

[Décisions R01–R12](Product/REWRITING.md) · [Matrice D01–D16](Product/REWRITE_MATRIX.md) · [Protocole](AI/REWRITE_EVALUATION.md). Une proposition fidèle si elle apporte une amélioration, silence si le texte convient, remplacement uniquement sur sélection explicite vérifiée. Le classement, l’anticipation conditionnelle et l’annulation temporaire restent à développer et à mesurer. Aucun changement de l’app ou du clavier dans cet atelier.

Après les deux contrôles précédents, lancer `swift Scripts/CheckAtelier04.swift`. Le script vérifie les références, les exemples et le calcul illustratif, sans exécuter de modèle.

## Atelier 05 · Architecture cible

[Décisions techniques](Architecture/SYSTEM_ARCHITECTURE.md) · [Mesures et critères](AI/MODEL_EVALUATION.md). La V1 reste locale. La bibliothèque, le classificateur spécialisé et les budgets proposés restent à évaluer. Aucun changement du clavier installé. Exécuter `swift Scripts/CheckAtelier05.swift` depuis la racine pour contrôler les références et les permissions des deux extensions.

## Atelier 06 · Performance et réactivité

[Architecture P01–P12](Performance/PERFORMANCE_ARCHITECTURE.md) · [Nuance Lab et résultats exploratoires](Performance/NUANCE_LAB.md). Lancer `Scripts/atelier06.sh` pour les contrôles hors ligne, la simulation des pauses et le classificateur expérimental. Les budgets restent à vérifier sur iPhone. Ces outils ne modifient ni la frappe ni la relecture dans le clavier livré.

[Plan de développement iOS et conditions de validation par PR](Architecture/PLAN_IOS.md)

## Développer par lots

[État et dépendances](PROJECT_STATE.md) · [Tests et critères de fusion](TEST_STRATEGY.md)

Lancer `Scripts/validate.sh quick` pendant le développement, `Scripts/validate.sh rules` pour un échantillon de 30 cas et `Scripts/validate.sh full` pour la campagne hors ligne complète. Garder la PR en brouillon jusqu’à la fin du lot pour regrouper les tests iOS.

Les contrats de brouillon, de contexte et de conseil se compilent séparément du moteur. Voir [la carte du code Swift](Architecture/SYSTEM_ARCHITECTURE.md).
