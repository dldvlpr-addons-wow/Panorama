# Test en jeu : menus déroulants sans Blizzard_Menu (interface manette, WoW Forever)

But : vérifier que les menus de Panorama (`DropdownMenu.lua`) ne déclenchent plus
« Panorama has been blocked from an action only available to the Blizzard UI » en mode manette,
que la manette les parcourt, et que leur comportement à la souris est inchangé.

Origine : rapport CurseForge (Ryklin, boodle86639) : erreur à chaque ouverture d'un menu déroulant
des options en mode manette. Cause : un menu Blizzard ouvert par un addon pose les raccourcis de la
manette (`SetOverrideBindingClick`) depuis du code contaminé
(`FrameControlsManager.lua:248` → `MenuProxyMixin:FocusGamepad` → `PromptedBindingFooter`).

Tant que ce test n'est pas passé, le CHANGELOG (« Unreleased ») promet un correctif non vérifié.

## Préparation

1. Client WoW Forever, Panorama de cette version dans `Interface/AddOns/Panorama/`.
   Relever le build (écran de connexion ou `/dump GetBuildInfo()`).
2. Désactiver BugSack/BugGrabber ou les garder pour lire les erreurs ; aucun autre addon qui
   touche aux menus ou à la manette (ConsolePort, etc.).
3. Activer le journal de contamination : `/console taintLog 1`, puis `/reload`.
   Le journal s'écrit dans `<client>/Logs/taint.log`.
4. Brancher une manette et passer l'interface en mode manette (options du jeu, Manette).

## Étapes en mode manette

Pour chaque menu : l'ouvrir avec la manette (bouton A sur le menu), naviguer dans la liste à la
croix directionnelle, choisir une ligne avec A.

1. `/pano`, onglet Image : menu **Mes préréglages**.
   - Choisir un préréglage du joueur s'il y en a.
   - Ouvrir le sous-menu **Supprimer** : la liste montre une ligne de retour en tête ;
     la choisir revient au niveau précédent. Ne rien supprimer (ou Annuler la confirmation).
2. Onglet Ambiance : menu **Mode** (Fixe, Jour et nuit, Selon le lieu). Changer de mode puis
   revenir au mode d'origine.
3. Onglet Ambiance, mode Fixe ou Jour et nuit : menu **Filtre** (Base et filtres du joueur).
4. Onglet Ambiance, mode Selon le lieu : menu de la **règle modifiée**.
   - Zone courante, zones réglées, moments du jour.
   - **Toutes les zones** → un continent → une zone : la liste défile (plus de 320 de haut).
   - Retour deux fois jusqu'à la racine.
5. Onglet Mes filtres : menu du **filtre ouvert**.
6. Section Experts (mode Avancé) : un réglage à valeur nommée, par exemple **Faible latence**.
7. En-tête : menu **Options**.
   - Sous-menu **Langue** : ouvrir puis revenir, ne rien choisir (un choix recharge l'interface).
   - Cocher puis décocher **Appliquer à la connexion** : la liste reste ouverte, la coche suit.
   - Survoler une ligne : son infobulle s'affiche.
8. Bouton de la minimap, clic droit (curseur de la manette) : préréglages, Annuler, Rétablir,
   Redémarrer le moteur graphique. Choisir un préréglage puis Annuler par `/pano`.

## Étapes à la souris (mode manette désactivé)

Reprendre les étapes 1 à 8 à la souris, puis vérifier :

- Clic hors de la liste : elle se ferme. Clic sur le bouton du menu ouvert : elle se ferme.
- Ouvrir un menu puis un autre : le premier se ferme.
- Échap avec une liste ouverte : la liste se ferme, la fenêtre Panorama reste ouverte.
- Fermer la fenêtre Panorama (croix) avec une liste ouverte, puis rouvrir `/pano` :
  aucune liste ne réapparaît.
- Changer de zone avec le menu de la règle ouvert : le libellé « Cette zone » suit.
- Le texte de chaque bouton montre le choix en cours ; Mes préréglages montre son titre quand
  aucun préréglage du joueur n'est reconnu ; Options montre toujours « Options ».
- Un bouton de menu grisé (réglage indisponible) ne s'ouvre pas.

## Résultat

- **Réussi** :
  - aucune fenêtre « Panorama has been blocked… » pendant tout le test, en mode manette comme à
    la souris ;
  - aucune ligne `Panorama` liée à `SetOverrideBinding`, `SetOverrideBindingClick` ou
    `SetPreferredGamepadInteractTarget` dans `Logs/taint.log` ;
  - la croix directionnelle atteint chaque ligne des listes, A choisit, et chaque choix est
    appliqué (bouton du menu et réglage du jeu à jour).
- **Échec, message encore affiché** : noter le menu et l'action, joindre la fin de
  `Logs/taint.log` (les lignes avant `ADDON_ACTION_BLOCKED` donnent l'appel bloqué).
- **Échec, croix directionnelle qui n'entre pas dans la liste** : le message a disparu mais la
  liste doit encore être signalée au système de focus de la manette (comme l'a fait DeckHand).
  Noter si la liste devient accessible après fermeture et réouverture de `/pano`.

Après le test : `/console taintLog 0`.

## Comportements voulus (pas des défauts)

- Le bouton affiche le premier choix coché, pas la liste de tous les choix cochés.
- Plus de son à l'ouverture et à la fermeture des menus.
- En combat, Échap ferme aussi la fenêtre (`SetPropagateKeyboardInput` y est interdit).
- À la manette, B ferme toute la fenêtre Panorama, pas seulement la liste.
