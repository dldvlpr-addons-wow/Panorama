# Test en jeu : auberge, sous-zones, aube et heure dorée, teinte vivante, barres animées, bandes à l'arrivée, choix guidé

Client WoW Forever 1.60.x. Avant de commencer :

```
/console scriptErrors 1
/reload
```

Aucune erreur Lua ne doit s'afficher pendant tout le parcours.

## 1. Choix guidé (premier lancement)

1. Quitter le jeu. Renommer `WTF/Account/<compte>/SavedVariables/Panorama.lua` (sauvegarde).
2. Lancer le jeu, se connecter.
   - Attendu : la fenêtre « Welcome to Panorama » s'ouvre, Graphics sur « My settings », Ambiance sur « Fixed ».
3. Fermer avec la croix ou Échap.
   - Attendu : aucun réglage ni filtre ne change.
4. `/pano`, menu Options > « Getting started… ».
   - Attendu : la fenêtre se rouvre.
5. Choisir Graphics « Low », Ambiance « By place », cliquer Apply.
   - Attendu : la fenêtre se ferme, préréglage Low posé, onglet Ambiance en mode By place.
6. Bouton Annuler de la fenêtre Panorama.
   - Attendu : un seul pas d'annulation remet à la fois les réglages graphiques et le mode d'avant.
7. Avec la manette : rouvrir la fenêtre, ouvrir les deux menus.
   - Attendu : pas de message « blocked from an action ».
8. Remettre le fichier `Panorama.lua` sauvegardé (jeu quitté).

## 2. Auberge

1. Mode By place. Entrer dans une auberge (icône de repos sur le portrait).
   - Attendu : `/pano status` indique le lieu « Inn ». La teinte chaude s'applique en fondu.
2. Sortir dans la ville (toujours en repos, dehors).
   - Attendu : lieu de la météo ou du type de zone, pas « Inn ».
3. Entrer dans une maison qui n'est pas une auberge.
   - Attendu : lieu « Indoors ».

## 3. Sous-zones

1. Mode By place, mode Avancé. Se placer dans une sous-zone nommée (ex. Goldshire en Elwynn).
2. Ouvrir le menu Rule.
   - Attendu : « This subzone: Goldshire » sous « This zone: Elwynn Forest ».
3. Choisir cette sous-zone, changer la teinte.
   - Attendu : départ depuis les valeurs de la zone si elle a sa règle, sinon depuis son biome. La teinte s'applique sur place.
4. Sortir de la sous-zone.
   - Attendu : la règle de la zone (ou du biome) revient, en fondu.
5. Revenir, rouvrir le menu.
   - Attendu : la sous-zone réglée figure dans la liste « Goldshire · Elwynn Forest » une fois sortie, triée par nom avec les zones.
6. « Back to zone type » sur la sous-zone.
   - Attendu : sa règle est retirée, la zone s'applique.
7. Entrer dans un donjon.
   - Attendu : pas de choix « This subzone ».

## 4. Aube et heure dorée

1. Mode Day and night, mode Avancé.
   - Attendu : lignes « Dawn tint », « Golden hour tint » et leurs intensités, à « None » par défaut.
2. Choisir Golden hour tint = Dusk, intensité 100.
   - Attendu : entre 17 h et 19 h (heure du serveur, `/pano status`), la teinte se mêle, maximum à 18 h. Hors de cette plage : rien ne change.
3. `/pano status` entre 17 h et 19 h.
   - Attendu : la teinte dorée et sa part en % figurent dans la ligne.
4. Choisir un filtre du joueur sur la ligne Filter.
   - Attendu : les lignes de l'aube et de l'heure dorée sont grisées (remplacées par le filtre).

## 5. Teinte vivante

1. Une teinte active (Fixed, Sepia 60 %). Cocher « Living tint ».
   - Attendu : l'intensité varie lentement (cycle d'environ 40 s), sans saut.
2. `/pano filters` (filtres coupés).
   - Attendu : pas de variation, calque caché.
3. Teinte à None, Living tint coché.
   - Attendu : rien à l'écran, pas de coût (OnUpdate coupé : `/framestack` n'est pas utile ici, contrôler les FPS stables).

## 6. Barres noires animées

1. Advanced, Black bars de 0 à 15.
   - Attendu : les bandes glissent en 1,5 s.
2. Remettre 0.
   - Attendu : elles se retirent en glissant, puis le calque se cache.
3. `/pano blackbars 10`.
   - Attendu : même glissement.

## 7. Bandes à l'arrivée

1. Advanced, Black bars à 0. « Bars on arrival » sur « New zone », hauteur 10, durée 4.
   - Attendu : hauteur et durée grisées quand le menu est sur « Off ».
2. Passer d'une zone à une autre (Elwynn vers Westfall).
   - Attendu : les bandes glissent en 1,5 s, restent 4 s, repartent en 1,5 s.
3. Entrer dans une sous-zone nommée (Sentinel Hill).
   - Attendu : rien en « New zone ». Avec « Zone and subzone » : les bandes arrivent.
4. Engager un combat pendant que les bandes sont là.
   - Attendu : elles repartent tout de suite.
5. Changer de zone en combat (monture volante, combat en cours).
   - Attendu : pas de bandes.
6. Black bars fixes à 15, arrivée à 10, changer de zone.
   - Attendu : les bandes restent à 15, sans mouvement.
7. Mode By place avec un changement de teinte entre les deux zones.
   - Attendu : teinte en fondu et bandes qui glissent en même temps, sans saut.
8. « Zone and subzone » : longer la limite d'une sous-zone (sortir et rentrer plusieurs fois).
   - Attendu : bandes à la première entrée seulement, pas à chaque passage.
9. Bandes à l'écran, menu remis sur « Off ».
   - Attendu : elles repartent tout de suite. Survol de la hauteur grisée : « Bars on arrival » nommé comme raison.
10. `/reload` près d'une frontière, puis passer directement dans la zone voisine.
   - Attendu : les bandes arrivent dès ce premier passage.

## Critère de succès

Tous les « Attendu » vérifiés, aucune erreur Lua, aucun message de blocage en manette.
