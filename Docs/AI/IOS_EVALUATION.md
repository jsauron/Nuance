# Atelier 02 · Évaluation locale et coût sur iPhone

## État observé

Les cibles de [project.yml](../../project.yml) utilisent App et Core ou Keyboard et Core. Les fiches, annotations et outils de développement restent hors du projet compilé. Ne pas injecter le référentiel entier dans chaque requête. Vérifier la composition de l’archive après toute modification des cibles.

[Typing.swift](../../Core/Typing.swift) et le [contrôleur](../../Keyboard/KeyboardViewController.swift) définissent une pause initiale de 85 ms, une attente supplémentaire de 465 ms avant la tentative Apple éligible, un délai de 1 500 ms pour l’indice automatique et une échéance de 2,5 s pour la relecture, calcul local et attente du modèle compris. Une réponse Apple tardive est écartée même si le minuteur n’a pas encore repris. Cette échéance n’arrête pas nécessairement le calcul du modèle. Ce sont des paramètres de planification. La classification Apple différée ne peut donc pas assurer le premier signal en 150 ms. Les [essais Mac](../ROADMAP.md) ne prédisent pas la vitesse sur iPhone.

## Contrôles de développement

Depuis la racine du dépôt, exécuter les commandes suivantes.

```sh
swift Scripts/CheckAtelier02.swift
Scripts/check.sh
Scripts/benchmark.sh
```

Le premier outil vérifie les familles, le nombre de sous-catégories, les actions autorisées et la présence de cas d’intervention et de conservation. Les [annotations fictives](../../Evaluation/Atelier02.txt) utilisent le premier signal comme critère principal. Les autres sont secondaires. « garder » impose de préserver le message, « clarifier » interdit de réécrire avant clarification. C et D supposent une proposition facultative, E une pause proposée. Les étiquettes et motifs sont des attentes produit provisoires.

Les deux autres commandes vérifient les régressions existantes. Il reste à raccorder les annotations au moteur et à comparer les décisions réelles. Garder les variantes d’une situation dans le même groupe, réserver des exemples inédits et mesurer précision, rappel, alertes inutiles, abstentions, fidélité et erreurs sur refus par critère. Toute altération du consentement bloque la livraison. Ne jamais utiliser de saisies personnelles.

## Hypothèses à comparer à coût constant

1. Mutualiser la normalisation et l’extraction des indices dans une seule passe locale bornée. Comparer les règles seules à un petit classifieur multi-étiquette Core ML sur les mêmes cas. Les seize critères ne justifient pas seize requêtes. Évaluer D11 par segmentation et D16 par paires préférence/décision.
2. N’utiliser le contexte fourni qu’en relecture volontaire. Pour D14 comparer intention, négation, échéance et nouvel élément avant de conclure à un doublon. Tester la similarité locale uniquement si elle réduit les erreurs.
3. Comparer le chemin actuel à une variante où Apple Foundation Models intervient uniquement à la demande sur les cas ambigus ou pour reformuler. Entrée courte avec passage, intention, protections utiles et extrait choisi. Une génération en cours au maximum, annulation à la reprise de frappe, rejet des réponses tardives. En indisponibilité, règles locales signalées et abstention si aucune suggestion sûre.
4. Ajouter une famille par fiches et exemples avant d’augmenter les calculs. Mesurer le gain marginal et les régressions à chaque ajout. Reporter RAG, entraînement spécialisé ou modèle embarqué supplémentaire jusqu’à preuve d’un gain compatible avec la mémoire du clavier. Aucun serveur, historique, stockage du texte ou apprentissage sur les conversations.

## Protocole proposé, à valider sur appareil

Sur iPhone 17 Pro Max, tester AZERTY et QWERTY dans Messages et WhatsApp, sur textes fictifs courts et longs, hors ligne et sans accès complet. Comparer règles seules, modèle disponible et indisponible, premier appel et appels suivants. Simuler frappe rapide, modification de sélection, changement de champ, fermeture et réouverture. Ne jamais envoyer.

Mesurer séparément toucher → rendu de touche, dernière touche → premier indice stable et demande → phrase utilisable. Inclure attente, calcul et rendu. Rapporter médiane, p95 et effectifs par condition, en distinguant délais dépassés, annulations et replis. Viser 100 répétitions par condition pour le p95. Surveiller le pic mémoire de chaque extension, CPU, énergie, touches perdues et redémarrages avec Instruments. Mesures agrégées sur scénarios synthétiques uniquement.

Objectifs exploratoires au p95 sur les scénarios applicables : retour de touche ≤ 16 ms, premier indice local ≤ 150 ms, suggestion exploitable ≤ 1 s. La pause initiale laisse 65 ms pour le calcul et le rendu du premier indice. Avec une saisie incorrecte ou une protection violée, rejeter la variante même si elle est plus rapide.
