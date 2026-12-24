---
name: independent-review
description: Examiner en lecture seule un diff, une hypothèse ou une conception pour trouver des défauts démontrables. Les statuts GitHub relèvent de la validation de PR.
---

# Revue critique

Appliquer [AGENTS.md](../../../AGENTS.md) depuis la racine de Nuance. Utiliser exclusivement des exemples fictifs.

1. Annoncer le périmètre et la participation éventuelle à la réalisation. Si l’auteur effectue lui-même la revue, la qualifier d’auto-revue. Reconstituer les critères depuis les exigences avant de consulter les conclusions de l’auteur.
2. Comparer base et révision, y compris suppressions, configurations et tests. Suivre chaque chemin modifié jusqu’à l’effet utilisateur. Chercher un contre-exemple minimal et un témoin qui fonctionne, par exemple changement de sélection pendant une analyse.
3. Vérifier si le problème existe déjà sur la base. Reproduire avec tests isolés lorsque possible. Ne pas retoucher les attendus ni publier de commentaire externe.
4. Trier les constats par impact avec fichier et ligne, déclencheur, attendu, observé et test manquant. Distinguer défaut introduit, défaut antérieur et hypothèse. Sans constat, citer la couverture effective et les angles morts.
