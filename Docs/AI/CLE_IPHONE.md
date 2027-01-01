# Bêta personnelle · OpenAI sur iPhone

La clé est facultative. Sans elle ou sans accès complet, la saisie, les alertes et la relecture locale restent utilisables. L’app standard n’active pas la connexion. Le build 30 conserve son [ancien parcours Mac](ESSAI_MAC.md).

## Activer la relecture automatique

1. Dans Nuance, ouvre **OpenAI et confidentialité**. Si nécessaire, saisis ta clé dédiée et touche **Enregistrer la clé**. Elle doit autoriser Responses et GPT-5.4 mini. Le test de connexion est facultatif et payant. Fixe un plafond de dépenses chez le fournisseur.
2. Active **Analyse automatique OpenAI** et choisis **Autoriser et activer**. L’option démarre désactivée, y compris après la mise à jour du build 31. Le choix concerne les deux dispositions et toutes les apps où elles sont utilisées avec l’accès complet.
3. Dans **Réglages → Général → Clavier → Claviers**, active **Autoriser l’accès complet** pour chaque disposition Nuance souhaitée. Reviens dans Notes, sélectionne Nuance avec le globe et vérifie la présence du bouton de pause **OpenAI**. Aucun Mac nécessaire.
4. Écris un brouillon fictif, par exemple « C’est sans doute bête. Je propose de partir plus tôt. » et marque une pause. Une proposition utile apparaît au-dessus des touches. Pour remplacer le texte, sélectionne le brouillon entier et touche la proposition bleue. Si le texte proposé dépasse le bandeau, ouvre-le pour le relire intégralement. Une réponse peut aussi recommander de garder le texte, poser une question ou suggérer une pause. Aucune modification automatique.
5. Pour arrêter les envois automatiques, touche la pause **OpenAI** dans le clavier ou désactive le réglage dans Nuance. La réactivation passe par l’app. Le changement ou le retrait de la clé invalide l’accord. Après réinstallation, ouvrir l’app avant de réactiver les claviers, le Trousseau pouvant survivre à la désinstallation.

## Ce qui est partagé

**Automatique**. Après une modification avec Nuance et 500 ms de pause, le texte visible du brouillon en fin de saisie peut partir vers OpenAI, même si tu ne l’envoies jamais à ton interlocuteur. Cela peut inclure du texte déjà présent ou collé dans le champ puis modifié. La simple ouverture du clavier, une sélection ou l’import d’un contexte ne lancent aucun appel. Seuls les repères génériques relation et intention appliqués peuvent accompagner le texte. Aucun message reçu, note libre ou capture du panneau Contexte ne s’y ajoute. Les filtres privilégient le français et l’anglais en caractères latins. Ils peuvent écarter des textes ordinaires et laisser passer des données sensibles. Suspends l’analyse avant de saisir un secret.

Les règles locales restent actives pendant la frappe. La demande distante n’attend aucune analyse Apple. Une nouvelle frappe annule le travail précédent. Nuance ignore les réponses dépassant le délai de 2,5 s ou devenues obsolètes. Le délai de 500 ms déclenche la vérification et ne garantit aucun délai de réponse. Le bandeau est temporaire. Seule la sélection explicite, inchangée et vérifiable permet une insertion. Si le champ ou les bords ne sont pas vérifiables, relis la proposition sans modifier l’original.

**Manuel**. Comme dans le build 31, touche le logo Nuance puis **OpenAI**, vérifie l’aperçu et choisis **Envoyer une fois à OpenAI**. Dans ce parcours uniquement, tu peux cocher le dernier message reçu attribué et vérifié. Le test de connexion de l’app demande aussi un accord individuel, sur une phrase fictive affichée.

Nuance limite les appels à cinq par minute et cent par mois UTC sur cet appareil, test de connexion et tentatives comprises. Le Trousseau conserve des compteurs numériques distincts de la clé. Il ne contient aucun historique de conversation. L’API reçoit la clé dans l’en-tête d’authentification. Une requête HTTPS n’a ni outil, ni identifiant de conversation, ni historique et demande `store: false`. Une annulation empêche l’utilisation du résultat, sans rappeler les données déjà transmises. Les journaux de prévention des abus peuvent contenir les entrées et sorties pendant 30 jours par défaut, sous réserve d’exceptions. [Données de l’API OpenAI](https://developers.openai.com/api/docs/guides/your-data).

La clé est protégée par le Trousseau local, accessible sur cet appareil déverrouillé à l’app et aux deux claviers grâce au groupe de signature commun. Les trois cibles peuvent donc la lire lors de l’utilisation. Une compromission du client reste un risque. [OpenAI recommande un serveur](https://help.openai.com/en/articles/5112595-best-practices-for-api-key-safety). Réserver cette variante à l’essai personnel. Ne jamais partager la clé avec un tiers. **Retirer la clé** la supprime de Nuance. Révoque-la aussi chez OpenAI si elle a pu être exposée. Le presse-papiers reste sous le contrôle d’iOS.

## Critère de décision

Sur iPhone, vérifier d’abord en Wi-Fi puis en données mobiles. Rejouer la sélection dans Messages et WhatsApp. Le déplacement du curseur avant la réponse, une clé changée, le retrait de l’accès complet ou la fermeture du clavier doivent empêcher tout résultat périmé. Contrôler l’absence de perte de frappe, le délai ressenti et la préservation du sens. Tester la suppression de clé pour les deux dispositions. Si le résultat est décevant, identifier l’étape qui bloque avant d’ajouter un autre modèle ou un hébergement.
