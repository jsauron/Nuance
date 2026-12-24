![Nuance — Trouve les mots qui te ressemblent.](Docs/Images/hero.png)

![iOS 26+](https://img.shields.io/badge/iOS-26%2B-101827) ![Swift](https://img.shields.io/badge/Swift-SwiftUI_%2B_UIKit-c44219) ![IA locale](https://img.shields.io/badge/IA-sur_l%27appareil-004ab0) ![TestFlight interne](https://img.shields.io/badge/TestFlight-interne-086452)

# Nuance · Le clavier iPhone qui t’aide à relire avant d’envoyer

Les messages qu’on regrette le plus sont parfois parfaitement écrits.

Nuance t’aide à repérer une justification de trop, à poser une limite ou à prendre du recul avant de répondre. Depuis le clavier, tu peux préciser ton intention, essayer une autre formulation ou garder tes mots.

**La relecture se fait sur l’iPhone.** Nuance fonctionne hors ligne, sans compte ni historique de messages. Tu choisis les extraits à partager. Le clavier ne lit pas ta conversation et n’envoie rien à ta place.

<p align="center">
  <img src="Docs/Images/nuance-amitie.gif" width="340" alt="Maquette animée. Une amie propose une soirée. Nuance aide à décliner sans se justifier et laisse la possibilité d’annuler le remplacement.">
</p>

*Maquette animée de l’atelier UX07 adaptée à un échange fictif. La suggestion est préécrite.* [Voir l’application sur simulateur iOS 26](Docs/GUIDE.md#captures-du-simulateur).

## L’IA en pratique

Comment raccourcir une réponse sans changer ce qu’elle dit ? Dans « Je suis épuisée, je vais rester chez moi ce soir. Tu m’en veux pas ? », la fatigue explique la décision. La dernière question demande à être rassurée. **La difficulté est de distinguer ce que la personne veut dire de ce qu’elle hésite à ajouter.**

Nuance combine des règles linguistiques en Swift et une intégration expérimentale d’**Apple Foundation Models**. Deux tâches distinctes guident la conception du moteur.

```mermaid
flowchart TD
    A["Brouillon accessible au clavier"] --> B["Pendant la frappe · règles Swift"]
    B -->|Signal local| C["Indice dans le bandeau"]
    B -->|Texte éligible sans signal| D["Classification Apple si disponible"]
    D -->|Alerte avec extrait vérifié| C
    A --> E["Sur demande · relecture locale"]
    F["Contexte confirmé"] --> E
    E -->|Réponse suffisante ou modèle indisponible| G["Conseil local"]
    E -->|Si nécessaire et disponible| H["Génération structurée Apple"]
    H --> I{"Contrôles de fidélité"}
    I -->|Rejet| G
    I -->|Éléments acceptés| J["Carte de relecture avec source"]
    G --> J
```

| Méthode | Ce que Nuance fait concrètement |
| --- | --- |
| **Attribution des propos** | Les règles examinent séparément tes mots autour des citations. Pour les citations et certaines négations reconnues, le clavier évite de reformuler le texte entier. Sélectionne tes propres mots pour les retravailler. |
| **Routage hybride** | Après 85 ms de pause, les règles cherchent un premier indice. À 550 ms, seuls certains textes sans signal sont soumis au modèle. Ces délais indiquent quand le calcul démarre. |
| **Conception des consignes et du contexte** | Deux consignes séparent détection et relecture. Le brouillon et les extraits sont encodés en JSON. Seule la relecture demandée peut utiliser le contexte fourni. |
| **Génération structurée** | Avec `GenerationSchema`, le modèle renvoie une catégorie et un extrait pour la détection, ou un signal, un conseil et une éventuelle reformulation pour la relecture. |
| **Décodage glouton** | Le modèle choisit le jeton le plus probable à chaque étape. Le moteur limite la sortie à 80 jetons pour la détection et 145 pour la relecture. |
| **Vérification des réponses** | Le moteur recherche l’extrait cité dans le brouillon. Il peut rejeter une variante qui change une négation, un chiffre ou une émotion explicite. |
| **Abstention et repli** | Le clavier peut conserver les mots d’origine ou revenir aux règles locales. Tout remplacement exige une action explicite sur une sélection vérifiable. |

Ces contrôles restent heuristiques. La disponibilité du modèle dans le clavier et la fluidité de frappe restent à confirmer sur iPhone.

[Consignes et orchestration Swift](Core/Analysis.swift) · [Critères de détection](Core/SemanticCue.swift) · [Contrôles de fidélité](Core/ReviewGuard.swift)

## Comment évaluer une IA qui doit parfois se taire ?

Nuance Lab sépare les **200 cas de non-régression** des nouvelles formulations. Le protocole distingue les alertes utiles, les omissions, les fausses alertes et les réponses tardives.

Sur 64 brouillons fictifs, une méthode de comparaison de vecteurs de phrases (*embeddings*) a repéré les 32 alertes attendues. Elle a aussi signalé **30 des 32 textes à préserver**. Cette expérience sur Mac a permis d’écarter la similarité seule comme critère de décision dans le clavier.

[Résultats et protocole expérimental](Docs/AI/L04_DIAGNOSTIC.md) · [Méthodologie de développement avec Codex](Docs/INGENIERIE.md#développement-assisté-par-ia)

## Projet iOS

**SwiftUI** pour l’application, **UIKit** pour les claviers AZERTY et QWERTY, **Vision** pour extraire le texte des captures fournies volontairement. Les tests XCTest et XCUITest s’exécutent avec GitHub Actions. Le prototype est distribué en TestFlight interne.

[Architecture, méthodes IA et benchmarks](Docs/INGENIERIE.md) · [Installation et essais](Docs/GUIDE.md#installation) · [Feuille de route](Docs/ROADMAP.md)

Conception et développement par **Jeanne Sauron**.
