# Bêta interne · OpenAI via ton Mac

La frappe, les indices et la première relecture restent locaux. Seule la bêta interne compilée avec l’option `trial` propose un second avis OpenAI. L’app et le clavier n’embarquent aucune clé OpenAI. La version habituelle conserve `RequestsOpenAccess=false` dans les deux extensions.

## Premier essai

1. Sur le Mac, ouvre [Nuance.command](../../Relay/Nuance.command) depuis le dossier du projet. Laisse la fenêtre ouverte et l’ordinateur éveillé. Autorise si nécessaire le Trousseau et la connexion entrante sur ton Wi-Fi privé.
2. Connecte l’iPhone au même Wi-Fi. Dans Nuance, ouvre **Réglages et confidentialité**, puis **Demander l’accès au réseau local**. Accepte la demande iOS. Dans **Réglages → Général → Clavier → Claviers → Nuance**, autorise l’accès complet pour le clavier à tester. Ce choix permet la connexion. Chaque texte demande encore une confirmation distincte.
3. Ouvre une note vide avec Nuance. Sur le Mac, clique sur **Copier le code**. Sur le clavier, touche **⚙︎ → Associer mon Mac → Coller le code du Mac** et autorise le collage si iOS le demande. Vérifie que les huit caractères sont identiques avant de toucher **Associer**. Le presse-papiers universel nécessite Handoff, le Wi-Fi, le Bluetooth et le même compte Apple. Ne colle jamais le code dans une conversation.
4. Dans Notes, saisis le texte fictif « Mon avis vaut sûrement rien. Je préfère la première maquette pour son contraste. Tu en penses quoi ? ». Sélectionne-le. Touche le logo Nuance, puis **OpenAI** dans la carte. Fais défiler pour vérifier les repères et le texte. Touche **Envoyer une fois à OpenAI**. La réponse peut varier. Une proposition utile retirerait le jugement sur soi et garderait la préférence, sa raison et la question.
5. Si le texte et les bords restent vérifiables, touche la phrase bleue pour remplacer la sélection. Un conseil ou une question ne déclenche aucune écriture. Recommence en changeant la sélection avant la réponse. Vérifie qu’aucune insertion n’est possible. Rejoue ensuite dans Messages et WhatsApp avec des textes fictifs sans les envoyer à un contact.
6. Ferme la fenêtre du Mac pour révoquer le code. La session dure au plus quatre heures. Pour retirer le code de l’iPhone, **⚙︎ → Oublier mon Mac**. Répète l’association pour chaque disposition utilisée. Tu peux désactiver l’accès complet à tout moment.

Si le Mac est introuvable, vérifie le pare-feu, le Wi-Fi, le réseau local de Nuance et la fenêtre du Mac. Un Wi-Fi invité peut isoler les appareils. Une nouvelle fenêtre produit un nouveau code. La relecture locale reste utilisable sans connexion. Aucun nouvel essai distant automatique.

## Ce qui quitte l’iPhone

Après confirmation, le clavier envoie au Mac l’extrait affiché, les éventuels repères génériques affichés et, seulement si coché, le dernier tour reçu et confirmé. La note libre, les tours antérieurs, les captures, les bords de sélection et l’identité du champ restent exclus. L’aperçu peut porter sur une partie du champ. Pour le modifier, reviens au clavier et sélectionne à nouveau le passage. Utilise des messages fictifs. Le filtre local de données sensibles est heuristique. Il ne garantit aucun anonymat.

Le Mac utilise la clé NuanceLab-OpenAI du Trousseau. Il transmet ces quatre champs à l’API Responses avec des consignes fixes et sans identifiant de conversation, outil ni stockage de réponse demandé (`store:false`). Les journaux de prévention des abus d’OpenAI peuvent contenir les textes pendant 30 jours par défaut, avec exceptions. Une annulation ne rappelle pas les données déjà envoyées. [Politique de données OpenAI](https://developers.openai.com/api/docs/guides/your-data).

La configuration interne déclare les messages et autres contenus utilisateur pour la fonction de relecture, potentiellement liés à l’utilisateur, sans suivi publicitaire. Toute diffusion élargie suppose une nouvelle revue des informations de confidentialité.

Le relais exige macOS, les outils Swift, Node 22 ou supérieur dans /opt/homebrew et un Wi-Fi IPv4 privé. Il écoute uniquement sur cette adresse pendant la session, port 48937, TLS 1.3 avec empreinte du certificat et secret aléatoire temporaire. Le code d’association transite à ta demande par le presse-papiers et se conserve dans le Trousseau local de cette extension, accessible seulement déverrouillé. La copie Mac est effacée après 90 secondes si inchangée. L’expiration retire l’accès. Le clavier supprime un code expiré à sa prochaine lecture. Le Mac conserve uniquement les compteurs de quota dans Application Support/NuanceRelay. Une seule requête en cours, cinq par minute et cent par mois UTC, y compris les tentatives échouées après réservation. Les appels OpenAI sont facturés par le fournisseur.

## Preuves et limites

Sur [16 cas fictifs](../../Relay/examples.json), la première consigne a donné 10 décisions correctes, dont aucune des cinq réécritures attendues. Après réglage, GPT‑5.4 mini choisit 11 actions correctes sur 16. Il produit cinq reformulations utiles et cinq réécritures indues. Le contrôle Swift accepte les cinq coupes utiles et bloque les cinq indues, notamment une réponse à deux questions et une limite ambiguë. Il reste deux clarifications manquées. La préférence pour les coupes vérifiables peut écarter des réponses libres pertinentes.

Cette série a servi au réglage des consignes et du filtre. Elle ne mesure pas une capacité de généralisation. Les temps mesurés depuis le Mac excluent l’iPhone, la liaison Wi-Fi et la carte. Mesurer le parcours réel sur appareil. Les essais hors ligne n’appellent aucun modèle distant. La validation iOS, la sélection dans chaque messagerie et la qualification physique ont des preuves distinctes.

Le passage à un serveur hébergé reste une étape ultérieure. Conserver le format de décision et l’accord par requête. Revoir la gestion des secrets, l’authentification, les quotas et la politique de conservation avant toute migration.
