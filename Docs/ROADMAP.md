# Suivi de Nuance

## P0 · Clavier et relecture

| Sujet | Modification | Validation restante |
| --- | --- | --- |
| Frappe | Réutilisation des touches au retour de la carte, comparaison sans tableaux de copies, calcul local hors du fil de saisie | Comparer erreurs et délai de frappe avec Apple sur iPhone |
| AZERTY et QWERTY | Espacement des rangées recalé après rotation, disposition des lettres vérifiée | Tester les deux claviers en portrait et paysage, appuis longs et symboles |
| Remplacement | Une seule insertion dans une sélection vérifiée. Plusieurs contrôles du résultat sur 750 ms maximum | Vérifier Messages et WhatsApp, y compris sélection intégrale, partielle, modifiée et emoji |
| Détection | Pause locale de 85 ms, combinaisons supplémentaires, protections contre les faux positifs | Mesurer la latence visible et les alertes manquées sur des formulations inédites |
| Reformulation | Alternatives ciblées pour les détails d’attente, la réciprocité et certaines limites | Relire des propositions à l’aveugle et noter les pertes de sens |
| IA | Détection après 550 ms de pause sur les messages éligibles, coupure des alertes après 1,5 s de calcul. Relecture explicite limitée à 6 s | Chronométrer sur l’iPhone avec le diagnostic du clavier, à froid puis à chaud |

Le test Apple interne utilise un message inventé et indique le temps de classification. Il ne comprend ni la pause de frappe ni le rendu. Aucune saisie réelle n’est enregistrée. Dans les deux messageries, utiliser par exemple « Avant Tu m’en veux ? Promis ? Après », sélectionner la partie centrale et vérifier que les deux mots autour sont préservés sans envoi. Si les bords sont inconnus, le clavier refuse l’écriture.

### Expérience de préchargement sur Mac

Sur six textes fictifs, avec la révision de test précédant les nouveaux filtres, les appels avec une nouvelle session ont pris de 4,04 à 16,37 s, contre 6,60 à 19,06 s après préchargement. Une session préchargée attendait 500 ms supplémentaires hors mesure. Les deux séries ont chacune produit deux bonnes classifications, deux réponses écartées et deux erreurs. Il ne s’agit pas de six démarrages à froid indépendants. Ce petit échantillon ne prédit pas la performance sur iPhone.

## P1 · À examiner ensemble

- Évaluer un classifieur local spécialisé face aux règles, avec des exemples indépendants.
- Améliorer la reconnaissance des confidences choisies, de l’impulsivité et des demandes indirectes.
- Évaluer la relation, l’intention et le contexte importé sans mémoire des conversations.
- Vérifier que les formulations préservent les émotions, les limites et la chaleur.

## P2 · Confort

- Ajuster la présentation des propositions, les couleurs, la correction, les prédictions et la lecture des captures.

## P3 · Mesures et confidentialité

- Mesurer mémoire, batterie et comportement hors ligne. Tester les interruptions, la fermeture, les changements de fil et l’effacement.
- Étendre les essais indépendants sans conserver de messages privés.
