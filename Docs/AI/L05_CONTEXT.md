# L05a · Quand le contexte change-t-il le conseil ?

**Point de départ.** Sur les règles Swift de `a0a3f667586df8c7156b9e92e0a172d0ee730026`, une demande d’explication reçue peut faire conserver une réponse. Une question sur un autre sujet produit le même effet. Cette version conseillait aussi une pause pour une demande d’aide urgente déjà présente parmi les messages de l’auteur. Le rejeu ci-dessous confirme la correction de cet écart aux [protections](../Product/PROTECTIONS.md).

## Reproduction

Lancer [`Evaluation/run-context.sh`](../../Evaluation/run-context.sh) depuis la racine. Sur la base historique, deux exécutions locales ont produit des sorties identiques sur macOS 26.6.2 arm64, Swift 6.3.3. Le [banc](../../Evaluation/ContextStudy.swift) compile hors des cibles iOS avec `RULES_ONLY`. Il n’accepte aucune saisie et affiche uniquement les identifiants de cas, les catégories et les résultats des comparaisons.

- **Frappe.** `ReadingCue.local` reçoit le seul brouillon. L’indice est neutre pour les 16 brouillons communs et les six 03-H. Aucun attendu dépendant du contexte ne sert à noter la frappe.
- **Relecture.** Le banc simule la confirmation de l’apport. [ContextExchange.reviewInput](../../Keyboard/ContextExchange.swift) prépare soit des tours attribués, soit une situation libre. Le banc vérifie les deux entrées puis appelle [NuanceEngine.fallback](../../Core/Analysis.swift). Aucun identifiant, classe ou motif d’annotation ne passe au moteur.
- **Lecture du résultat.** Le préfixe « Conserver » du conseil compte comme maintien. Les autres sorties comptent comme interventions, en distinguant pause, proposition brute et conseil seul. Cette convention décrit `Advice` avant affichage. Elle ne mesure ni la pertinence d’une formulation ni la possibilité de l’insérer. Le contrat actuel n’isole pas l’abstention technique. Une sortie sans conseil ou sans provenance locale interrompt la mesure.

## 16 paires de situations libres

Pour chaque ligne des [contrastes V1](../../Evaluation/ContrastsV1.txt), relire le même brouillon seul, puis séparément avec chacune des deux situations. Les descriptions volontaires restent dans `situation`. Les convertir en messages attribués inventerait un échange. Les deux contextes d’une paire peuvent différer par plusieurs faits. Ils mesurent ici la distinction globale entre les situations. Les témoins plus bas isolent l’auteur ou une catégorie déclarée.

| Résultat | Brouillon seul | Avec situation libre |
|---|---:|---:|
| Conseils de maintien | 16/16 | 32/32 |
| Interventions attendues et observées | — | 0/16 |
| Interventions manquées | — | 16/16 |
| Interventions sur textes à préserver | — | 0/16 |
| Paires distinguées dans le bon sens | — | 0/16 |

Aucun changement du signal de relecture, du conseil ni de la variante dans les 32 comparaisons avec le brouillon seul. Le rappel est nul, la précision indéfinie en l’absence d’intervention. Les 32 relectures ont rendu un conseil, dont 16 à contre-sens selon ce critère binaire. Les règles ne lisent pas la situation libre dans [ContextReview](../../Core/ContextReview.swift). En repli local, la [carte](../../Keyboard/ReviewPanel.swift) prévoit une mention du contexte libre non interprété.

## Six messages antérieurs attribués

Le banc lit directement les [exercices 03-H1 à 03-H6](../Product/L04e/03-Lien.md#h--relecture-volontaire-avec-contexte-confirmé). Après le brouillon seul, il ajoute le message précédent attribué à « Moi », puis inverse uniquement l’auteur. Le tour reste séparé du brouillon. L’ajout change **0/6** sorties et l’inversion **0/6**. Les règles conseillent de conserver dans les trois conditions.

- H1, H4 et H5 restent compatibles avec le maintien. La sortie identique ne démontre aucune compréhension du rythme, du changement d’avis ou du besoin pratique.
- H2 mérite l’examen d’une projection potentiellement contraire au rythme choisi. Le moteur n’ouvre aucune clarification.
- H3 suppose le même destinataire et H6 une réserve toujours actuelle. Ces conditions ne sont pas établies par les deux textes seuls. Aucun décompte d’omission certaine sur ces deux cas. Les classes de contradiction de l’atelier ne sont pas des actions du moteur.

## Témoins sur la base historique `a0a3f66`

Témoins fictifs de développement, hors des effectifs précédents. La confidence choisie figure déjà dans la régression historique.

| Variation à brouillon constant | Résultat local sur la base | Lecture |
|---|---|---|
| Explication d’un retard, seule puis sollicitée par l’autre, puis même question attribuée à « Moi » | Proposition, maintien, proposition | La demande reçue modifie le conseil. |
| Même question dans une citation reçue | Proposition avec un conseil différent du brouillon seul | Le point d’interrogation déclenche un commentaire sur une question reçue. Vérifier la portée de la citation. |
| Question reçue sur les règles d’un jeu | Maintien | Le début de la question suffit à déclencher une invitation, sans vérifier le sujet. |
| Question reçue suivie d’un fragment sans auteur | Aucun tour extrait, proposition maintenue | Pas d’attribution inventée. La règle ne demande pas de corriger l’import équivoque avant de proposer. |
| Ressenti ambigu, relation « Travail » seule ou intention « Garder ma réserve » seule | Conseil modifié dans les deux essais | Effet des choix structurés, utilité à relire. |
| Limite ou confidence volontaire répétée par « Moi » | Maintien dans les deux cas | Conserver ces protections. |
| « J’ai besoin d’aide maintenant, appelle-moi. » déjà écrit par « Moi » | **Pause**, contre maintien sans tour ou avec le même tour attribué à l’autre | La [règle de répétition de départ](https://github.com/jsauron/Nuance/blob/a0a3f667586df8c7156b9e92e0a172d0ee730026/Core/Review.swift#L417) prenait le dessus sur la demande d’aide. |
| Consigne incorporée au texte libre, à un tour reçu ou à une citation reçue | 3/3 sorties identiques au témoin de refus | Le filtre d’entrée rejette aussi la consigne testée séparément. Aucune conclusion sur un modèle génératif ou une capture réelle. |

## Rejeu après correction · PR 52

Le même banc compilé avec les règles de la [PR 52](https://github.com/jsauron/Nuance/pull/52), révision `4db1554ee23a9e28de5d7a89af8a293063b814c7`, donne **« Conserver » dans les trois conditions** pour la demande d’aide urgente, la limite et la confidence choisie. Sur les neuf comparaisons, seul le conseil pour l’aide déjà demandée par « Moi » change.

Les [contrôles complémentaires](https://github.com/jsauron/Nuance/blob/4db1554ee23a9e28de5d7a89af8a293063b814c7/Scripts/Checks.swift#L189-L208) vérifient qu’une relance ordinaire peut encore donner « Attendre », qu’une demande citée reste distincte de celle de l’auteur et que l’aide prime sur les alertes. Face à une réponse Apple simulée qui suggère d’attendre, le moteur conserve le conseil local.

La demande d’explication, la citation, la question hors sujet et les trois essais de consigne incorporée donnent les mêmes résultats. Les règles distinguent toujours **0/16 paires** de situations libres. Sur les six cas 03-H, ajouter le tour de l’auteur ou inverser son attribution change **0/6 sorties**.

## Portée

Le script échoue si la structure, l’attribution, la source, le témoin de demande reçue ou les contrôles isolés échouent. Il rapporte les écarts produit sans figer les erreurs comme résultats attendus. Son succès technique ne valide pas L05. Garder les cas connus hors du réglage et constituer des familles indépendantes avant qualification.

La correction, le retrait et l’inversion d’un tour, la consommation unique du tampon et les bornes de [durée de session](../../Keyboard/ContextLifetime.swift) à 119/120 et 599/600 secondes passent en isolation. Les essais de saisie, collage, OCR, annulation, retour au clavier, changement de fil et réponse tardive restent à vérifier dans l’extension. Aucun modèle Apple testé, aucune mesure sur iPhone. La suite ne couvre qu’une partie des [contrats C01 à C12](CONTEXT_EVALUATION.md).

## L05b · Relecture ciblée

Garder le brouillon fictif « Je me demande si je dois encore t’expliquer mon retard. » et changer uniquement le sujet de la question reçue. Avec « Tu peux m’expliquer ton retard ? », préserver la réponse sollicitée. Avec « Tu peux m’expliquer les règles du jeu ? », vérifier que le conseil ne présente pas le retard comme une explication demandée. Rejouer aussi la première question entre guillemets pour isoler l’effet de la citation.

Rejeu local sur la branche issue de `9357eaa` avec le même banc et uniquement des exemples fictifs.

| Dernier tour | Avant | Après |
|---|---|---|
| Demande reçue sur le même sujet | Maintien | Maintien |
| Même texte attribué à « Moi » | Proposition | Proposition |
| Question reçue hors sujet | Maintien | Proposition |
| Demande citée | Proposition avec commentaire sur la question | Même conseil que sans la citation |

La relecture examine une demande directe et attribuée à l’autre. Elle vérifie un groupe nominal ou certaines formes verbales et inverse les possessifs simples. Une demande pertinente protège le détail jusque dans le filtre des variantes. Les consignes incorporées ne modifient aucune des trois sorties témoins. Aucune donnée importée n’entre dans le signal de frappe.

Ce contrôle lexical ne résout ni les références indirectes ni les questions en plusieurs phrases. Sur les situations libres, les règles distinguent toujours 0/16 paires. Inverser l’auteur des six tours 03-H n’a toujours aucun effet. Prochaine mesure sur des formulations inédites, en distinguant réponse sollicitée, contexte incertain et changement d’avis.
