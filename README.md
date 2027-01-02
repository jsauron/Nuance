![Nuance — L’intelligence émotionnelle au bout des doigts](Docs/Images/hero.png)

# Nuance
### L’intelligence émotionnelle au cœur de la communication numérique.

`iOS 26+` `Swift` `On-Device AI` `Natural Language Processing` `Privacy by Design`

**Et si l’intelligence artificielle pouvait nous aider à mieux maîtriser ce que nous communiquons de nous-mêmes ?**

Chaque message révèle une part de nous.

Nos émotions, nos pensées, nos attentes, notre disponibilité et parfois même ce que nous aurions préféré laisser découvrir avec le temps.

Nuance est un clavier intelligent natif pour iPhone qui introduit une dimension émotionnelle et contextuelle dans l’assistance à la rédaction.

Grâce à une architecture d’IA hybride embarquée, Nuance analyse les formulations en cours de rédaction, identifie certains signaux linguistiques et accompagne l’utilisateur dans le choix de ce qu’il souhaite exprimer, préserver ou laisser deviner.

**Cultiver sa réserve. Préserver son intimité. Affirmer sa personnalité. Conserver son aura.**

Avec justesse, spontanéité et authenticité.

> **Bêta interne facultative** · [Configurer OpenAI sur iPhone](Docs/AI/CLE_IPHONE.md). Par défaut, chaque avis distant nécessite un aperçu et une confirmation. L’option « Analyse automatique OpenAI » autorise séparément les deux claviers à transmettre un brouillon après une pause de 0,5 à 0,85 seconde. Dans « OpenAI et confidentialité », tu peux suivre les appels et le budget local de 10 $ US par mois, réserves comprises. La commande OpenAI du bandeau permet de désactiver cette option.

## Une intelligence qui s’adapte à l’intention

| Dimension | Ce que Nuance aide à faire |
| --- | --- |
| **Intelligence émotionnelle** | Prendre du recul sur les formulations impulsives et les émotions exprimées dans l’instant. |
| **Réserve & aura** | Préserver une part de mystère et se dévoiler à son rythme. |
| **Intelligence contextuelle** | Tenir compte de la relation, des échanges volontairement partagés et de l’intention. |
| **Reformulation personnalisée** | Trouver les mots justes en préservant sa voix, ses émotions et ses limites. |
| **Confidentialité native** | Garder la frappe et les alertes sur l’iPhone. La bêta personnelle permet un second avis externe sur accord explicite. |

## Une IA conçue pour comprendre quand intervenir

Nuance explore une question d’intelligence artificielle appliquée. **Comment concevoir un système capable d’améliorer une communication humaine tout en respectant sa singularité ?**

Le projet associe traitement automatique du langage naturel, inférence locale, génération sous contraintes et évaluation de la fidélité sémantique dans l’environnement contraint d’une extension clavier iOS.

Trois principes structurent son architecture.

- **Context-aware** — une même formulation peut être appropriée ou excessive selon l’intention et le contexte.
- **Privacy-first** — le clavier ne lit pas les conversations. Seuls les extraits choisis par l’utilisateur peuvent compléter le brouillon.
- **Human-in-the-loop** — l’utilisateur garde ses mots ou valide le remplacement d’une sélection. Nuance n’envoie aucun message.

### Du brouillon à la décision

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
| **Attribution des propos** | Les règles examinent tes mots autour des citations. Pour les citations et certaines négations reconnues, Nuance évite de reformuler le brouillon entier. |
| **Routage hybride** | Les règles fournissent le premier indice. Seuls certains brouillons sans signal déclenchent la classification générative. |
| **Gestion du contexte** | Le moteur sépare les consignes des données encodées en JSON. L’intention, la relation et les extraits restent réservés à la relecture volontaire. |
| **Inférence asynchrone** | Swift Concurrency permet d’annuler les tâches à la reprise de la frappe. Une comparaison du brouillon écarte les réponses périmées. |
| **Fidélité et abstention** | Des contrôles heuristiques peuvent rejeter une négation inversée, un chiffre modifié ou une émotion effacée. Le remplacement exige une sélection vérifiable et ton accord. |

## Nuance Lab · Mesurer aussi les interventions inutiles

Le protocole distingue **200 cas de non-régression**, **32 formulations contrastées** et **64 brouillons de développement**. Il suit les omissions, les fausses alertes et la latence. Les essais sur les trigrammes et les représentations vectorielles restent au laboratoire.

Un [essai de classification locale](Docs/AI/L04_CLASSIFIER.md) compare quatre approches sur les mêmes brouillons fictifs. Sur les 32 cas à relire du test, la combinaison des règles et du modèle en repère 13, contre 4 avec les règles seules. Elle déclenche aussi une fausse alerte sur une réponse sollicitée. Le modèle reste dans Nuance Lab.

[Quand faut-il laisser une confidence intacte ?](Docs/Product/L04c/README.md) Les quatre ateliers L04c décrivent le comportement attendu sur 98 cas fictifs. Les [essais de détection](Docs/AI/L04C_VOLITION.md) et le [comparatif des règles, du prototype local et de l’IA Apple sur Mac](Docs/AI/L04D_PASSAGES.md) restent au laboratoire.

[Comment reconnaître le détail que l’on souhaite garder pour soi ?](Docs/Product/L04e/README.md) Les trois ateliers L04e précisent les attentes sur 110 cas fictifs. Le [prototype L04f](Docs/AI/L04F_COMPOSANTS.md) évalue séparément le repérage, l’intention et le lien avec la réserve. Sur les 33 brouillons de la série principale, il détecte 3 conflits sur 11 et interrompt à tort une confidence choisie. Il reste hors du clavier.

[Quelle intention reste valable au moment d’écrire ?](Docs/Product/L04g/README.md) Les six ateliers L04g décrivent les choix à préserver dans 342 cas fictifs. Ce référentiel guide le développement du prochain prototype. La bêta intermédiaire conserve le moteur existant.

**Prototype iOS 26+ · TestFlight interne.** SwiftUI, UIKit, Vision, XCTest et GitHub Actions. L’intégration de Foundation Models est expérimentale. Sa disponibilité dans le clavier reste à confirmer sur iPhone.

[Méthodes IA et développement avec Codex](Docs/INGENIERIE.md) · [Évaluations](Docs/AI/L04_DIAGNOSTIC.md) · [Installation](Docs/GUIDE.md#installation) · [Plan de développement](Docs/PROJECT_STATE.md)

<p align="center">Made with 🤍 by Jeanne Sauron</p>
