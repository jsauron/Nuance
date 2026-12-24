---
name: nuance-testflight
description: Préparer, vérifier ou suivre une livraison TestFlight interne de Nuance depuis main. Distinguer une archive de contrôle d’un envoi Apple.
---

# Livraison TestFlight

Depuis la racine de Nuance, suivre [AGENTS.md](../../../AGENTS.md) et la [Definition of Done](../../../Docs/DEFINITION_OF_DONE.md) pour les étapes concernées.

1. Lire .github/workflows/testflight.yml, Docs/TEST_STRATEGY.md et Docs/TESTS.md. Identifier la révision attendue sur main et les exécutions déjà lancées. Pour une demande de préparation ou de statut, rester en lecture seule.
2. Uniquement si le lancement correspondant est demandé, utiliser le workflow Nuance TestFlight sur main. Choisir upload=false pour une archive seule. Réserver upload=true à un envoi interne autorisé. Laisser la signature dans la CI. Ne jamais extraire de secrets.
3. Contrôler le SHA du run. Pour l’envoi, exiger offline, host et keyboard en mode livraison réussis sur cette révision, sans reprise de sélection. Vérifier NuanceKeyboard.appex et NuanceQwerty.appex, la version et le numéro de build communs.
4. Suivre séparément archive, transfert et traitement Apple. Si un envoi est incertain, vérifier le build existant avant toute nouvelle tentative. Rapporter le dernier état attesté, le lien, les vérifications iPhone manquantes et tout blocage. Ne pas élargir la diffusion.
