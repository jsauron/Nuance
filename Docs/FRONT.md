# Finalisation du front iOS

[Maquettes](Product/Maquettes/README.md) · [Parcours et priorités de sécurité](Product/UX15.md) · [Critères par lot](Architecture/PLAN_IOS.md#correctifs-ux-par-lot) · [Revue native](TEST_STRATEGY.md#revue-visuelle)

L’app sert à découvrir, activer et essayer Nuance. Le parcours principal se joue dans chaque clavier. Le premier trajet à qualifier commence à la frappe et finit au retour aux touches après décision. Les mentions « présent » décrivent le code à la reprise du build 28. Toutes les lignes restent ouvertes jusqu’à la comparaison des états concernés et aux essais sur iPhone.

| Ordre | Parcours et référence | Présent ou partiel | Ce qui reste à valider ou à terminer |
| --- | --- | --- | --- |
| 1 | [UX04](Product/Maquettes/README.md#ux04) et [UX05](Product/Maquettes/README.md#ux05) · Pendant la frappe | Bandeau stable, symbole, pastilles et complétions simultanées | Lire chaque état sans dépendre de la couleur. Garder les mots tactiles. Masquer le signal sans le répéter au prochain caractère. |
| 2 | [UX06](Product/Maquettes/README.md#ux06) et [UX07](Product/Maquettes/README.md#ux07) · Relire | Conseil précis pour confirmation, observation, répétition et introduction. « Pourquoi ? », passage vérifié si disponible et maintien du logo. Deux versions au plus, nommées par origine si elles sont distinctes et autorisées. | Vérifier la pertinence en situation, le maintien du logo, VoiceOver et une vraie alternative Apple. Les intitulés « Plus réservée » et « Plus proche de mes mots » supposent un classement fiable encore absent. |
| 3 | [UX08](Product/Maquettes/README.md#ux08) · Utiliser la phrase | La phrase et « Remplacer » forment une seule cible. Consigne prioritaire quand une sélection manque ou reste partielle. Retour aux touches après une insertion, annulation conditionnelle. | Vérifier sur iPhone les sélections et les bords Unicode, le refus si le champ change, la confirmation, le doute, le retour aux touches et la resélection exacte pour annuler dans les dix secondes. |
| 4 | [UX09](Product/Maquettes/README.md#ux09) et [UX10](Product/Maquettes/README.md#ux10) · Ajouter des repères | [Aperçu, ordre et auteurs](#repères-et-extrait--ux09-et-ux10) dans le clavier et l’essai | Vérifier sur appareil les deux dispositions, le collage autorisé, la lecture de captures, le geste long, VoiceOver, les changements de champ et le retour à la frappe. |
| 5 | [UX03](Product/Maquettes/README.md#ux03), [UX11](Product/Maquettes/README.md#ux11) et [UX12](Product/Maquettes/README.md#ux12) · Saisir | Deux dispositions, accents, curseur et suggestions | Comparer positions, ponctuation, espace, globe, emoji, dictée système, rotation, gestes concurrents, corrections et retours tactiles. Mesurer pertes et doublons. |
| 6 | [UX01](Product/Maquettes/README.md#ux01) et [UX02](Product/Maquettes/README.md#ux02) · Apparence | Icônes et couleurs dynamiques | Comparer logo du clavier et marque de l’app selon chaque référence. Contrôler contraste, givre et commandes actives ou indisponibles. |
| 7 | [UX13](Product/Maquettes/README.md#ux13) et [UX14](Product/Maquettes/README.md#ux14) · Activer | Trois cartes, guide et essai | Vérifier Pro, Amitié, Crush, flèches et balayage, annulation, retour de Réglages, guide terminé ou interrompu et relance. Ne pas déduire de la fin du guide que le clavier est activé. |
| 8 | [UX15](Product/Maquettes/README.md#ux15) · Parcours complet | Scénarios automatisés partiels | Rejouer avec et sans contexte dans les trois hôtes, sur les deux dispositions, à froid puis à chaud, hors ligne sans accès complet. |

## Conseil et remplacement · UX06 à UX08

- Dans le clavier, relire puis toucher la phrase bleue remplace uniquement le texte sélectionné encore vérifiable. Un changement de sélection invalide le résultat, sauf si la sélection complète un brouillon inchangé relu sans sélection. Un doute sur le retour de l’hôte ne déclenche aucune deuxième écriture.
- Dans l’essai privé, la phrase s’applique à la totalité du brouillon inchangé. L’annulation est possible tant que le texte proposé est intact et la session active. Le délai de dix secondes concerne l’extension.
- Les deux surfaces vérifient les tours confirmés avant de présenter une proposition. Avec des repères ou un échange, ne pas offrir une deuxième version calculée hors de ce contexte. En texte très agrandi, la raison précède la source. La carte reste défilable.
- Les scènes fictives de la galerie couvrent notamment le même brouillon avec réserve ou expression du ressenti, une observation, un refus, une pause, une phrase longue avec condition, les sélections absente, partielle et incertaine, le changement du champ, l’absence de confirmation et l’annulation. Le scénario du clavier isolé simule les retours de l’hôte. Les tests de saisie sur simulateur et la recette physique restent distincts.

## Preuves à joindre à chaque PR concernée

Utiliser la galerie fictive du workflow **App iOS** pour les états qu’elle couvre. Elle rend le clavier hors messagerie. Compléter par les transitions et les refus. Comparer clair et sombre, petites et grandes largeurs, texte agrandi, VoiceOver, contraste renforcé et mouvements réduits selon le lot. Le rendu dans Messages ou WhatsApp exige une [recette physique](TESTS.md).

| Vue et état | SHA et environnement | Thème, largeur et texte | Rendu natif et geste | Écart, décision et suite |
| --- | --- | --- | --- | --- |
| À compléter dans la PR | | | | |

## Repères et extrait · UX09 et UX10

- Dans le clavier, toucher le symbole à trois couches. Maintenir pour retrouver les repères. Après import, l’extrait passe en premier. Relation et intention se choisissent dans des listes intégrées. Annuler revient aux choix précédents si le brouillon correspond encore. Appliquer revient aux touches. Le rappel des repères enregistrés reste manuel.
- Dans le clavier, écrire ou coller du texte, ou copier une image puis toucher la commande de collage d’image. Dans l’essai, choisir une capture avec le sélecteur de photos. La reconnaissance locale propose du texte à relire. Vérifier et corriger les noms, les auteurs, les dates et les négations. Le clavier ne lit pas le fil de discussion.
- Une note libre sans auteur reste une note. Pour un échange attribué, vérifier tous les auteurs, du plus ancien au plus récent. Toucher la bulle du clavier pour changer l’auteur. Ouvrir les commandes avec les trois points. Dans l’essai, toucher la bulle pour modifier les repères de la ligne. Le texte se corrige aussi dans l’éditeur complet.
- Six lignes au total, 1 000 caractères par message attribué, 2 000 pour l’ensemble. Une septième ligne demande une correction du bloc. Les anciens tests du quota par auteur deviennent des vérifications des six lignes dans l’ordre, y compris quatre messages du même auteur. Un mélange avec une ligne non attribuée bloque la confirmation.
- Masquer remplace le texte dans l’aperçu. Seule la suite continue après le dernier masquage passe à la copie et à la relecture, avec avertissement en cas de rupture. Retirer une ligne corrige la transcription en la supprimant. Un auteur différent ou une citation ne peuvent pas être fusionnés avec une déclaration attribuée à quelqu’un d’autre.
- Le clavier demande de vérifier le nouvel aperçu après correction. Dans l’essai, appliquer valide les éléments affichés. Une capture périmée est écartée. La copie locale volontaire expire après deux minutes. La relecture consomme l’extrait une fois. Seuls les repères génériques peuvent être mémorisés sur demande.
- Sur un brouillon déjà transmis, « répéter mot pour mot » et « reformuler » déclenchent des décisions différentes. Une demande explicite de détail peut justifier de garder une phrase habituellement facultative. Avec « Clarifier », une date peut précéder sa condition si la modalité et le contenu sont intacts. Ces transformations locales couvrent des formes précises. Le laboratoire de fidélité reste séparé.

Les scènes natives utilisent des données fictives. Elles ne prouvent ni la qualité de l’OCR sur une conversation réelle, ni la conservation d’un brouillon dans une messagerie tierce. Pour la recette, vérifier un collage tardif après changement de champ, une capture illisible, une correction puis annulation, une réouverture sans contexte et le remplacement volontaire d’une sélection exacte.
