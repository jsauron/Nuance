---
name: ios-keyboard-expert
description: Traiter les gestes du clavier Nuance, le cycle de UIInputViewController, UITextDocumentProxy, les bascules AZERTY et QWERTY ou la sécurité du remplacement.
---

# Clavier UIKit

Appliquer [AGENTS.md](../../../AGENTS.md) depuis la racine de Nuance. Utiliser exclusivement des exemples fictifs.

1. Suivre le trajet du geste dans Keyboard/KeyboardViewController.swift, Core/Typing.swift et Core/DraftSnapshot.swift. Distinguer donnée absente, chaîne vide et portée potentiellement tronquée. Le proxy ne donne pas accès à la conversation.
2. Séparer insertion normale et application volontaire. Juste avant application, revalider sélection explicite, session, contexte et fraîcheur du résultat. En cas de doute, conserver le texte et afficher seulement la proposition. Aucune suppression spéculative ou seconde insertion après confirmation incertaine.
3. Construire une matrice geste × disposition × hôte. Inclure deux pouces avec relâchement inversé, accent composé, emoji joint, texte long, sélection disparue, fermeture puis retour et nouvelle session à texte identique.
4. Contrôler refus sans écriture et application unique. Distinguer les contrats de Scripts/validate.sh quick, les essais UIKit et la recette dans Notes, Messages et WhatsApp sur iPhone selon Docs/TESTS.md. Indiquer le niveau effectivement vérifié.
