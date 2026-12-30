# Finalisation du front iOS

[Maquettes](Product/Maquettes/README.md) · [Parcours et priorités de sécurité](Product/UX15.md) · [Critères par lot](Architecture/PLAN_IOS.md#correctifs-ux-par-lot) · [Revue native](TEST_STRATEGY.md#revue-visuelle)

L’app sert à découvrir, activer et essayer Nuance. Le parcours principal se joue dans chaque clavier. Le premier trajet à qualifier commence à la frappe et finit au retour aux touches après décision. Les mentions « présent » décrivent le code à la reprise du build 28. Toutes les lignes restent ouvertes jusqu’à la comparaison des états concernés et aux essais sur iPhone.

| Ordre | Parcours et référence | Présent ou partiel | Ce qui reste à valider ou à terminer |
| --- | --- | --- | --- |
| 1 | [UX04](Product/Maquettes/README.md#ux04) et [UX05](Product/Maquettes/README.md#ux05) · Pendant la frappe | Bandeau stable, symbole, pastilles et complétions simultanées | Lire chaque état sans dépendre de la couleur. Garder les mots tactiles. Masquer le signal sans le répéter au prochain caractère. |
| 2 | [UX06](Product/Maquettes/README.md#ux06) et [UX07](Product/Maquettes/README.md#ux07) · Relire | Conseil, origine et carte bleue si la variante passe les contrôles | Explication courte, détails à la demande, variantes utiles, absence de variante honnête. Aucun conseil contradictoire. Tester aussi une confidence à conserver. |
| 3 | [UX08](Product/Maquettes/README.md#ux08) · Utiliser la phrase | Proposition et action dans une cible, annulation conditionnelle | Un toucher sur la phrase remplace une seule sélection encore vérifiée. Sans sélection, guider. Si le champ change, refuser. Contrôler confirmation, doute, retour au clavier et resélection exacte pour annuler. |
| 4 | [UX09](Product/Maquettes/README.md#ux09) et [UX10](Product/Maquettes/README.md#ux10) · Ajouter des repères | Listes intégrées, relation, intention, texte et import volontaire | Vérifier état actif, aperçu, correction des auteurs, confirmation OCR, annulation, expiration, effacement et retour à la frappe. Distinguer essai privé et extension. |
| 5 | [UX03](Product/Maquettes/README.md#ux03), [UX11](Product/Maquettes/README.md#ux11) et [UX12](Product/Maquettes/README.md#ux12) · Saisir | Deux dispositions, accents, curseur et suggestions | Comparer positions, ponctuation, espace, globe, emoji, dictée système, rotation, gestes concurrents, corrections et retours tactiles. Mesurer pertes et doublons. |
| 6 | [UX01](Product/Maquettes/README.md#ux01) et [UX02](Product/Maquettes/README.md#ux02) · Apparence | Icônes et couleurs dynamiques | Comparer logo du clavier et marque de l’app selon chaque référence. Contrôler contraste, givre et commandes actives ou indisponibles. |
| 7 | [UX13](Product/Maquettes/README.md#ux13) et [UX14](Product/Maquettes/README.md#ux14) · Activer | Trois cartes, guide et essai | Vérifier Pro, Amitié, Crush, flèches et balayage, annulation, retour de Réglages, guide terminé ou interrompu et relance. Ne pas déduire de la fin du guide que le clavier est activé. |
| 8 | [UX15](Product/Maquettes/README.md#ux15) · Parcours complet | Scénarios automatisés partiels | Rejouer avec et sans contexte dans les trois hôtes, sur les deux dispositions, à froid puis à chaud, hors ligne sans accès complet. |

## Preuves à joindre à chaque PR concernée

Utiliser la galerie fictive du workflow **App iOS** pour les états qu’elle couvre. Elle rend le clavier hors messagerie. Compléter par les transitions et les refus. Comparer clair et sombre, petites et grandes largeurs, texte agrandi, VoiceOver, contraste renforcé et mouvements réduits selon le lot. Le rendu dans Messages ou WhatsApp exige une [recette physique](TESTS.md).

| Vue et état | SHA et environnement | Thème, largeur et texte | Rendu natif et geste | Écart, décision et suite |
| --- | --- | --- | --- | --- |
| À compléter dans la PR | | | | |
