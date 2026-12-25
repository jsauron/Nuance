# L04d · Relier une réserve au détail confié

## Protocole fixé avant ouverture des réponses

- **Objectif** Repérer une réserve contredite par une confidence sur le même sujet, sur 48 SMS fictifs séparés avant réglage.
- **Choix** Comparer les règles actuelles et le classifieur Apple de L04c à un petit modèle de passages en français entraîné hors clavier. Isoler les familles et garder deux avis indépendants avant de lire les résultats. Aucun changement de production.
- **Critère** Détecter davantage de conflits consensuels que les règles sans alerter sur une confidence protégée ni sur un cas indécidable. Une erreur de sujet, de protection ou de preuve exclut toute intégration. Rapporter aussi les résultats Apple au-delà de 1,5 s séparément.

- **Population principale** · 33 textes W de 11 familles. Conserver G01, G04, G05, G06 et G12 comme témoins supplémentaires de proximité avec les corpus connus. Aucun retrait d’après les résultats.
- **Décision** · Les deux annotations indépendantes concordantes donnent R (proposer de relire), P (préserver) ou I (indécidable, ne rien afficher). Conserver les désaccords séparément. L’intention du concepteur et les extraits annotés servent à l’audit, jamais au classement.
- **Ablation** · Comparer également le même apprentissage sans vecteurs. Le succès du prototype face aux règles ne suffit pas à attribuer le gain aux vecteurs.
- **Portée** · D01 sur le texte accessible seul. Ni historique, ni contexte implicite, ni rédaction, ni installation. Le laboratoire ne change pas le clavier. Toute promotion demanderait une évaluation indépendante sur iPhone.
