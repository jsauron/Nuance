# Finalisation du front iOS

[Maquettes](Product/Maquettes/README.md) · [Parcours et priorités de sécurité](Product/UX15.md) · [Critères par lot](Architecture/PLAN_IOS.md#correctifs-ux-par-lot) · [Revue native](TEST_STRATEGY.md#revue-visuelle)

L’app sert à découvrir, activer et essayer Nuance. Le parcours principal se joue dans chaque clavier. Le premier trajet à qualifier commence à la frappe et finit au retour aux touches après décision. Les mentions « présent » décrivent le code à la reprise du build 28. Toutes les lignes restent ouvertes jusqu’à la comparaison des états concernés et aux essais sur iPhone.

| Ordre | Parcours et référence | Présent ou partiel | Ce qui reste à valider ou à terminer |
| --- | --- | --- | --- |
| 1 | [UX04](Product/Maquettes/README.md#ux04) et [UX05](Product/Maquettes/README.md#ux05) · Pendant la frappe | Bandeau stable, symbole, pastilles et complétions simultanées | Lire chaque état sans dépendre de la couleur. Garder les mots tactiles. Masquer le signal sans le répéter au prochain caractère. |
| 2 | [UX06](Product/Maquettes/README.md#ux06) et [UX07](Product/Maquettes/README.md#ux07) · Relire | Conseil précis pour confirmation, observation, répétition et introduction. « Pourquoi ? », passage vérifié si disponible et maintien du logo. Deux versions au plus, nommées par origine si elles sont distinctes et autorisées. | Vérifier la pertinence en situation, le maintien du logo, VoiceOver et une vraie alternative Apple. Les intitulés « Plus réservée » et « Plus proche de mes mots » supposent un classement fiable encore absent. |
| 3 | [UX08](Product/Maquettes/README.md#ux08) · Utiliser la phrase | La phrase et « Remplacer » forment une seule cible. Consigne prioritaire quand une sélection manque ou reste partielle. Retour aux touches après une insertion, annulation conditionnelle. | Vérifier sur iPhone les sélections et les bords Unicode, le refus si le champ change, la confirmation, le doute, le retour aux touches et la resélection exacte pour annuler dans les dix secondes. |
| 4 | [UX09](Product/Maquettes/README.md#ux09) et [UX10](Product/Maquettes/README.md#ux10) · Ajouter des repères | Listes intégrées, relation, intention, texte et import volontaire | Vérifier état actif, aperçu, correction des auteurs, confirmation OCR, annulation, expiration, effacement et retour à la frappe. Distinguer essai privé et extension. |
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
