# Nuance · IA embarquée et méthode de développement

[Retour au README](../README.md) · [Installation](GUIDE.md#installation) · [Captures du simulateur](GUIDE.md#captures-du-simulateur)

## Architecture IA · Deux moments de décision

**Pendant la frappe**, le clavier cherche un indice utile sans attendre une génération. **Quand tu demandes une relecture**, il peut aller plus loin et tenir compte du contexte que tu as confirmé. Les deux parcours fonctionnent hors ligne. L’intégration d’Apple Foundation Models reste expérimentale dans l’extension.

```mermaid
flowchart TD
    A["UITextDocumentProxy · texte accessible"] --> B["DraftSnapshot · état du brouillon"]
    subgraph auto["Pendant la frappe"]
        B --> C["Après 85 ms de pause · règles Swift"]
        C -->|Signal local| D["Indice dans le bandeau"]
        C -->|Aucun signal| E{"Éligible après 550 ms ?"}
        E -->|Oui, modèle disponible| F["Foundation Models · catégorie et extrait"]
        F -->|Alerte vérifiée, texte inchangé| D
    end
    subgraph manual["Relecture sur demande"]
        B --> G["NuanceEngine · première analyse locale"]
        H["Contexte facultatif confirmé"] --> G
        G -->|Réponse locale suffisante| I["Conseil local"]
        G -->|Si nécessaire et disponible| J["Foundation Models · génération structurée"]
        J --> K{"ReviewGuard · contrôles de fidélité"}
        K -->|Réponse écartée| I
        K -->|Éléments acceptés| L["Conseil ou variante validés"]
        L --> M["Carte de relecture avec source"]
        I --> M
    end
    M -->|Action explicite| N{"Sélection intacte et vérifiable ?"}
    N -->|Oui| O["Remplacer la sélection"]
    N -->|Non| P["Conserver le brouillon"]
```

Les **85 ms et 550 ms** sont des seuils de déclenchement après la dernière frappe. La latence réelle inclut aussi le calcul et l’affichage. Une nouvelle saisie invalide l’analyse précédente. Si le modèle est indisponible ou trop lent, la relecture conserve la réponse locale.

## Méthodes IA embarquées

| Méthode | Application dans Nuance |
| --- | --- |
| Routage hybride | Les règles Swift traitent les cas connus. La classification automatique par le modèle est réservée à certains brouillons sans signal local. |
| Conception des instructions | Deux consignes distinctes guident la détection et la relecture. Le brouillon et les extraits sont encodés en JSON comme données à examiner. |
| Gestion du contexte | Seule la relecture sur demande peut intégrer la relation, l’intention et les extraits fournis. Le signal automatique utilise le brouillon seul. |
| Génération structurée | `GenerationSchema` impose les champs attendus. La détection renvoie une catégorie et un extrait. La relecture produit un signal, un conseil et une proposition éventuellement vide. |
| Décodage glouton | Le modèle choisit le jeton le plus probable à chaque étape. Les plafonds sont de 80 jetons pour la classification et de 145 pour la relecture. |
| Vérification des extraits | Pour afficher une alerte du modèle, le clavier vérifie que le passage cité figure dans le brouillon. |
| Contrôles de fidélité | Le moteur évalue séparément le conseil et la reformulation. Il peut écarter une phrase qui change une négation, un chiffre ou une émotion explicite, ou reprend un détail privé du contexte. |
| Abstention et repli | Nuance peut conseiller de garder ses mots, revenir aux règles ou associer un conseil Apple à une variante locale. La carte indique la provenance du résultat. |

Ces contrôles sont heuristiques. Une réponse peut respecter le format demandé et trahir le sens du texte. La décision finale reste à l’utilisateur.

[Orchestration et consignes](../Core/Analysis.swift) · [Éligibilité et extraits](../Core/SemanticCue.swift) · [Contrôles des réponses](../Core/ReviewGuard.swift) · [Délais configurés](../Core/Typing.swift)

## Architecture native iOS

L’application et les deux extensions partagent un moteur Swift. Cette séparation permet de tester la logique de relecture indépendamment de l’interface et de faire évoluer le modèle sans réécrire le clavier.

| Technologie | Rôle dans Nuance |
| --- | --- |
| SwiftUI | Accueil, guide d’activation et espace d’essai privé |
| UIKit et UITextDocumentProxy | Claviers AZERTY et QWERTY, gestes et accès limité au champ de saisie |
| Swift Concurrency | Analyse en dehors de la boucle de frappe et annulation des traitements obsolètes |
| Apple Foundation Models | Expérimentation de la classification et de la reformulation sur l’appareil |
| Vision | Reconnaissance locale du texte d’une capture fournie volontairement |
| XcodeGen, XCTest et XCUITest | Génération du projet, tests unitaires et parcours d’interface |
| GitHub Actions et TestFlight | Validation des changements et distribution interne |

## Développement assisté par IA

Codex intervient pendant le développement. Sur l’iPhone, la relecture repose sur le moteur local décrit plus haut.

Le travail commence par une décision produit concrète. Par exemple, comment raccourcir un message sans effacer la peur que la personne voulait exprimer ?

1. **Définir le comportement attendu.** Les ateliers produit décrivent les situations à détecter, les contre-exemples et les cas où le clavier devrait s’abstenir.
2. **Préparer l’évaluation.** Chaque lot précise les risques, le résultat attendu et les tests qui permettront de repérer une régression. Les exemples sont fictifs.
3. **Développer avec Codex.** L’IA assiste l’exploration des solutions, l’écriture du code Swift, la refactorisation et la préparation des tests. Les arbitrages produit et les critères d’acceptation restent humains.
4. **Vérifier chaque changement.** Une branche et une demande de fusion regroupent un lot cohérent. GitHub Actions exécute les contrôles hors ligne puis sélectionne les tests iOS selon les fichiers modifiés au passage en revue.
5. **Valider sur iPhone.** La recette sur appareil complète les tests de simulateur pour évaluer la fluidité de frappe, le changement de clavier et le comportement dans les messageries.

## Nuance Lab · Comment mesurer la qualité d’un conseil ?

Le moteur doit repérer les formulations à relire tout en laissant tranquilles les messages qui expriment clairement une intention. Nuance Lab mesure ces deux capacités séparément.

Un premier test illustre l’intérêt de cette méthode. Les règles locales passaient les **200 cas de référence**, mais elles ont manqué les **16 alertes attendues** sur de nouvelles formulations indirectes. Ce résultat concerne une version précise du détecteur local, sans modèle Apple. Il oriente le travail sur la généralisation à des formulations inédites.

Sur un jeu de développement distinct de **64 brouillons fictifs**, une expérience sur Mac a testé la proximité entre les représentations vectorielles des phrases (*embeddings*) et deux vecteurs moyens. Cette méthode a détecté les 32 alertes attendues, mais a aussi signalé 30 des 32 textes à préserver. Ce taux de fausses alertes a conduit à écarter cette méthode comme critère de décision unique. Elle reste limitée au laboratoire.

[Protocole des contrastes](AI/CONTRASTS_V1.md) · [Expériences sur Mac et limites des mesures](AI/L04_DIAGNOSTIC.md)

Les autres évaluations portent sur la fidélité du sens, l’influence du contexte, les fausses alertes et le délai de réponse. La vitesse du moteur est mesurée séparément de la latence ressentie pendant la frappe.

## Décisions techniques et validation

- [Architecture du système](Architecture/SYSTEM_ARCHITECTURE.md) et [protection du contexte](Security/CONTEXT_PRIVACY.md)
- [Protocole d’évaluation des modèles](AI/MODEL_EVALUATION.md) et [mesures de performance](Performance/NUANCE_LAB.md)
- [Stratégie de tests](TEST_STRATEGY.md) et [état du développement](PROJECT_STATE.md)
- [Vision produit](Product/VISION.md) et [feuille de route](ROADMAP.md)
