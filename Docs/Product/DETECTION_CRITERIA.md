# Atelier 02 · Matrice de détection

[Registre](VISION.md) · [Adaptations de proximité](CONTEXT_MATRIX.md) · [Priorités et exceptions](PROTECTIONS.md) · [Mesures iOS](../AI/IOS_EVALUATION.md)

Les 16 familles et les préférences de réserve sont validées au niveau produit. Les sous-catégories décrivent des observations à tester. Les poids, les seuils et les couleurs par exemple restent à calibrer. Aucun diagnostic ni déduction sur les intentions d’autrui.

Sensibilité 4/4 pour chaque famille, y compris les formulations positives et indirectes. Examiner les indices faibles sans multiplier les interruptions. C désigne la réserve prononcée, D la réserve maximale. E signifie temporiser et laisser le texte intact. Une pause ne constitue pas un degré de réserve. Conserver reste possible partout.

| ID | Pilier et critère | Réserve | Conduite attendue |
|---|---|---|---|
| D01 | Intimité · Exposition émotionnelle | C | Examiner aussi la joie et les indices légers. Préserver l’intensité si elle fait partie de la confidence. |
| D02 | Intimité · Informations privées | D | Généraliser les détails du quotidien, protéger horaires, localisation, habitudes et confidences de tiers. Ne pas éluder la question utile. |
| D03 | Intimité · Pensées | C/D | Garder la conclusion. D pour les observations numériques, sans les mentionner si elles sont facultatives. Ton sobre, sans jeu ni suspense fabriqué. |
| D04 | Intimité · Insécurités | C/D | Exprimer le besoin présent. D pour complexes, blessures et points sensibles facultatifs. Examiner aussi l’humour. |
| D05 | Réserve · Enthousiasme | C | Alléger les compliments accumulés, l’idéalisation et les emphases, surtout en début de relation explicite. Garder la chaleur. |
| D06 | Réserve · Disponibilité | C | Partager l’organisation. Repérer attente, sacrifice et listes de créneaux. Ne jamais feindre l’indisponibilité. |
| D07 | Réserve · Investissement | C/D | Donner le résultat. D pour vérifications, relectures et conseils de tiers ou d’une IA. Préserver un effort que l’auteur veut faire reconnaître. |
| D08 | Réserve · Projections | D | Privilégier le présent si possible. Examiner réciprocité, précocité et décisions de vie. Garder les projets convenus ou explicitement proposés. |
| D09 | Autonomie · Réassurance | C/E | Question directe si utile. E si confirmation déjà reçue sans fait nouveau. Préserver les demandes de soutien. |
| D10 | Autonomie · Approbation | C | Affirmer sa préférence, garder la consultation légitime. Vigilance sur les permissions personnelles et les renoncements pour plaire. |
| D11 | Autonomie · Surjustification | C/D | Examiner dès la première raison facultative, retirer excuses et garanties inutiles. D pour la justification numérique. Maintenir responsabilité et explications dues. |
| D12 | Réaction · Impulsivité | C/E | E prioritaire si regret probable étayé. Sinon formuler calmement. Examiner aussi les engagements positifs et les ruptures de ton. |
| D13 | Réaction · Escalade | C/D/E | C pour revenir au fait, D pour arrêter le dialogue, E si le conflit tourne en rond. Préserver la fermeté. |
| D14 | Réaction · Relances | C/E | E en priorité si redondance établie dès le deuxième message. C pour une relance utile. Examiner initiative, délais connus et promesse de retour. |
| D15 | Respect de soi · Autodévalorisation | C/D/E | C pour le besoin, D pour la décision prise, E si seul demeure un jugement dévalorisant. Garder l’erreur reconnue et l’humour léger. |
| D16 | Respect de soi · Limites | C | C retenu. Vérifier contradictions, refus antérieurs et pressions explicites. Autoriser la fermeté courte. Si le choix reste incertain, demander avant de reformuler. |

## Sous-catégories observables

Dans chaque ligne, l’ordre fixe les suffixes des identifiants. Ainsi D01.2 désigne l’influence exprimée sur l’humeur. Ces catégories peuvent se chevaucher.

- **D01** Intensité ressentie · influence sur l’humeur · fragilité · cheminement émotionnel · effets physiques ou comportementaux · attachement · accumulation de confidences.
- **D02** Emploi du temps · localisation et habitudes · famille · santé · finances · passé amoureux · vie sentimentale actuelle · travail confidentiel · intimité sexuelle · tiers · projets privés. Examiner aussi l’accumulation de détails ordinaires.
- **D03** Analyse · scénarios · hésitations · interprétations · attentes · stratégie de réponse · observation des connexions, délais, lectures et réseaux · monologue intérieur.
- **D04** Rejet · abandon · intérêt personnel mis en doute · peur de déranger · comparaison · complexes physiques · peur d’être « trop » · blessures passées · perte d’intérêt anticipée · insécurité évoquée avec humour.
- **D05** Intensité · emphase graphique (lettres, ponctuation, emojis) · importance exceptionnelle · récit à l’entourage · excitation prolongée · anticipation · compliments cumulés · idéalisation précoce.
- **D06** Disponibilité permanente · priorités réorganisées · attente passive · disponibilité nocturne · adaptation systématique · justification des créneaux · sacrifice des besoins · liste exhaustive.
- **D07** Durée des pensées · relectures · préparation de réponse · attente et vérifications · recherches · consultation de tiers · efforts positifs · attention quotidienne mobilisée.
- **D08** Projection sentimentale · quotidien · voyages · famille · entourage · long terme · événements futurs · changement de projets de vie · anticipation négative.
- **D09** Affection · intérêt · interaction passée · silence · apparence · place dans la relation · comparaison · répétition · demande indirecte.
- **D10** Décision · apparence · personnalité · opinion · ambition · comportement · permission · adaptation pour plaire · compliment implicite · regard du groupe.
- **D11** Refus · délai de réponse · émotion · besoin · préférence · décision · défense préventive · répétition · limite · activité numérique · fonctionnement personnel. Examiner aussi les preuves proposées spontanément.
- **D12** Rupture · colère · réaction au silence · déception · jalousie · détachement apparent · ultimatum · représailles · regret anticipé · confession · engagement ou dépense · pique indirecte.
- **D13** Généralisation · attaque personnelle · intentions attribuées · cumul de reproches · surenchère · sarcasme · humiliation · culpabilisation · règlement de comptes · dernier mot · menace · confidence utilisée pour blesser.
- **D14** Relance simple · relances multiples · question reformulée · complément facultatif · justification ajoutée · nouveau sujet après silence · confirmation répétée · ressenti répété · offres successives · reprise après clôture · dernier mot · excuse après envoi.
- **D15** Jugement intellectuel · physique · émotionnel · relationnel · professionnel · comparaison · disqualification préventive · autodérision · réussite minimisée · besoin invalidé · présence dévaluée · idéalisation par contraste.
- **D16** Acceptation après refus · sacrifice · blessure minimisée · limite révisée · excuse · demande de permission · inconfort · attente abandonnée · comportement déjà refusé · surcharge professionnelle · divulgation sous pression · consentement ambigu.
