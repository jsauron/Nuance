# Nuance

**The Emotionally Intelligent Keyboard**

*Say what you mean. Mean what you say.*

**Be honest. Keep some mystery.**

## Tu peux être honnête sans tout dévoiler.

Parfois, en voulant être comprise, tu en dis plus sur toi que tu ne l’aurais voulu. À qui tu ouvres ton intimité, jusqu’où et à quel moment, c’est toi qui le décides.

« Ça m’a blessée » peut suffire. Si tu as envie de raconter pourquoi, il y a aussi de la place pour ça.

Nuance est un clavier iPhone qui t’aide à relire tes messages à tête reposée. Une phrase écrite sous le coup de l’émotion, une excuse de trop, une limite difficile à poser ? Touche **Nuance** pour repérer le passage qui mérite ton attention et comprendre pourquoi. Le clavier peut te proposer une formulation plus claire, te suggérer d’attendre ou te conseiller de garder tes mots.

Tu choisis les extraits de conversation qui éclairent ton brouillon. L’analyse se fait sur l’iPhone, sans compte ni historique enregistré par Nuance. Le clavier ne lit pas les échanges de ta messagerie et n’envoie rien à ta place.

## État du prototype

Projet natif iOS 26+, hôte SwiftUI et deux claviers UIKit. Build 13 distribué en TestFlight interne. Les 17 tests unitaires iOS et le test de saisie sur simulateur sont passés. La révision suivante conserve la grille pour dimensionner le panneau et affiche une première lecture locale pendant la génération. Le Mac de préparation utilise les Command Line Tools. Xcode complet est nécessaire pour les essais iOS, localement ou via GitHub Actions.

## Vérifier l’IA dans la nouvelle version

Dans le clavier, choisir Réglages → Tester l’IA du clavier. Le test demande au modèle une réponse fictive, sans utiliser le brouillon. « IA Apple · Génération confirmée » confirme une génération dans cette extension à cet instant. Comparer au test de l’app dans Confidentialité en cas d’échec. Le statut de l’app ne suffit pas à confirmer le fonctionnement du clavier. Une réponse trop lente ou insuffisamment fidèle peut être écartée même après un test positif. La source affichée distingue aussi les variantes locales des variantes générées.

## Installation

1. Installer Xcode avec le SDK iOS 26 ou ultérieur et terminer son premier lancement. Exécuter ./Scripts/build-ios.sh pour compiler sans signature. Pour ajouter XCTest, définir SIMULATOR_ID avec l’UUID d’un simulateur iOS 26 installé.
2. Ouvrir Nuance.xcodeproj. Pour Nuance, NuanceKeyboard et NuanceQwerty, choisir la même équipe dans Signing & Capabilities. Les identifiants proposés sont fr.jeannesauron.nuance et les suffixes .keyboard et .qwerty. Adapter les identifiants si indisponibles. Le projet est déjà généré. Après modification des sources ajoutées ou des cibles dans project.yml, xcodegen generate recrée le projet et peut écraser les réglages locaux de signature.
3. Brancher l’iPhone déverrouillé, accepter la confiance et activer le mode développeur si demandé. Choisir le schéma Nuance puis l’iPhone et lancer Run.
4. Sur l’iPhone, ouvrir Réglages › Général › Clavier › Claviers › Ajouter un clavier › Nuance. Choisir AZERTY, QWERTY ou les deux selon les options proposées par iOS. Dans Notes, maintenir 🌐 et choisir Nuance. Vérifier le bouton Nuance, la bulle Contexte et l’icône clavier. Après une pause de frappe de 160 ms, une règle locale peut afficher une question et un repère coloré avec son libellé. Seul un appui lance l’analyse détaillée. Les règles ne comprennent pas toutes les formulations. Tester « Tu m’en veux ? » sans accès complet dans Notes, puis Messages et WhatsApp avec des exemples fictifs. Suivre Docs/TESTS.md.

## Utilisation

Le clavier utilise des touches en relief dessinées avec UIKit et une carte en verre dépoli. Le bouton bleu Nuance lance la relecture. En cas de signal, son halo pulse deux fois sauf si Réduire les animations est activé. Le clavier suit l’apparence iOS et utilise la hauteur fournie par le système. Sous 123, « ? » est au milieu de la troisième rangée, entre la virgule et le point d’exclamation. Les symboles sont sous 123 puis #+= et les accents sous 123 puis #+= puis éè.

- Écrire puis sélectionner le passage avant de toucher Nuance. Sans sélection, iOS peut ne fournir qu’un fragment autour du curseur. Le clavier n’accède pas aux bulles des conversations. Au-delà de 2 000 caractères, sélectionner un extrait.
- Après 160 ms de pause, le clavier affiche l’indice des règles locales. Après 1,1 s, il tente une classification automatique avec Apple Foundation Models sur l’appareil (5 mots minimum, 24 à 2 000 caractères, hors sélection). Une alerte IA doit être étayée par un extrait retrouvé dans le texte. Dans le build 13, une décision sans alerte peut retirer l’indice initial. Le correctif suivant réserve l’IA automatique aux textes sans signal local ni limite reconnue, avec plusieurs propositions ou au moins dix mots. La source affichée distingue « IA Apple » et « Règles locales ». Un changement de texte, de champ, de sélection ou de vue invalide la réponse. L’analyse détaillée avec contexte et reformulation reste sur demande. La classification automatique n’utilise ni contexte importé ni presse-papiers. Disponibilité et latence dans l’extension à vérifier sur iPhone. Les règles locales sont indiquées en cas d’indisponibilité ou de résultat invalide. Elles utilisent quelques formulations prédéfinies et ne comprennent pas toutes les nuances. Relire toute suggestion.
- Contexte facultatif après rédaction et sélection. Copier un bloc préparé avec une ligne par message, dans l’ordre chronologique, puis toucher la bulle › Échange. Pour un seul message sans préfixe, toucher l’icône de collage Reçu ou Envoyé. Les deux extensions ne demandent pas l’accès complet. Utiliser + Reçu ou + Envoyé si le contrôle de collage est indisponible. En cas de refus, le formulaire de l’app fonctionne indépendamment du clavier et ne lui transfère rien automatiquement.

    Autre: Tu peux m’expliquer ce qui s’est passé ?
    Moi: Oui, je reprends les faits.

- Vérifier l’aperçu avant Nuance. Seuls les trois derniers messages par personne sont retenus, avec 1 000 caractères maximum par message. Les lignes non reconnues ou trop longues sont ignorées. Échange remplace l’import précédent si au moins une ligne est valide. Le contexte du clavier sert une seule fois. Clavier, Effacer, changement de document et fermeture l’effacent. Écrire avec ce contexte permet de rédiger pendant deux minutes. La bulle pleine indique une session à confirmer. Un changement imprévu du texte ou de la sélection peut interrompre la session. iOS peut réutiliser un champ sans signaler un changement de discussion. Toujours annuler l’import avant de changer de fil. L’app efface son formulaire en arrière-plan.
- Seul le bouton de remplacement agit sur la sélection. Il exige une sélection et ses deux contextes de saisie disponibles, inchangés octet par octet, dans le même document. Les retours à la ligne dans la proposition désactivent l’action. Le proxy ne garantit ni la position absolue ni une opération atomique. Vérifier les cas ambigus sur appareil. Aucun envoi automatique.
- Aucun stockage de messages, journal de frappe, appel réseau applicatif ou lecture automatique du presse-papiers dans le code Nuance. Le presse-papiers système reste sous le contrôle d’iOS.

## Essai réel du modèle sur Mac

Avec un brouillon fictif, le service Apple a renvoyé une erreur dans l’environnement restreint, puis produit une réponse sur le Mac hors de cet environnement. Une proposition perdait la crainte exprimée. Une vérification ciblée sur l’exemple du brief permet de revenir aux règles locales. Elle ne garantit pas la fidélité de toutes les générations. Aucun essai de modèle sur iPhone à ce stade.

## Compilation distante

Dans GitHub Actions, sélectionner iOS puis Run workflow. Le Mac hébergé exécute les contrôles Swift, compile pour iPhone et vérifie que le binaire du clavier est intégré. L’archive non signée est disponible trois jours si la compilation réussit. L’installation sur iPhone exige une signature Apple. Ce workflow ne publie rien sur TestFlight.

## Découvrir Nuance

L’accueil propose cinq exemples fictifs interactifs avec les règles locales. Les touches de lettres y sont illustratives. Pour écrire avec le vrai clavier, choisir « Essayer le clavier ». Le guide « Installer le clavier » ouvre les réglages de l’app via le raccourci public iOS et indique aussi le parcours manuel complet. L’illustration ne détecte pas l’état du clavier.

Les deux extensions partagent le code UIKit. La variante QWERTY utilise la condition de compilation QWERTY et demande un profil App Store distinct pour fr.jeannesauron.nuance.qwerty (secret GitHub QWERTY_PROFILE). La présentation des deux choix dans Réglages et le clavier QWERTY restent à valider sur iOS.

### Qualité des conseils en cours de validation

Le moteur local croise certains indices, dont une hésitation après un détail intime, et distingue une invitation à parler d’une répétition dans les messages importés. L’IA locale doit proposer une action et justifier les alertes par un extrait du brouillon. Des contrôles rejettent certaines reformulations qui modifient une négation, une question, un chiffre ou une émotion explicite. Ces contrôles sont heuristiques et ne garantissent pas la fidélité du texte. Vérifier chaque proposition avant tout remplacement.

Repères du clavier en cours de validation : bleu pour Nuance, violet pour Intimité, jaune pour Réserve, orange pour À clarifier, rouge pour Pause. Ces couleurs indiquent un sujet de relecture, sans note psychologique. Le bouton bleu Nuance reste disponible à tout moment. La touche ↵ demande un saut de ligne.

### Gestes et aides à la frappe (à valider sur appareil)

- La bulle ouvre les contrôles de collage natifs iOS. Modifier une bulle ou la situation utilise un éditeur privé. Valider termine la modification et Clavier l’annule. Vérifier les auteurs avant de lancer Nuance.
- Maintenir une lettre compatible puis glisser vers une variante. Maintenir espace puis glisser horizontalement pour déplacer le curseur.
- Le correcteur UIKit propose jusqu’à trois mots (détection français/anglais indépendante de la disposition, choix manuel dans ⚙). Un toucher peut ajouter la fin d’un mot. Pour modifier ce qui est déjà écrit, sélectionner explicitement le mot puis toucher la correction. Aucun remplacement automatique des frappes. Les alertes ont priorité.
- Un retour haptique léger est demandé à l’apparition de Pause, au maximum une fois toutes les huit secondes. Son fonctionnement dans une extension reste à confirmer.
- Une version courte est proposée sur demande quand une formulation plus concise est identifiée. Vérifier le sens avant tout remplacement.

### Contexte et reprise manuelle

Dans la bulle, choisir éventuellement une relation et une intention. Mémoriser enregistre uniquement ces deux choix dans les préférences locales du composant actif. L’app, AZERTY et QWERTY sont séparés. Reprendre est manuel, sans identification de la conversation. Oublier retire les choix mémorisés. Effacer vide seulement la session. Un changement de fil peut ne pas être signalé par iOS, donc fermer le panneau avant de changer de fil.

Le clavier accepte une situation collée, l’app une phrase libre (400 caractères). Seule l’IA locale interprète cette note. Les règles tiennent compte de certains choix et d’indices observables dans les messages importés. Dans la bulle, toucher Moi ou Autre corrige l’auteur et la croix retire un extrait.

Essai privé propose une capture via le sélecteur système et une lecture locale Vision. Aucune ligne n’est retenue par défaut. Corriger le texte et vérifier l’ordre et les auteurs. La copie facultative pour le clavier utilise le presse-papiers local pendant deux minutes au maximum. La capture originale reste dans Photos. Aucun essai iOS de ce parcours à ce stade.

### Réglages, sécurité et évaluation

- Les options ⚙ de chaque clavier permettent de choisir la langue du correcteur, de couper les vibrations et les aperçus, de vérifier les autorisations et la disponibilité de l’IA, et d’oublier les choix du clavier. L’app a ses propres préférences. L’expiration facultative empêche la reprise après 24 heures et supprime la paire au prochain accès. Aucun texte de conversation dans les préférences.
- Double appui sur Majuscule, maintien d’Effacer, espace double en fin de texte et ponctuation française sont à vérifier sur matériel. Le raccourci point ne vise que l’espace immédiatement ajouté par le clavier avec le même document et un contexte identique. Le proxy ne fournit pas de transaction atomique.
- Une phrase courte sélectionnée peut recevoir une suggestion orthographique multiterme, uniquement sur validation. Le modèle local est limité à une génération à la fois par processus. La détection d’instructions suspectes et le filtrage des citations privées restent heuristiques.
- La capture est lue localement, avec regroupement approximatif, filtrage des bords et masquage de certains numéros, liens et courriels. Vérifier les noms, les auteurs et les extraits restants. L’utilisateur choisit seul de copier les messages validés vers le presse-papiers système local.
- Voir Docs/TESTS.md et Evaluation/Scenarios.txt pour la campagne de 200 conversations fictives. Les performances et le trafic réel sur iPhone restent à mesurer. Voir Evaluation/Resultats-13.md.
