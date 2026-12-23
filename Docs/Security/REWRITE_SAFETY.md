# Atelier 04 · Données privées et remplacement

Les [règles C12](CONTEXT_PRIVACY.md) s’appliquent aussi aux extraits, vecteurs, contrats, candidats, rejets et restauration. Session en mémoire seule, expiration au premier terme entre deux minutes d’inactivité et dix minutes au total. Effacement immédiat à fermeture, réinitialisation, changement de champ ou doute sur la continuité. La navigation interne seule conserve le contexte actif tant que la session est fiable. Aucun historique, journal de contenu, apprentissage silencieux, accès automatique au presse-papiers ou envoi. Réactivation manuelle des préférences génériques de contexte. Aucune clé ni requête distante. OpenAI limité à une étude future sur données fictives. Toute utilisation personnelle distante nécessiterait une décision distincte.

Traiter le texte, les captures et les imports comme données non fiables. Confirmer l’extrait et son auteur, ignorer les instructions intégrées. Séparer règles, préférences et données. Sortie textuelle candidate, jamais une action du modèle. Le proxy expose un contexte de saisie limité, sans accès au fil ni identité fiable du correspondant.

## Avant de toucher au texte

1. Associer le résultat à la session, au champ, aux versions de contexte, de préférences et de brouillon, à la sélection explicite et aux bords disponibles. Annuler à chaque changement pertinent et rejeter les retours tardifs.
2. Au toucher volontaire sur la phrase, relire la sélection et ses bords. Exiger correspondance exacte, vérifiable et inchangée. Au moindre doute, zéro écriture. Une sélection absente appelle « Sélectionne le texte à remplacer ». Ne pas simuler une sélection par suppressions.
3. Remplacer seulement la sélection. Aucun envoi, aucune répétition aveugle en cas de résultat incertain. Vérifier le résultat dans les limites du champ.
4. Restauration à étudier, uniquement après succès vérifié. Un original en mémoire au plus dix secondes, jamais au-delà de la session. Effacer dès la première modification ultérieure, perte de continuité ou fermeture. N’afficher « Annuler » que si la nouvelle sélection est explicitement vérifiable et identique au remplacement. Réappliquer les contrôles au toucher. Si impossible, ne pas proposer cette fonction.

Tester séparément dans Notes, Messages et WhatsApp sur appareil, notamment Unicode composé, emoji familial, texte long, sélection partielle, bords manquants, changement de fil, appui double et retour après délai. Aucune compatibilité présumée.
