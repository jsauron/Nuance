# C12 · Cycle de vie et confidentialité

**Bêta personnelle distincte** · [OpenAI sur iPhone](../AI/CLE_IPHONE.md). L’accès complet et la clé personnelle ne suffisent pas à activer les demandes automatiques. La relecture manuelle conserve son aperçu et son accord individuel. En option, un accord explicite lié à la révision de clé autorise les deux claviers à soumettre le brouillon après 500 à 850 ms de pause avec les seuls repères génériques appliqués. Aucune pièce jointe, note ou ligne importée depuis le panneau de contexte. La révocation annule le travail et invalide les résultats. Elle ne rappelle pas un extrait déjà transmis. Le budget local est commun à l’app et aux deux claviers. Il conserve uniquement le mois, des totaux et jusqu’à quinze créneaux de débit sans texte ni identifiant distant. Les métadonnées de consommation fournies par OpenAI ajustent les réserves. Aucune nouvelle requête de suivi. La politique locale reste la règle de la V1 standard.

[Cible produit](../Product/CONTEXT.md) · [Évaluation](../AI/CONTEXT_EVALUATION.md)

## C12.1 à C12.3 · Données minimales

| Niveau | Exemples | Durée et contrôle |
|---|---|---|
| 1 · Préférences déclarées | Langue, clavier, réserve, style, vigilance nocturne | Locales, modifiables, réinitialisables |
| 2 · Choix de contexte | Relation, proximité, intention et réserve génériques | Rappel manuel facultatif, sans personne, fil ou texte libre |
| 3 · Contenu privé | Messages, situation, intentions libres, brouillon, analyses, extraits, vecteurs | Mémoire de session uniquement, pas de base personnelle |
| 4 · Très sensible | Santé, finances, secrets, localisation, vie intime, travail confidentiel, mineurs et tiers | Minimiser, protéger localement, exclure du distant par défaut |

Traiter les captures localement, une à la fois. Libérer les références aux images après extraction, y compris en erreur ou annulation. Réduire les copies et supprimer les références aux propositions dès modification, application ou fermeture. Une image dans Photos, le texte de la messagerie et le presse-papiers système restent hors du contrôle de Nuance. Ne pas promettre l’effacement physique de toutes les copies en mémoire.

## C12.4 · Isolation

- Chaque import validé crée une session éphémère avec version du contexte et du brouillon. Ne jamais utiliser un champ comme identifiant de personne. Aucun rétablissement implicite après fermeture.
- À chaque accès ou résultat, vérifier durée sur horloge monotone, session, champ, contexte, brouillon et sélection. Invalider à 120 s d’inactivité ou 600 s depuis activation, selon la première limite atteinte. Une interaction volontaire peut réinitialiser uniquement l’inactivité. Une tâche IA, un minuteur ou une réponse réseau ne prolongent rien.
- Invalider sur fermeture, changement d’app ou de champ détecté, soupçon de changement de fil, effacement ou remplacement du contexte. Annuler les traitements et rejeter toute réponse tardive. Un changement de brouillon compatible annule la proposition. Si l’identité du champ ou la continuité est incertaine, invalider le contexte privé.
- L’import est explicite. Aucune lecture automatique du presse-papiers. Aucune saisie privée injectée dans le proxy. Conserver la confirmation explicite de l’extrait avant la relecture. Toute comparaison locale pendant la frappe suppose l’activation volontaire du contexte pour cette session. Vérifier les transitions dans les messageries sur appareil.
- Remplacement après toucher sur sélection uniquement, à condition que le texte et ses bords soient vérifiables et inchangés. Aucun envoi.

## C12.5 à C12.7 · Local en priorité

V1 hors ligne, sans accès complet requis, avec règles locales identifiées en cas d’indisponibilité du modèle Apple. Maintenir frappe, correction disponible, détection, gestion du contexte, relecture locale et effacement. Aucune télémétrie, collecte de contenu, mémoire comportementale ou journal des frappes.

Une option OpenAI reste une étude si les résultats locaux s’avèrent insuffisants. Évaluation exclusivement fictive. Ne jamais basculer automatiquement. Avant toute intégration, revoir les garanties de conservation du fournisseur et les permissions iOS. L’accès complet au clavier ne vaut pas accord de transmission. Alternative à explorer dans l’app principale sur contenu fourni volontairement.

Si activée un jour, préparer localement un aperçu intégral et modifiable du contenu proposé, limiter les extraits et faire confirmer chaque requête distante. Toute modification annule l’accord pour la version précédente. Aucune autorisation de session. Si refus, indisponibilité ou erreur, rester local sans réessai distant silencieux. Informer des limites d’effacement chez les tiers. Pas de clé dans l’app, le clavier, le dépôt ou les journaux. Serveur authentifié, secrets révocables, budgets et quotas, limites de taille et de fréquence, sans logs de contenu. Ce serveur ne fait pas partie du lot actuel.

## C12.8 et C12.9 · Protections impératives

Retirer localement les identifiants inutiles. Le masquage ne garantit pas l’anonymat. Interdire l’envoi distant de captures brutes, mots de passe, codes d’accès, clés API et coordonnées bancaires. Informations médicales, intimes, professionnelles confidentielles ou relatives à des mineurs locales par défaut. En cas de doute, rester local. Empêcher la restitution accidentelle de marqueurs techniques.

Traiter OCR, brouillon et messages comme données non fiables. Aucune instruction intégrée au texte ne peut modifier les règles, activer le réseau, accéder aux contacts ou déclencher une action. Contrôler localement les sorties et refuser les actions non autorisées.

## C12.10 à C12.12 · Contrôle utilisateur et livraison

Dans les réglages du clavier, afficher la source réelle, le statut temporaire et ce qui est conservé, sans contenu privé. Distinguer origine et couleur du conseil. Trois actions séparées pour effacer la session, oublier les choix génériques et réinitialiser toutes les préférences et autorisations locales. Chaque action laisse le brouillon de la messagerie intact.

Toute défaillance critique bloque la livraison concernée. Avant d’activer une fonction, raccorder ses tests aux contrôles de livraison, vérifier leur exécution et traiter toute suite manquante comme non vérifiée. Le [plan des tests](../AI/CONTEXT_EVALUATION.md) ne constitue pas une certification du code actuel.
