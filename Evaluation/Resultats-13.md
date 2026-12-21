# Nuance 1.0 (13) — résultats

Le commit 6952ec4 a été archivé, signé et envoyé au groupe interne. Les deux interrupteurs iOS ont été activés et le test a saisi une lettre dans Essai privé sur simulateur. Les 17 tests unitaires sont passés. Aucun résultat sur iPhone physique, WhatsApp et Messages à ce stade.

## Corpus de développement sur Mac

- Règles locales après ajustement sur ce corpus : 200 catégories attendues sur 200. Les 44 contrôles Swift sont passés.
- Apple Foundation Models : 64 brouillons sous le seuil, 21 classifications indisponibles ou invalides, 115 exploitables. Parmi les 115, 67 catégories correctes, 10 fausses alertes, 36 omissions, 2 erreurs de catégorie.
- Conseils détaillés : 140 réponses Apple et 60 replis sur les règles. Les compteurs de classification ne mesurent pas la qualité des reformulations.
- Ces exemples ont servi à ajuster le moteur. Il faudra une série indépendante pour évaluer la généralisation.

## Correctif après distribution

La relecture automatique ne remplace plus un signal local et laisse tranquilles les limites identifiées, les confidences choisies et les phrases simples courtes. L’analyse volontaire reste accessible. Sur les données du premier passage, le filtre écarte les 48 erreurs observées et conserve 20 brouillons admissibles à l’IA automatique sur 200. Ce rejeu ne mesure ni la qualité de nouvelles générations ni les alertes qu’un filtre plus strict peut manquer sur d’autres textes.

- [Compilation iPhone](https://github.com/jsauron/Nuance/actions/runs/50693368892)
- [Simulateur](https://github.com/jsauron/Nuance/actions/runs/50695818249)
- [TestFlight](https://github.com/jsauron/Nuance/actions/runs/50697023827)
