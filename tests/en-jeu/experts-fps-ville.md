# Test en jeu : réglages experts, coût en FPS, préréglage actuel, compteur FPS, zones de repos, clarté, bornes

Client WoW Forever 1.60.x, Panorama actif. Avant de commencer :

```
/console scriptErrors 1
/reload
```

Aucune erreur Lua ne doit s'afficher pendant tout le parcours.

## 1. Réglages experts

1. Mode Avancé, onglet Image.
   - Attendu : « Ombres et lumière » contient Effets de calcul et Éclairage secondaire ; « Image » contient
     Densité des effets de sorts juste après « Réduire les effets de sorts » (masquées si le client ne les
     prend pas en charge). La section « Experts » (sans « console seulement ») a 5 sous-titres : Eau,
     Distances de détail, Particules, Ombres, Personnages.
   - Survol de « Réduire les effets de sorts » : plus de ligne « Aussi réglé par… », plus de coût en FPS.
2. Changer « Effets de calcul », puis ouvrir Échap > Options > Graphismes.
   - Attendu : le menu du jeu montre la même valeur.
3. Pour shadowMode, componentCompress et M2UseThreads : changer la valeur, regarder si l'effet est immédiat ou
   demande un redémarrage des graphismes (bouton Restart).
   - À noter : lesquels demandent un redémarrage.

## 2. Coût estimé en FPS

1. Survoler le libellé de SSAO.
   - Attendu : la bulle se termine par « Estimated FPS cost: high ».
2. Survoler un réglage sans coût (ex. Contraste).
   - Attendu : aucune ligne de coût.

## 3. Préréglage actuel

1. Cliquer Low.
   - Attendu : « Current: Low » à côté des boutons.
2. Changer la distance de vue.
   - Attendu : « Current: Low (modified) ».
3. Changer beaucoup de réglages à la main, loin de tout préréglage.
   - Attendu : « Current: custom ».

## 4. Compteur FPS

1. Options > « On-screen FPS counter ».
   - Attendu : compteur visible hors de la fenêtre, mis à jour deux fois par seconde.
2. Le glisser ailleurs, `/reload`.
   - Attendu : il reste à sa place.
3. Alt+Z.
   - Attendu : il se cache avec l'interface.
4. Décocher la case.
   - Attendu : il disparaît.

## 5. Zones de repos

1. Mode Selon le lieu, dehors à Hurlevent par temps clair.
   - Attendu : « Ici » indique « Zone de repos, extérieur ».
2. Entrer dans une auberge, puis dans la banque.
   - Attendu : « Zone de repos, intérieur » dans les deux.
3. Menu Règle.
   - Attendu : groupe « Zones de repos » avec les deux entrées, bulle d'aide sur chacune ; bulle avec les heures
     sur « Aube et crépuscule ».
4. Régler la zone Hurlevent elle-même (Cette zone).
   - Attendu : la règle de la zone passe avant « Zone de repos, extérieur ».

## 6. Clarté de la fenêtre

1. Onglet Ambiance, mode Avancé, Selon le lieu : choisir une règle dans le menu Règle.
   - Attendu : ses sections Image et Aspect apparaissent juste sous le menu, sans défiler.
2. Mode Jour et nuit.
   - Attendu : Jour, Nuit, puis sous-titre « Aube et heure dorée » avec deux menus (pas de vignettes).
3. Section « Ciel, bandes et mouvement ».
   - Attendu : « Teinte vivante » en première ligne.
4. Menu Filtre (mode Fixe).
   - Attendu : premier choix « Réglages ci-dessous ».
5. Bandeau « Aspect actuel » en Selon le lieu, client en allemand puis en russe.
   - Attendu : le lieu sans le moment, bouton « Modifier la règle » ; rien de tronqué.
6. Dans un donjon réglé sur un préréglage (« Ici : … » visible, onglet Image).
   - Attendu : « Les vôtres : … » à gauche au lieu de « Actuel : … ».
7. Régler « Cette sous-zone », puis « Retour à la zone ».
   - Attendu : le menu rouvre la zone si elle a ses réglages, sinon son type de zone.
8. Options > Premiers pas…
   - Attendu : bouton « Fermer » ; choisir un préréglage le change en « Appliquer » ; bulle d'aide sur chaque
     préréglage et chaque mode ; le texte cite /pano et le bouton de la minicarte.
9. Compteur FPS sur un ciel clair ou de la neige.
   - Attendu : lisible (fond sombre, contour).

## 7. Bornes des CVars (addon de test, non livré)

1. Désactiver Panorama, activer `tests/en-jeu/DetectionCheck`, `/reload`.
2. Hors combat : `/detectcheck bounds`.
   - Attendu : une ligne par CVar (min, max, valeur actuelle), puis « fini, valeurs d'origine remises ».
3. Copier toute la sortie et la donner pour fixer les bornes en dur dans Panorama.lua.

## Critère de succès

Tous les « Attendu » vérifiés, aucune erreur Lua, sortie de `/detectcheck bounds` relevée.
