# Test en jeu complet avant la release 1.11.0

Client WoW Forever 1.60.x, Panorama 1.11.0 copié dans `Interface/AddOns/Panorama` par-dessus la 1.10.1.
Ordre à suivre : la partie 1 doit être faite à la première connexion après la copie, la partie 10 (premier
lancement) en dernier, car elle demande de mettre de côté les SavedVariables.

Avant la première connexion, sauvegarder `WTF/Account/<compte>/SavedVariables/Panorama.lua` (copie à côté).

Au début de chaque session de jeu :

```
/console scriptErrors 1
/reload
```

Aucune erreur Lua ne doit s'afficher pendant tout le parcours. Noter toute erreur avec sa pile complète.

## 1. Mise à jour depuis la 1.10.1 (première connexion)

1. Se connecter.
   - Attendu : la fenêtre des nouveautés 1.11.0 s'ouvre environ 1 s après la connexion.
   - Attendu : la fenêtre de bienvenue (premier lancement) ne s'ouvre pas.
2. Fermer la fenêtre des nouveautés, `/reload`.
   - Attendu : elle ne se rouvre pas.
3. `/pano`.
   - Attendu : distance de vue, ombres, eau, caméra et ambiance identiques à la 1.10.1.
4. `/pano status`, puis `/pano diag`.
   - Attendu : aucun réglage refusé, aucun événement refusé.
5. Bouton de la minicarte et Addon Compartment.
   - Attendu : clic ouvre la fenêtre, survol affiche la bulle.

## 2. Réglages graphiques

1. Mode Avancé, onglet Image.
   - Attendu : « Ombres et lumière » contient Effets de calcul et Éclairage secondaire.
   - Attendu : « Image » contient Densité des effets de sorts juste après « Réduire les effets de sorts ».
   - Attendu : ces réglages sont masqués si le client ne les prend pas en charge.
   - Attendu : la section « Experts » (sans « console seulement ») a 5 sous-titres : Eau, Distances de
     détail, Particules, Ombres, Personnages.
2. Changer « Effets de calcul », puis ouvrir Échap > Options > Graphismes.
   - Attendu : le menu du jeu montre la même valeur.
3. Changer shadowMode, componentCompress et M2UseThreads, un à la fois.
   - À noter : lesquels s'appliquent tout de suite et lesquels demandent le bouton Restart.
4. `/reload`.
   - Attendu : les valeurs changées sont gardées.

## 3. Coût estimé en FPS

1. Survoler le libellé de SSAO.
   - Attendu : la bulle se termine par le coût estimé « élevé ».
2. Survoler Contraste, puis « Réduire les effets de sorts ».
   - Attendu : aucune ligne de coût, et plus de ligne « Aussi réglé par… » sur le second.

## 4. Préréglage actuel

1. Cliquer Bas.
   - Attendu : « Actuel : Bas » à côté des boutons.
2. Changer la distance de vue.
   - Attendu : « Actuel : Bas (modifié) ».
3. Changer beaucoup de réglages, loin de tout préréglage.
   - Attendu : « Actuel : personnalisé ».
4. Dans un donjon réglé sur un préréglage de lieu (« Ici : … » visible).
   - Attendu : « Les vôtres : … » au lieu de « Actuel : … ».
5. Bouton Annuler.
   - Attendu : les réglages d'avant reviennent.

## 5. Compteur de FPS

1. Options > « Compteur d'IPS à l'écran ».
   - Attendu : compteur visible hors de la fenêtre, fond sombre, police à contour, lisible sur la neige.
2. Le glisser ailleurs, `/reload`.
   - Attendu : il reste à sa place.
3. Alt+Z.
   - Attendu : il se cache avec l'interface.
4. Décocher la case.
   - Attendu : il disparaît.

## 6. Zones de repos, auberge et sous-zones

1. Mode Selon le lieu, dehors à Hurlevent par temps clair.
   - Attendu : « Ici » indique « Zone de repos, extérieur ».
2. Entrer dans une auberge, puis dans la banque.
   - Attendu : « Zone de repos, intérieur » dans les deux, teinte en fondu.
3. Entrer dans une maison hors ville, sans repos.
   - Attendu : lieu « Intérieur ».
4. Menu Règle.
   - Attendu : groupe « Zones de repos » avec les deux entrées et une bulle d'aide sur chacune.
5. Régler Hurlevent elle-même (Cette zone).
   - Attendu : la règle de la zone passe avant « Zone de repos, extérieur ».
6. Mode Avancé, se placer à Comté-de-l'Or (Forêt d'Elwynn), ouvrir le menu Règle.
   - Attendu : « Cette sous-zone : Comté-de-l'Or » sous « Cette zone : Forêt d'Elwynn ».
7. Choisir la sous-zone, changer la teinte.
   - Attendu : départ depuis les valeurs de la zone (ou de son biome), teinte appliquée sur place.
   - Attendu : les sections Image et Aspect de la règle apparaissent juste sous le menu, sans défiler.
8. Sortir de la sous-zone, puis revenir et rouvrir le menu.
   - Attendu : la zone revient en fondu ; la sous-zone figure dans la liste « Comté-de-l'Or · Forêt d'Elwynn ».
9. « Retour à la zone » sur la sous-zone.
   - Attendu : sa règle est retirée, la zone s'applique.
10. Entrer dans un donjon, ouvrir le menu Règle.
    - Attendu : pas de choix « Cette sous-zone ».

## 7. Aube, heure dorée et teinte vivante

1. Mode Jour et nuit, mode Avancé.
   - Attendu : sous-titre « Aube et heure dorée » avec deux menus, à « Aucune » par défaut.
2. « Teinte de l'heure dorée » = Crépuscule, intensité 100.
   - Attendu : entre 17 h et 19 h (heure du serveur), la teinte se mêle, au maximum à 18 h. Hors de
     cette plage : rien ne change.
3. `/pano status` entre 17 h et 19 h.
   - Attendu : la teinte dorée et sa part en % figurent dans la ligne.
4. Choisir un filtre du joueur sur la ligne Filtre.
   - Attendu : les lignes de l'aube et de l'heure dorée sont grisées.
5. Mode Fixe, Sépia 60 %, cocher « Teinte vivante » (première ligne de « Ciel, bandes et mouvement »).
   - Attendu : l'intensité varie lentement (cycle d'environ 40 s), sans saut.
6. `/pano filters`.
   - Attendu : pas de variation, calque caché. Refaire `/pano filters` pour les remettre.
7. Teinte à Aucune, Teinte vivante cochée.
   - Attendu : rien à l'écran, FPS stables.

## 8. Barres noires

1. Mode Avancé, Bandes noires de 0 à 15.
   - Attendu : les bandes glissent en 1,5 s.
2. Remettre 0.
   - Attendu : elles se retirent en glissant.
3. `/pano blackbars 10`, puis `/pano blackbars off`.
   - Attendu : même glissement à l'entrée et à la sortie.
4. Bandes à 0, « Bandes à l'arrivée » sur « Nouvelle zone », hauteur 10, durée 4.
   - Attendu : hauteur et durée grisées quand le menu est sur « Désactivées ».
5. Passer d'Elwynn à la Marche de l'Ouest.
   - Attendu : les bandes glissent en 1,5 s, restent 4 s, repartent en 1,5 s.
6. Entrer à Colline des Sentinelles.
   - Attendu : rien en « Nouvelle zone ». Avec « Zone et sous-zone » : les bandes arrivent.
7. « Zone et sous-zone » : longer la limite de la sous-zone plusieurs fois.
   - Attendu : bandes à la première entrée seulement.
8. Engager un combat pendant que les bandes sont là.
   - Attendu : elles repartent tout de suite.
9. Changer de zone en combat.
   - Attendu : pas de bandes.
10. Bandes fixes à 15, arrivée à 10, changer de zone.
    - Attendu : les bandes restent à 15, sans mouvement.
11. Mode Selon le lieu avec une teinte différente entre les deux zones, changer de zone.
    - Attendu : fondu de la teinte et glissement des bandes en même temps, sans saut.
12. `/reload` près d'une frontière, puis passer dans la zone voisine.
    - Attendu : les bandes arrivent dès ce premier passage.
13. Bandes à l'écran, menu remis sur « Désactivées ».
    - Attendu : elles repartent tout de suite.

## 9. Langues et manette

1. Bandeau « Look actuel » en Selon le lieu, client en allemand puis en russe.
   - Attendu : rien de tronqué, bouton « Modifier la règle » visible.
2. Avec la manette : ouvrir les menus Règle, Filtre et Bandes à l'arrivée.
   - Attendu : pas de message « blocked from an action ».

## 10. Premier lancement (en dernier)

1. Quitter le jeu. Déplacer `WTF/Account/<compte>/SavedVariables/Panorama.lua` hors du dossier.
2. Se connecter.
   - Attendu : la fenêtre « Bienvenue dans Panorama » s'ouvre, Graphismes sur « Mes réglages », Ambiance sur « Fixe ».
   - Attendu : la fenêtre des nouveautés ne s'ouvre pas en même temps.
3. Fermer avec Échap.
   - Attendu : aucun réglage ni filtre ne change.
4. `/pano`, Options > « Premiers pas… ».
   - Attendu : la fenêtre se rouvre, bouton « Fermer », bulle d'aide sur chaque préréglage et chaque mode,
     le texte cite /pano et le bouton de la minicarte.
5. Choisir Graphismes « Bas », Ambiance « Selon le lieu ».
   - Attendu : le bouton devient « Appliquer ».
6. Cliquer Appliquer.
   - Attendu : la fenêtre se ferme, préréglage Bas posé, onglet Ambiance en mode Selon le lieu.
7. Bouton Annuler de la fenêtre Panorama.
   - Attendu : un seul pas d'annulation remet les réglages graphiques et le mode d'avant.
8. Quitter le jeu et remettre le fichier `Panorama.lua` sauvegardé.

## Critère de succès

Tous les « Attendu » vérifiés, aucune erreur Lua, aucun message de blocage en manette. Les réglages qui
demandent Restart (partie 2, étape 3) sont notés.
