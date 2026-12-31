# Bêta personnelle · OpenAI sur iPhone

La clé est facultative. Sans elle ou sans accès complet, la saisie, les alertes et la relecture locale restent utilisables. L’app standard n’active pas la connexion. Le build 30 conserve son [ancien parcours Mac](ESSAI_MAC.md).

## Essai en trois étapes

1. Dans Nuance, ouvre **OpenAI et confidentialité**. Saisis une clé personnelle dédiée au projet, limitée à l’écriture sur Responses et au modèle GPT-5.4 mini. Fixe une limite de dépense chez le fournisseur. Touche **Enregistrer la clé**, puis **Tester la connexion**. Le test demande confirmation avant un appel payant sur le seul texte fictif affiché.
2. Dans **Réglages → Général → Clavier → Claviers**, active **Autoriser l’accès complet** pour la disposition Nuance choisie. Recommence pour l’autre disposition si nécessaire. Aucun Mac ni accès au réseau local n’est requis.
3. Dans Notes, saisis « C’est sans doute bête. Je propose de partir plus tôt. ». Sélectionne le texte. Touche **Nuance → OpenAI**. Vérifie l’aperçu, puis touche **Envoyer une fois à OpenAI**. Si la proposition est pertinente, touche la phrase bleue pour remplacer la sélection. Un conseil ou une question laisse le champ intact. Ne rien envoyer à un contact.

## Ce qui est partagé

Les indices automatiques restent locaux. Avec une clé configurée et l’accès complet, la carte locale est proposée sans attendre une deuxième génération Apple. Une relecture distante exige toujours un accord par aperçu. Seuls le passage affiché, les deux repères génériques éventuels et le dernier message reçu vérifié et expressément coché sont admis. Les notes libres, les captures et les autres messages restent exclus. Utiliser des exemples fictifs. Le filtrage des données sensibles ne garantit pas l’anonymat.

Nuance limite les appels à cinq par minute et cent par mois UTC sur cet appareil, test de connexion et tentatives comprises. Le Trousseau conserve des compteurs numériques distincts de la clé. Il ne contient aucun historique de conversation. L’API reçoit la clé dans l’en-tête d’authentification. Une requête HTTPS n’a ni outil, ni identifiant de conversation, ni historique et demande `store: false`. Une annulation empêche l’utilisation du résultat, sans rappeler les données déjà transmises. Les journaux de prévention des abus peuvent contenir les entrées et sorties pendant 30 jours par défaut, sous réserve d’exceptions. [Données de l’API OpenAI](https://developers.openai.com/api/docs/guides/your-data).

La clé est protégée par le Trousseau local, accessible sur cet appareil déverrouillé à l’app et aux deux claviers grâce au groupe de signature commun. Les trois cibles peuvent donc la lire lors de l’utilisation. Une compromission du client reste un risque. [OpenAI recommande un serveur](https://help.openai.com/en/articles/5112595-best-practices-for-api-key-safety). Réserver cette variante à l’essai personnel. Ne jamais partager la clé avec un tiers. **Retirer la clé** la supprime de Nuance. Révoque-la aussi chez OpenAI si elle a pu être exposée. Le presse-papiers reste sous le contrôle d’iOS.

## Critère de décision

Sur iPhone, vérifier d’abord en Wi-Fi puis en données mobiles. Rejouer la sélection dans Messages et WhatsApp. Le déplacement du curseur avant la réponse, une clé changée, le retrait de l’accès complet ou la fermeture du clavier doivent empêcher tout résultat périmé. Contrôler l’absence de perte de frappe, le délai ressenti et la préservation du sens. Tester la suppression de clé pour les deux dispositions. Si le résultat est décevant, identifier l’étape qui bloque avant d’ajouter un autre modèle ou un hébergement.
