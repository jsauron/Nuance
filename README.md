![Nuance — Trouve les mots qui te ressemblent.](Docs/Images/hero.png)

![iOS 26+](https://img.shields.io/badge/iOS-26%2B-101827) ![Swift](https://img.shields.io/badge/Swift-SwiftUI_%2B_UIKit-c44219) ![IA locale](https://img.shields.io/badge/IA-sur_l%27appareil-004ab0) ![TestFlight interne](https://img.shields.io/badge/TestFlight-interne-086452)

# Nuance · Le clavier iPhone qui t’aide à relire avant d’envoyer

Les messages qu’on regrette le plus sont parfois parfaitement écrits.

Tu veux dire que tu es fatiguée et tu te retrouves à justifier toute ta journée. Tu veux poser une limite et tu finis par t’excuser. **Nuance t’aide à repérer le moment où tes mots s’éloignent de ce que tu voulais dire.**

Depuis le clavier, tu peux relire le passage concerné, comprendre ce qui mérite ton attention et choisir de le reformuler, d’attendre ou de garder tes mots. Ton message reste privé et tu décides de l’envoi.

## Nuance en images

<p align="center">
  <a href="Docs/Images/accueil.png"><img src="Docs/Images/accueil.png" width="32%" alt="Accueil de Nuance avec la carte Pro et le bouton Activer le clavier"></a>
  <a href="Docs/Images/signal.png"><img src="Docs/Images/signal.png" width="32%" alt="Essai privé avec le clavier AZERTY de Nuance et un brouillon fictif"></a>
  <a href="Docs/Images/conseil.png"><img src="Docs/Images/conseil.png" width="32%" alt="Carte de relecture ouverte dans le clavier Nuance"></a>
</p>

*Captures du simulateur iOS 26 avec des exemples fictifs. Clique sur une image pour l’agrandir.*

**Sur l’accueil**, tu peux tester trois exemples préécrits. Dans la carte « Pro », touche « Tu as eu le temps de regarder mon dossier ? » pour essayer la relance plus directe, puis « Annuler » pour retrouver le texte initial.

**Dans l’essai privé**, le clavier relit « Tu m’en veux ? Promis ? ». Le bandeau orange « À relire » invite à préciser ce que tu attends de la réponse.

**Dans la carte de relecture**, le clavier propose « Est-ce que tu m’en veux pour quelque chose ? » si tu souhaites comprendre la raison. La mention « Règles locales · sans IA » indique la source de ce conseil. Tu peux sélectionner le passage à remplacer ou toucher « Garder mes mots ».

## Une relecture privée, sur ton iPhone

- **Tu choisis le contexte.** Le clavier voit seulement le texte que le champ de saisie rend accessible. Pour éclairer une relecture, tu peux préciser ton intention ou ajouter toi-même un extrait de conversation.
- **Tu gardes la main.** Le remplacement exige une action explicite et une sélection vérifiable. Si le texte a changé ou si iOS masque les informations nécessaires, Nuance conserve le brouillon.
- **Tes messages restent sur l’appareil.** La V1 fonctionne sans compte, sans télémétrie et sans serveur d’IA. Nuance ne conserve aucun historique de messages, ne lit jamais automatiquement le presse-papiers et efface le contexte à la fermeture du clavier.

## Comment fonctionne l’IA

Le moteur combine des règles linguistiques en Swift et une intégration expérimentale d’**Apple Foundation Models**. Les règles permettent au clavier de fonctionner hors ligne, sans accès complet, même lorsque le modèle est indisponible.

```mermaid
flowchart TD
    A[Brouillon] --> B[Règles locales après une pause]
    B --> C[Indice dans le clavier]
    B -->|Si le texte est éligible| D[Classification locale par le modèle Apple]
    D -->|Extrait vérifié| C
    A --> E[Relecture sur demande]
    F[Contexte facultatif] --> E
    E --> G[Modèle Apple ou règles locales]
    G --> H[Contrôles de fidélité]
    H --> I[Conseil ou reformulation à examiner]
```

**Pendant la frappe**, le moteur cherche des indices dans le texte. Une alerte du modèle doit s’appuyer sur un passage retrouvé dans le brouillon. Si tu modifies le texte entre-temps, la réponse devient obsolète.

Si tu cites quelqu’un entre guillemets, les règles cherchent les indices dans tes propres mots. Pour les citations et certaines négations reconnues, Nuance s’abstient de reformuler l’ensemble. Sélectionne tes mots seuls pour les retravailler. L’attribution reste approximative sur du texte tronqué.

**À la demande**, la relecture peut intégrer les extraits que tu as confirmés. Le moteur distingue les consignes du modèle, le brouillon et les échanges importés. Il s’appuie sur les mots disponibles et évite de prêter des intentions à ton interlocuteur.

**Avant l’affichage**, des contrôles peuvent écarter une proposition qui change une négation, un chiffre, une question ou une émotion explicite. Ces vérifications ont leurs limites. Le clavier indique la source du conseil pour que tu puisses juger la proposition.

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

## Comment Nuance est développé

Le travail commence par une décision produit concrète. Par exemple, comment raccourcir un message sans effacer la peur que la personne voulait exprimer ?

1. **Définir le comportement attendu.** Les ateliers produit décrivent les situations à détecter, les contre-exemples et les cas où le clavier devrait s’abstenir.
2. **Préparer l’évaluation.** Chaque lot précise les risques, le résultat attendu et les tests qui permettront de repérer une régression. Les exemples sont fictifs.
3. **Développer avec Codex.** L’IA assiste l’exploration des solutions, l’écriture du code Swift, la refactorisation et la préparation des tests. Les arbitrages produit et les critères d’acceptation restent humains.
4. **Vérifier chaque changement.** Une branche et une demande de fusion regroupent un lot cohérent. GitHub Actions exécute les contrôles hors ligne puis sélectionne les tests iOS selon les fichiers modifiés au passage en revue.
5. **Valider sur iPhone.** La recette sur appareil complète les tests de simulateur pour évaluer la fluidité de frappe, le changement de clavier et le comportement dans les messageries.

## Nuance Lab · Comment mesurer la qualité d’un conseil ?

Le moteur doit repérer les formulations à relire tout en laissant tranquilles les messages qui expriment clairement une intention. Nuance Lab mesure ces deux capacités séparément.

Un premier test illustre l’intérêt de cette méthode. Les règles locales passaient les **200 cas de référence**, mais elles ont manqué les **16 alertes attendues** sur de nouvelles formulations indirectes. Ce résultat concerne une version précise du détecteur local, sans modèle Apple. Il oriente le travail sur la généralisation à des formulations inédites.

[Consulter le protocole et les résultats détaillés](Docs/AI/CONTRASTS_V1.md)

Les autres évaluations portent sur la fidélité du sens, l’influence du contexte, les fausses alertes et le délai de réponse. La vitesse du moteur est mesurée séparément de la latence ressentie pendant la frappe.

## État du projet

**Prototype iOS 26+ en développement · TestFlight interne**

La disponibilité de Foundation Models dans les extensions, la qualité des suggestions sur des messages inédits et la fluidité dans Messages et WhatsApp restent à confirmer sur iPhone. Les captures montrent le code du dépôt sur simulateur. La version distribuée sur TestFlight peut différer.

### Pour aller plus loin

- [Installation, utilisation et essais techniques](Docs/GUIDE.md)
- [Vision produit](Docs/Product/VISION.md) · [Feuille de route](Docs/ROADMAP.md)
- [Architecture du système](Docs/Architecture/SYSTEM_ARCHITECTURE.md) · [Confidentialité du contexte](Docs/Security/CONTEXT_PRIVACY.md)
- [Évaluation des modèles](Docs/AI/MODEL_EVALUATION.md) · [Nuance Lab](Docs/Performance/NUANCE_LAB.md)
- [Stratégie de tests](Docs/TEST_STRATEGY.md) · [État du développement](Docs/PROJECT_STATE.md)

---

Conception et développement par **Jeanne Sauron**.
