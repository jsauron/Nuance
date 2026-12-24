![Nuance — L’intelligence émotionnelle au bout des doigts](Docs/Images/hero.png)

![iOS 26+](https://img.shields.io/badge/iOS-26%2B-101827) ![Swift](https://img.shields.io/badge/Swift-SwiftUI_%2B_UIKit-c44219) ![IA locale](https://img.shields.io/badge/IA-sur_l%27appareil-004ab0) ![TestFlight interne](https://img.shields.io/badge/TestFlight-interne-086452)

# Nuance · Ce que tes mots révèlent de toi

Un message peut révéler ton enthousiasme, tes attentes ou l’importance que tu accordes à quelqu’un. Que veux-tu dire aujourd’hui, et que préfères-tu laisser découvrir avec le temps ?

Nuance est un **clavier natif pour iPhone** qui associe règles linguistiques et IA embarquée. Il repère certaines formulations à relire et t’aide à exprimer une envie, à poser une limite ou à préserver un détail personnel. Tu peux garder tes mots, reformuler ou attendre. Une confidence choisie peut mériter une phrase de plus.

**Cultiver sa réserve. Préserver son intimité. Affirmer sa personnalité. Conserver son aura.**

<p align="center">
  <img src="Docs/Images/nuance-amitie.gif" width="340" alt="Maquette animée. Une amie propose une soirée. Nuance aide à décliner sans se justifier et laisse la possibilité d’annuler le remplacement.">
</p>

*Maquette animée de l’atelier UX07 adaptée à un échange fictif. La suggestion est préécrite.* [Voir l’application sur simulateur iOS 26](Docs/GUIDE.md#captures-du-simulateur).

**Tout se passe sur l’iPhone.** Le clavier fonctionne hors ligne, sans compte ni historique de messages. Il ne lit pas ta conversation. Tu choisis les extraits à partager et tu gardes la main sur l’envoi.

## Ingénierie IA · Du brouillon à la décision

Le moteur Swift sépare deux tâches. Pendant la frappe, il décide si un passage mérite ton attention. À ta demande, il examine le contexte que tu as confirmé et peut proposer une reformulation.

```mermaid
flowchart TD
    A["UITextDocumentProxy · état du brouillon"] --> B["Frappe · règles Swift"]
    B -->|Signal local| C["Indice dans le clavier"]
    B -->|Éligible sans signal| D["Classification Apple si disponible"]
    D -->|Extrait vérifié et brouillon inchangé| C
    A --> E["Relecture sur demande · NuanceEngine"]
    F["Intention et contexte facultatifs"] --> E
    E -->|Réponse locale ou repli| G["Conseil local"]
    E -->|Si nécessaire et disponible| H["Génération structurée Apple"]
    H --> I{"Contrôles de fidélité"}
    I -->|Rejet| G
    I -->|Éléments acceptés| J["Carte de relecture et source"]
    G --> J
```

### Comment vérifier une alerte du modèle ?

Avec Apple Foundation Models, `GenerationSchema` contraint la réponse à une catégorie et un extrait. Le clavier vérifie ensuite que l’extrait figure dans le brouillon. Une citation inventée suffit à écarter l’alerte.

```swift
let response = try await session.respond(
    to: prompt, schema: schema,
    options: GenerationOptions(sampling: .greedy, maximumResponseTokens: 80)
).content
try Task.checkCancellation()
let category = try response.value(String.self, forProperty: "category")
let evidence = try response.value(String.self, forProperty: "evidence")
return SemanticCue.verified(category, evidence: evidence, draft: draft)
```

[Classification en Swift](Core/Analysis.swift) · [Validation des extraits](Core/SemanticCue.swift)

| Choix technique | Effet dans le clavier |
| --- | --- |
| **Routage hybride** | Les règles fournissent le premier indice. Seuls certains brouillons sans signal déclenchent la classification générative. |
| **Gestion du contexte** | Le moteur sépare les consignes des données encodées en JSON. L’intention, la relation et les extraits restent réservés à la relecture volontaire. |
| **Inférence asynchrone** | Swift Concurrency permet d’annuler les tâches à la reprise de la frappe. Une comparaison du brouillon écarte les réponses périmées. |
| **Fidélité et abstention** | Des contrôles heuristiques peuvent rejeter une négation inversée, un chiffre modifié ou une émotion effacée. Le remplacement exige une sélection vérifiable et ton accord. |

## Nuance Lab · Mesurer aussi les interventions inutiles

Le protocole distingue **200 cas de non-régression**, **32 formulations contrastées** et **64 brouillons de développement**. Il suit les omissions, les fausses alertes et la latence. Les essais sur les trigrammes et les représentations vectorielles restent au laboratoire.

**Prototype iOS 26+ · TestFlight interne.** SwiftUI, UIKit, Vision, XCTest et GitHub Actions. L’intégration de Foundation Models est expérimentale. Sa disponibilité dans le clavier reste à confirmer sur iPhone.

[Méthodes IA et développement avec Codex](Docs/INGENIERIE.md) · [Évaluations](Docs/AI/L04_DIAGNOSTIC.md) · [Installation](Docs/GUIDE.md#installation) · [Plan de développement](Docs/PROJECT_STATE.md)

Conception et développement par **Jeanne Sauron**.
