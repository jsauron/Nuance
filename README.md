![Nuance — Trouve les mots qui te ressemblent.](Docs/Images/hero.png)

![iOS 26+](https://img.shields.io/badge/iOS-26%2B-101827) ![Swift](https://img.shields.io/badge/Swift-SwiftUI_%2B_UIKit-c44219) ![IA locale](https://img.shields.io/badge/IA-sur_l%27appareil-004ab0) ![TestFlight interne](https://img.shields.io/badge/TestFlight-interne-086452)

# Nuance · Le clavier iPhone qui t’aide à choisir ce que tu partages

**Et si ton clavier t’aidait à voir ce que tes mots révèlent de toi ?**

Un message peut révéler nos émotions, nos attentes, nos hésitations et parfois même l’importance que nous accordons à une personne.

« J’ai écouté ce morceau dix fois depuis hier. À chaque fois, je pense à toi. »

Ces dix écoutes, c’est peut-être exactement ce que tu veux raconter. Ou un détail que tu préfères garder pour toi.

Nuance te propose un temps de réflexion avant l’envoi. Selon ce que tu souhaites exprimer, tu peux garder tes mots, essayer une autre formulation ou attendre.

**Préserver son intimité. Cultiver sa réserve. Affirmer sa personnalité. Conserver son aura.**

Tout en restant profondément soi-même.

Parce que l’on peut être sincère sans tout dévoiler, attentionné sans se surjustifier et vulnérable sans renoncer à ses limites.

<p align="center">
  <img src="Docs/Images/nuance-amitie.gif" width="340" alt="Maquette animée. Une amie propose une soirée. Nuance aide à décliner sans se justifier et laisse la possibilité d’annuler le remplacement.">
</p>

*Maquette animée de l’atelier UX07 adaptée à un échange fictif. La suggestion est préécrite.* [Voir l’application sur simulateur iOS 26](Docs/GUIDE.md#captures-du-simulateur).

## Une même phrase, deux intentions

Pour Nuance, conserver son aura, c’est garder la liberté de se dévoiler à son rythme. Une confidence choisie peut mériter une phrase de plus.

Voici comment les règles locales orientent la relecture du message sur la chanson selon l’intention choisie dans le clavier.

| Intention | Extrait du conseil obtenu |
| --- | --- |
| Garder ma réserve | « Que veux-tu que l’autre sache aujourd’hui ? Le reste peut rester privé. » |
| Dire mon ressenti | « Garde les mots qui disent ce que tu ressens, même si cela prend une phrase de plus. » |

Dans les deux cas, le moteur conserve le brouillon. [Principes produit](Docs/Product/VISION.md) · [Logique contextuelle en Swift](Core/ContextReview.swift)

**La relecture reste sur l’iPhone.** Nuance fonctionne hors ligne, sans compte ni historique de messages. Le clavier ne lit pas les bulles de ta messagerie. Tu choisis les extraits à partager et tu gardes la main sur l’envoi.

## Architecture IA embarquée

Le moteur combine des règles Swift et une intégration expérimentale d’**Apple Foundation Models**. Pendant la frappe, il cherche un indice sans attendre de génération. À la demande, il peut examiner le contexte et proposer une reformulation fidèle à l’intention exprimée.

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

### Méthodes appliquées

| Méthode | Mise en œuvre |
| --- | --- |
| **Routage hybride** | Les règles traitent les cas connus. Un filtre réserve la classification sémantique aux brouillons éligibles sans signal local et protège certaines confidences et limites explicites. |
| **Ingénierie des consignes et du contexte** | Deux consignes séparent détection et relecture. Le brouillon et les extraits sont encodés en JSON et présentés au modèle comme des données non fiables. Seule la relecture demandée peut utiliser le contexte fourni. |
| **Génération structurée** | Avec `GenerationSchema`, le modèle renvoie une catégorie et un extrait pour la détection, ou un signal, un conseil et une éventuelle reformulation pour la relecture. |
| **Décodage glouton et budget de jetons** | Le moteur utilise `.greedy` avec une limite de 80 jetons pour la détection et de 145 pour la relecture. |
| **Ancrage et fidélité sémantique** | Le moteur recherche l’extrait cité dans le brouillon. Il peut rejeter une variante qui change une négation, un chiffre ou une émotion explicite. |
| **Abstention et repli** | Le clavier peut conserver les mots d’origine ou revenir aux règles locales. Tout remplacement exige une action explicite sur une sélection vérifiable. |

<details>
<summary>Orchestration de l’inférence et gestion de la latence</summary>

Le clavier utilise Swift Concurrency pour dissocier la frappe de l’analyse. Une nouvelle saisie annule la tâche en cours. Le clavier compare le brouillon à son état initial avant d’afficher un résultat. Un verrou logique limite les accès simultanés au modèle.

| Paramètre | Détection automatique | Relecture approfondie |
| --- | --- | --- |
| Déclenchement | Règles après 85 ms de pause, modèle à partir de 550 ms si éligible | Action de l’utilisateur |
| Budget de temps | 1,5 s pour la classification | 6 s pour la relecture |
| Sortie structurée | Catégorie et extrait | Signal, conseil et proposition facultative |

Ces valeurs sont des paramètres de planification. La latence sur iPhone dépend de l’appareil et de la disponibilité du modèle.

[Délais configurés](Core/Typing.swift) · [Gestion des tâches du clavier](Keyboard/KeyboardViewController.swift)

</details>

[Consignes et orchestration Swift](Core/Analysis.swift) · [Critères de détection](Core/SemanticCue.swift) · [Contrôles de fidélité](Core/ReviewGuard.swift)

## Nuance Lab · Évaluation et développement

**Dans quels cas le clavier devrait-il laisser le message intact ?**

Le protocole distingue **200 cas de non-régression**, **32 formulations contrastées** et **64 brouillons de développement**. Les essais sur données fictives évaluent séparément les alertes utiles, les omissions, les fausses alertes et les réponses tardives. Les expériences de classification par similarité vectorielle restent au laboratoire.

Le développement assisté par Codex part des décisions produit et de leurs contre-exemples. Chaque lot associe une modification ciblée à des critères de validation et à des tests automatisés.

[Méthode de développement](Docs/INGENIERIE.md#développement-assisté-par-ia) · [Protocole et résultats détaillés](Docs/AI/L04_DIAGNOSTIC.md)

## Projet iOS

**SwiftUI** pour l’application, **UIKit** pour les claviers AZERTY et QWERTY, **Vision** pour extraire le texte des captures fournies volontairement. Les tests XCTest et XCUITest s’exécutent avec GitHub Actions. Le prototype est distribué en TestFlight interne. Les contrôles de fidélité sont heuristiques et la disponibilité du modèle dans l’extension reste à confirmer sur iPhone.

[Architecture, méthodes IA et benchmarks](Docs/INGENIERIE.md) · [Installation et essais](Docs/GUIDE.md#installation) · [Feuille de route](Docs/ROADMAP.md)

Conception et développement par **Jeanne Sauron**.
