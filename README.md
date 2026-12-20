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

Projet natif iOS 26+, hôte SwiftUI et clavier UIKit. Projet Xcode généré avec XcodeGen 2.49.1. Le Mac de préparation dispose de Swift 6.3.3 et des Command Line Tools. Le moteur et l’hôte compilent avec le SDK macOS. Les 44 contrôles de Scripts/check.sh passent sur Mac. La compilation iOS se fait sur GitHub Actions. La signature a été validée avec le build 3 sur TestFlight interne. XCTest, exécution du modèle dans l’extension et essais iPhone restent à valider.

## Installation

1. Installer Xcode avec le SDK iOS 26 ou ultérieur et terminer son premier lancement. Exécuter ./Scripts/build-ios.sh pour compiler sans signature. Pour ajouter XCTest, définir SIMULATOR_ID avec l’UUID d’un simulateur iOS 26 installé.
2. Ouvrir Nuance.xcodeproj. Pour Nuance et NuanceKeyboard, choisir la même équipe dans Signing & Capabilities. Les identifiants proposés sont fr.jeannesauron.nuance et son suffixe .keyboard. Adapter les deux si indisponibles. Le projet est déjà généré. Après modification des sources ajoutées ou des cibles dans project.yml, xcodegen generate recrée le projet et peut écraser les réglages locaux de signature.
3. Brancher l’iPhone déverrouillé, accepter la confiance et activer le mode développeur si demandé. Choisir le schéma Nuance puis l’iPhone et lancer Run.
4. Sur l’iPhone, ouvrir Réglages › Général › Clavier › Claviers › Ajouter un clavier › Nuance. Dans Notes, maintenir 🌐 et choisir Nuance. Vérifier que les boutons Nuance, Contexte et Clavier apparaissent. Tester « Tu m’en veux ? » sans accès complet dans Notes, puis Messages et WhatsApp avec des exemples fictifs. Suivre Docs/TESTS.md.

## Utilisation

Le clavier utilise des touches en relief dessinées avec UIKit et une carte en verre dépoli. Le bouton bleu Nuance lance la relecture. En cas de signal, son halo pulse deux fois sauf si Réduire les animations est activé. Le clavier suit l’apparence iOS et utilise la hauteur fournie par le système. La ponctuation est sous 123 et les accents sous 123 puis éè.

- Écrire puis sélectionner le passage avant de toucher Nuance. Sans sélection, iOS peut ne fournir qu’un fragment autour du curseur. Le clavier n’accède pas aux bulles des conversations. Au-delà de 2 000 caractères, sélectionner un extrait.
- Pendant la frappe, seul un indice lexical local est calculé. Nuance lance à la demande une session Apple Foundation Models sans mémoire. Les règles locales sont indiquées en cas d’indisponibilité ou de résultat invalide. Elles utilisent quelques formulations prédéfinies et ne comprennent pas toutes les nuances. Relire toute suggestion.
- Contexte facultatif après rédaction et sélection. Copier un bloc préparé avec une ligne par message, dans l’ordre chronologique, puis toucher Contexte › Bloc. Pour un seul message, toucher Moi ou Autre. Le collage peut nécessiter l’accès complet. En cas de refus, le formulaire de l’app fonctionne indépendamment du clavier et ne lui transfère rien.

    Autre: Tu peux m’expliquer ce qui s’est passé ?
    Moi: Oui, je reprends les faits.

- Vérifier l’aperçu avant Nuance. Seuls les trois derniers messages par personne sont retenus, avec 1 000 caractères maximum par message. Les lignes non reconnues ou trop longues sont ignorées. Bloc remplace l’import précédent. Le contexte du clavier sert une seule fois. Clavier, Effacer, changement de champ ou de sélection signalé et fermeture l’effacent. iOS peut réutiliser un champ sans signaler un changement de discussion. Toujours annuler l’import avant de changer de fil. L’app efface son formulaire en arrière-plan.
- Seul le bouton de remplacement agit sur la sélection. Il exige une sélection et ses deux contextes de saisie disponibles, inchangés octet par octet, dans le même document. Les retours à la ligne dans la proposition désactivent l’action. Le proxy ne garantit ni la position absolue ni une opération atomique. Vérifier les cas ambigus sur appareil. Aucun envoi automatique.
- Aucun stockage de messages, journal de frappe, appel réseau applicatif ou lecture automatique du presse-papiers dans le code Nuance. Le presse-papiers système reste sous le contrôle d’iOS.

## Essai réel du modèle sur Mac

Avec un brouillon fictif, le service Apple a renvoyé une erreur dans l’environnement restreint, puis produit une réponse sur le Mac hors de cet environnement. Une proposition perdait la crainte exprimée. Une vérification ciblée sur l’exemple du brief permet de revenir aux règles locales. Elle ne garantit pas la fidélité de toutes les générations. Aucun essai de modèle sur iPhone à ce stade.

## Compilation distante

Dans GitHub Actions, sélectionner iOS puis Run workflow. Le Mac hébergé exécute les contrôles Swift, compile pour iPhone et vérifie que le binaire du clavier est intégré. L’archive non signée est disponible trois jours si la compilation réussit. L’installation sur iPhone exige une signature Apple. Ce workflow ne publie rien sur TestFlight.

## Découvrir Nuance

L’accueil propose quatre exemples fictifs interactifs avec les règles locales. Les touches de lettres y sont illustratives. Pour écrire avec le vrai clavier, choisir « Essayer le clavier ». Le guide « Installer le clavier » ouvre les réglages de l’app via le raccourci public iOS et indique aussi le parcours manuel complet. L’illustration ne détecte pas l’état du clavier.
