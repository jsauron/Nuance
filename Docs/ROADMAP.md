# Suivi de Nuance

[Correctifs UX par lot](Architecture/PLAN_IOS.md#correctifs-ux-par-lot) · [Priorités IA](Architecture/PLAN_IOS.md#priorités-ia-par-lot) · [État du développement](PROJECT_STATE.md) · [Protocole de validation](TEST_STRATEGY.md)

[Ordre des phases 0 à 7](PROJECT_STATE.md#file-de-travail) · [Finalisation du front](FRONT.md)

## Parcours UX/UI à corriger

Les [maquettes validées UX01 à UX15](Product/Maquettes/README.md) sont la référence obligatoire de chaque lot concerné. Travaux restants, à vérifier selon le [protocole de revue](TEST_STRATEGY.md#revue-visuelle). Les correctifs P1 avancent avec les priorités IA des mêmes lots.

| Priorité | Lots | Résultat à vérifier |
|---|---|---|
| P0 | L01, L02, L07 · UX03, UX08–10 | Première frappe et bascule fiables, remplacement unique et confirmé, refus si doute, isolation du contexte. |
| P1 en premier | L03, L04 · UX01–05, UX11 | Logo et pastilles lisibles, mots disponibles pendant l’alerte, grille stable. Vérifier le geste simultané sur appareil. |
| P1 | L03, L04, L06, L07 · UX05–08 | Signal révocable, conseil progressif, variantes fidèles à l’intention et annulation temporaire sécurisée. |
| P1 | L03, L05 · UX09–10 | Repères intégrés, intentions combinées et import volontaire vérifiable message par message. |
| P1 | L02, L03 · UX11, UX13–14 | Aide bilingue, accueil givré, confidentialité visible et guide accessible. |
| P2 | L02, L03, L05, L07 · UX10, UX12 | Gestes avancés, retours tactiles réglables et captures multiples sous conditions. |
| Avant diffusion | L08 · UX15 | Comparaisons par état et recette physique documentée dans les trois applications. |

## P0 · Clavier et relecture

| Sujet | Modification | Validation restante |
| --- | --- | --- |
| Frappe | Réutilisation des touches au retour de la carte, comparaison sans tableaux de copies, calcul local hors du fil de saisie | Comparer erreurs et délai de frappe avec Apple sur iPhone |
| AZERTY et QWERTY | Espacement des rangées recalé après rotation, disposition des lettres vérifiée | Tester les deux claviers en portrait et paysage, appuis longs et symboles |
| Remplacement | Une seule insertion dans une sélection vérifiée. Plusieurs contrôles du résultat sur 750 ms maximum | Vérifier Messages et WhatsApp, y compris sélection intégrale, partielle, modifiée et emoji |
| Détection | Pause locale de 85 ms, combinaisons supplémentaires, protections contre les faux positifs | Mesurer la latence visible et les alertes manquées sur des formulations inédites |
| Reformulation | Alternatives ciblées pour les détails d’attente, la réciprocité et certaines limites | Relire des propositions à l’aveugle et noter les pertes de sens |
| IA | Détection après 550 ms de pause sur les messages éligibles, coupure des alertes après 1,5 s de calcul. Attente du modèle limitée à 2,5 s dès la demande de relecture | Chronométrer sur l’iPhone avec le diagnostic du clavier, à froid puis à chaud |

Le test Apple interne utilise un message inventé et indique le temps de classification. Il ne comprend ni la pause de frappe ni le rendu. Aucune saisie réelle n’est enregistrée. Dans les deux messageries, utiliser par exemple « Avant Tu m’en veux ? Promis ? Après », sélectionner la partie centrale et vérifier que les deux mots autour sont préservés sans envoi. Si les bords sont inconnus, le clavier refuse l’écriture.

### Expérience de préchargement sur Mac

Sur six textes fictifs, avec la révision de test précédant les nouveaux filtres, les appels avec une nouvelle session ont pris de 4,04 à 16,37 s, contre 6,60 à 19,06 s après préchargement. Une session préchargée attendait 500 ms supplémentaires hors mesure. Les deux séries ont chacune produit deux bonnes classifications, deux réponses écartées et deux erreurs. Il ne s’agit pas de six démarrages à froid indépendants. Ce petit échantillon ne prédit pas la performance sur iPhone.

## P1 · Fiabilité des décisions IA

**Priorité immédiate après P0.** Mesurer quand le clavier peut se fier à un signal et quand il vaut mieux laisser écrire. Les travaux ci-dessous sont planifiés. Les [prototypes de laboratoire](Performance/NUANCE_LAB.md) ne valent pas qualification dans le clavier.

| Ordre | Travaux | Lots | Résultat attendu |
| --- | --- | --- | --- |
| Si un score exploitable existe | Calibrer la confiance du classificateur local (*confidence calibration*) | L04, contrôle en L06 | Comparer confiance annoncée et fréquence réelle de réussite sur des familles inédites. Distinguer la détection d’un signal de la fidélité d’une proposition. |
| Dès les premiers essais | Définir l’abstention sélective (*selective prediction*) | L04 à L06 | Choisir entre silence, conseil, clarification et reformulation. Comparer erreurs et couverture aux règles actuelles, y compris les omissions critiques. |
| En parallèle dès L04 | Renforcer les tests de robustesse (*adversarial testing*) | L04 à L08 | Rejouer les cas ambigus, contradictoires et les instructions intégrées. Bloquer toute régression critique avant livraison. |

Ces priorités prolongent les travaux sur les confidences choisies, l’impulsivité et les demandes indirectes. Le contexte volontaire doit permettre de distinguer une réserve souhaitée d’une émotion que l’auteur tient à exprimer. Le critère de réussite est la fidélité à cette intention, quelle que soit la longueur du texte.

## P2 · Optimisation conditionnelle et confort

- **L07, puis L08 si retenue · Quantification du modèle.** Étudier une précision numérique réduite uniquement pour un modèle local maîtrisé, si le profilage sur iPhone révèle un coût significatif. Sans gain mesuré à qualité préservée, garder la version de référence. Cette étude ne bloque pas la V1.
- **L02, L03, L05 et L07.** Suivre les travaux de confort du tableau UX/UI. La lisibilité du bandeau et la fidélité des propositions restent en P1.

## P3 · Mesures et confidentialité

- Mesurer mémoire, batterie et comportement hors ligne. Tester les interruptions, la fermeture, les changements de fil et l’effacement.
- Étendre les essais indépendants sans conserver de messages privés.
