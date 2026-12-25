# Maquettes de référence · UX01 à UX15

Pour chaque lot, ouvrir les vues concernées avant développement et les comparer au rendu natif avant revue. [Plan des correctifs](../../Architecture/PLAN_IOS.md#correctifs-ux-par-lot) · [Parcours UX15](../UX15.md) · [Preuves attendues](../../TEST_STRATEGY.md#revue-visuelle)

Ces 35 vues fixes proviennent des prototypes HTML d’atelier, avec des échanges fictifs. Cliquer sur une vue pour l’agrandir. Chaque vue fait référence pour le sujet indiqué. Les éléments de messagerie, commandes de simulation et sélecteurs de variantes restent hors du produit. Les captures de simulateur et l’animation du README servent à d’autres usages.

En cas de divergence, appliquer les décisions précisées ci-dessous et les [protections produit](../PROTECTIONS.md). Signaler tout autre conflit pour arbitrage avant de modifier la cible.

## UX01

**Verre bleu · A** · Ligne claire et profondeur du bleu. Les [guillemets bleus](../../../App/Assets.xcassets/NuanceMark.imageset/Mark.png) identifient l’app. Dans le bandeau des deux claviers, le bouton de relecture reprend la bulle blanche à deux traits sur disque bleu de [UX05 D](#ux05).

| verre |
|---|
| [![UX01 · verre](01-verre.png)](01-verre.png) |

## UX02

**Matières** · Givre bleuté en clair, touches Cristal et Saphir atténué de nuit. Suivre le thème système.

| givre | cristal | saphir |
|---|---|---|
| [![UX02 · givre](02-givre.png)](02-givre.png) | [![UX02 · cristal](02-cristal.png)](02-cristal.png) | [![UX02 · saphir](02-saphir.png)](02-saphir.png) |

## UX03

**Disposition** · Repères de frappe uniquement. Bascule et dictée via iOS. Exclure le micro simulé du prototype.

| azerty | qwerty |
|---|---|
| [![UX03 · azerty](03-azerty.png)](03-azerty.png) | [![UX03 · qwerty](03-qwerty.png)](03-qwerty.png) |

## UX04

**Bandeau · C** · Référence de composition pour les vues suivantes. Les suggestions disponibles restent utilisables pendant un signal.

| c |
|---|
| [![UX04 · c](04-c.png)](04-c.png) |

## UX05

**Alertes · D** · Référence des quatre états du logo. La pastille porte le signal. Quand les mots suggérés occupent la place de la question, un libellé court au-dessus des mots rend aussi l’alerte lisible sans distinguer les couleurs. Les cibles tactiles des mots gardent leur hauteur.

| d |
|---|
| [![UX05 · d](05-d.png)](05-d.png) |

## UX06

**Conseil progressif** · Pour UX06 et UX07, une erreur d’indexation du prototype a été corrigée au rendu pour afficher les conseils entiers au lieu d’une seule lettre.

| observation | reserve | confidence |
|---|---|---|
| [![UX06 · observation](06-observation.png)](06-observation.png) | [![UX06 · reserve](06-reserve.png)](06-reserve.png) | [![UX06 · confidence](06-confidence.png)](06-confidence.png) |

| refus |
|---|
| [![UX06 · refus](06-refus.png)](06-refus.png) |

## UX07

**Intention et variantes** · Comparer le sens de la proposition au brouillon. Conserver les limites et les confidences choisies.

| invitation | limite | condition |
|---|---|---|
| [![UX07 · invitation](07-invitation.png)](07-invitation.png) | [![UX07 · limite](07-limite.png)](07-limite.png) | [![UX07 · condition](07-condition.png)](07-condition.png) |

| deception |
|---|
| [![UX07 · deception](07-deception.png)](07-deception.png) |

## UX08

**Remplacement** · Les états incertains incluent le scénario avant le toucher. Suivre la [matrice de sécurité](../UX15.md#remplacement-dans-un-vrai-champ--ux08) pour la suite et pour Annuler.

| selection | absente | modifie |
|---|---|---|
| [![UX08 · selection](08-selection.png)](08-selection.png) | [![UX08 · absente](08-absente.png)](08-absente.png) | [![UX08 · modifie](08-modifie.png)](08-modifie.png) |

| incertain | non-confirme | confirme |
|---|---|---|
| [![UX08 · incertain](08-incertain.png)](08-incertain.png) | [![UX08 · non-confirme](08-non-confirme.png)](08-non-confirme.png) | [![UX08 · confirme](08-confirme.png)](08-confirme.png) |

| annuler |
|---|
| [![UX08 · annuler](08-annuler.png)](08-annuler.png) |

## UX09

**Repères · B** · Le symbole à trois couches remplace la bulle des autres vues. Les listes sont intégrées au clavier.

| reperes | relations | intentions |
|---|---|---|
| [![UX09 · reperes](09-reperes.png)](09-reperes.png) | [![UX09 · relations](09-relations.png)](09-relations.png) | [![UX09 · intentions](09-intentions.png)](09-intentions.png) |

## UX10

**Import volontaire** · Aperçu et édition issus de la seconde version du prototype de contexte. Pour UX09 et UX10, conserver deux sorties explicites, « Annuler » et « Appliquer le contexte », même si une vue en montre une seule.

| apercu | edition |
|---|---|
| [![UX10 · apercu](10-apercu.png)](10-apercu.png) | [![UX10 · edition](10-edition.png)](10-edition.png) |

## UX11

**Aide à la frappe** · Utiliser le bandeau [UX04 C](#ux04), les alertes [UX05 D](#ux05) et les gestes [UX12](#ux12). Les règles de correction figurent dans le plan L02.

## UX12

**Gestes** · Comparer la position des accents et le passage au curseur. Mesurer les retours tactiles sur appareil.

| gestes | accents | curseur |
|---|---|---|
| [![UX12 · gestes](12-gestes.png)](12-gestes.png) | [![UX12 · accents](12-accents.png)](12-accents.png) | [![UX12 · curseur](12-curseur.png)](12-curseur.png) |

## UX13

**Accueil** · Trois cartes de la version avec guide. Les exemples sont préécrits.

| pro | amitie | crush |
|---|---|---|
| [![UX13 · pro](13-pro.png)](13-pro.png) | [![UX13 · amitie](13-amitie.png)](13-amitie.png) | [![UX13 · crush](13-crush.png)](13-crush.png) |

## UX14

**Activation** · Trois étapes. Le parcours final [UX15](../UX15.md) retient « Terminé » puis « Essayer Nuance » depuis l’accueil.

| guide |
|---|
| [![UX14 · guide](14-guide.png)](14-guide.png) |

## UX15

**Parcours complet** · Rejouer [accueil](#ux13) → [guide](#ux14) → [frappe](#ux03) → [signal](#ux05) → [conseil](#ux06) → [remplacement](#ux08), puis recommencer avec [contexte](#ux09) et [import](#ux10). UX11 et UX15 réutilisent les vues des autres ateliers.
