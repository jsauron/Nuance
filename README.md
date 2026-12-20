# Aura · POC privé de Jeanne

Projet natif iOS 26+, hôte SwiftUI et clavier UIKit. Projet Xcode généré avec XcodeGen 2.49.1. Le Mac de préparation dispose de Swift 6.3.3 et des Command Line Tools. Le moteur et l’hôte compilent avec le SDK macOS. Les 34 contrôles de Scripts/check.sh passent sur Mac. Le SDK iOS est absent lors de la préparation. Compilation UIKit, signature, XCTest, exécution du modèle dans l’extension et essais iPhone restent à valider.

## Installation

1. Installer Xcode avec le SDK iOS 26 ou ultérieur et terminer son premier lancement. Exécuter ./Scripts/build-ios.sh pour compiler sans signature. Pour ajouter XCTest, définir SIMULATOR_ID avec l’UUID d’un simulateur iOS 26 installé.
2. Ouvrir Aura.xcodeproj. Pour Aura et AuraKeyboard, choisir la même équipe dans Signing & Capabilities. Les identifiants proposés sont fr.jeannesauron.auraprivee et son suffixe .keyboard. Adapter les deux si indisponibles. Le projet est déjà généré. Après modification des sources ajoutées ou des cibles dans project.yml, xcodegen generate recrée le projet et peut écraser les réglages locaux de signature.
3. Brancher l’iPhone déverrouillé, accepter la confiance et activer le mode développeur si demandé. Choisir le schéma Aura puis l’iPhone et lancer Run.
4. Sur l’iPhone, ouvrir Réglages › Général › Clavier › Claviers › Ajouter un clavier › Aura. Tester sans accès complet dans Notes, puis Messages et WhatsApp avec des exemples fictifs. Suivre Docs/TESTS.md.

## Utilisation

- Écrire puis sélectionner le passage avant de toucher Aura. Sans sélection, iOS peut ne fournir qu’un fragment autour du curseur. Le clavier n’accède pas aux bulles des conversations. Au-delà de 2 000 caractères, sélectionner un extrait.
- Pendant la frappe, seul un indice lexical local est calculé. Aura lance à la demande une session Apple Foundation Models sans mémoire. Les règles locales sont indiquées en cas d’indisponibilité ou de résultat invalide. Elles utilisent quelques formulations prédéfinies et ne comprennent pas toutes les nuances. Relire toute suggestion.
- Contexte facultatif après rédaction et sélection. Copier un bloc préparé avec une ligne par message, dans l’ordre chronologique, puis toucher Contexte › Bloc. Pour un seul message, toucher Moi ou Autre. Le collage peut nécessiter l’accès complet. En cas de refus, le formulaire de l’app fonctionne indépendamment du clavier et ne lui transfère rien.

    Autre: Tu peux m’expliquer ce qui s’est passé ?
    Moi: Oui, je reprends les faits.

- Vérifier l’aperçu avant Aura. Seuls les trois derniers messages par personne sont retenus, avec 1 000 caractères maximum par message. Les lignes non reconnues ou trop longues sont ignorées. Bloc remplace l’import précédent. Le contexte du clavier sert une seule fois. Clavier, Effacer, changement de champ ou de sélection signalé et fermeture l’effacent. iOS peut réutiliser un champ sans signaler un changement de discussion. Toujours annuler l’import avant de changer de fil. L’app efface son formulaire en arrière-plan.
- Seul le bouton de remplacement agit sur la sélection. Il exige une sélection et ses deux contextes de saisie disponibles, inchangés octet par octet, dans le même document. Les retours à la ligne dans la proposition désactivent l’action. Le proxy ne garantit ni la position absolue ni une opération atomique. Vérifier les cas ambigus sur appareil. Aucun envoi automatique.
- Aucun stockage de messages, journal de frappe, appel réseau applicatif ou lecture automatique du presse-papiers dans le code Aura. Le presse-papiers système reste sous le contrôle d’iOS.

## Essai réel du modèle sur Mac

Avec un brouillon fictif, le service Apple a renvoyé une erreur dans l’environnement restreint, puis produit une réponse sur le Mac hors de cet environnement. Une proposition perdait la crainte exprimée. Une vérification ciblée sur l’exemple du brief permet de revenir aux règles locales. Elle ne garantit pas la fidélité de toutes les générations. Aucun essai de modèle sur iPhone à ce stade.

## Compilation distante

Après activation de Scripts/ios.yml dans .github/workflows, dans GitHub Actions, sélectionner iOS puis Run workflow. Le Mac hébergé exécute les contrôles Swift, compile pour iPhone et vérifie que le binaire du clavier est intégré. L’archive non signée est disponible trois jours si la compilation réussit. L’installation sur iPhone exige une signature Apple. Ce workflow ne publie rien sur TestFlight.
