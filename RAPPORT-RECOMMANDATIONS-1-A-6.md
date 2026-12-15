# Rapport : recommandations 1 à 6

Comparaison de départ : Panorama face à ForeverGraphicsEnhanced 0.11.2 et GraphicsTweaks.

Les 6 recommandations sont en place. Les contrôles hors jeu passent (`lua tests/run_tests.lua` donne `ok`, le TOC est cohérent). Rien n'a encore été vérifié en jeu.

## Ce qui change pour le joueur

1. **Bornes des CVars**
   - `/detectcheck bounds`, dans l'addon de test `tests/en-jeu/DetectionCheck` (non livré), cherche par dichotomie la plage que le client accepte.
   - La recherche se fait hors combat, une CVar toutes les 0,5 s, avec un plafond par CVar.
   - Toutes les CVars sont relevées avant la passe et remises à la fin, ou dès l'entrée en combat.
   - Une simulation hors jeu confirme les trois cas : refus, valeur bornée par le moteur, pas de 0,1.
2. **11 CVars ajoutées en Experts** (`Panorama.lua`)
   - Liste : `graphicsComputeEffects`, `graphicsLightMode`, `graphicsSpellDensity`, `particleDensity`, `shadowMode`, `shadowNumCascades`, `componentTexLoadLimit`, `componentTexCacheSize`, `componentCompress`, `bodyQuota`, `M2UseThreads`.
   - Leur existence est vérifiée par wow-api (source 1.60.1.70862).
   - L'éclairage secondaire et la densité des effets de sorts sont masqués si le client dit ne pas les prendre en charge (`C_VideoOptions.IsSecondaryLightingSupported`, `C_VideoOptions.IsSpellVisualDensitySystemSupported`).
   - Depuis la revue UX : `graphicsComputeEffects` et `graphicsLightMode` sont dans « Ombres et lumière », `graphicsSpellDensity` dans « Image » juste après `spellClutter`. Les 8 autres restent dans « Experts », groupées par sous-titres.
3. **Contexte Ville** (`Ambiance.lua`)
   - Repos en extérieur, détecté par `IsResting()`.
   - Il vient après la météo et avant le type de zone.
   - Une zone que le joueur a réglée lui-même passe avant.
   - Depuis la revue UX : renommé « Zone de repos, extérieur » (et Auberge « Zone de repos, intérieur »), groupé sous « Zones de repos » dans le menu Règle.
4. **Coût FPS estimé** dans la bulle d'aide de chaque réglage coûteux : faible, moyen ou élevé. C'est une table de valeurs fixes (`NS.fpsCost`), pas une mesure. Depuis la revue UX : retiré de `spellClutter` et `lodObjectCullSize`, qui font gagner des images.
5. **Préréglage actuel** affiché à côté des boutons : « Actuel : Élevé », « Bas (modifié) » ou « personnalisé ». Depuis la revue UX : « Les vôtres : … » quand un lieu impose ses propres réglages.
6. **Compteur de FPS à l'écran** (`FpsCounter.lua`), déplaçable, activé par une case du menu Options. Caché par défaut. Sa position est gardée après `/reload`. Depuis la revue UX : fond noir à 40 % et police à contour (`GameFontHighlightOutline`).

## Fichiers modifiés

- Code : `Panorama.lua`, `Ambiance.lua`, `Options.lua`, `FpsCounter.lua` (nouveau), `Panorama.toc`.
- Traductions : les 10 fichiers de `Locale/`, 34 clés chacun.
- Tests : `tests/run_tests.lua`, `tests/en-jeu/DetectionCheck/DetectionCheck.lua`.
- Documentation : `README.md`, `DESCRIPTION.md`, `CHANGELOG.md`.

## Écarts au plan

- Le contexte **Auberge** existait déjà. Seul le contexte Ville est ajouté, sans liste d'ID de capitales : aucune API ne détecte une capitale, et `IsResting` devrait suffire. À confirmer en jeu.
- La mesure des bornes vit dans l'addon de test. Elle ne tourne pas chez les joueurs.
- `raidGraphicsLightMode` n'est pas ajouté.
- Les nouvelles CVars ne sont dans aucun préréglage : le ticket #43 n'a pas de relevé du menu natif.
- Le nombre de réglages annoncé dans `README.md` et `DESCRIPTION.md` passe de 47 à 58, parce que les tests l'exigent.

## Relecture

La relecture croisée n'a trouvé aucun bloquant. Elle a remonté 1 constat important et 6 mineurs. Les 7 sont corrigés :

- aucun test sur la table des coûts (important) ;
- documentation incomplète ;
- sonde sans plafond par CVar et sans restauration globale ;
- erreur de la sonde non affichée ;
- aucun test sur le compteur de FPS ;
- un seul réglage `supported` testé ;
- seuil de « (modifié) » non testé.

## Vérifications lancées

- `lua tests/run_tests.lua` : `ok`.
- `verifier-toc.sh` : TOC cohérents, 1 fichier, Version 1.10.1.
- `luac -p` sur `DetectionCheck.lua` et `FpsCounter.lua` : OK.
- Simulation de la dichotomie : bornes OK.
- Pas de luacheck : le projet n'a pas de `.luacheckrc`.

## Points non vérifiés

- Les noms de menu « Graphismes > Effets de calcul », « Qualité de l'éclairage » et « Densité des sorts » (`MENU_COMPUTE_EFFECTS`, `MENU_LIGHTING`) sont une traduction, pas le texte réel du client, dans les 10 langues.
- Les bornes de 8 nouvelles CVars viennent de GraphicsTweaks.
- On ne sait pas si `shadowMode`, `shadowNumCascades`, `componentCompress` ou `M2UseThreads` demandent un redémarrage.
- Le comportement du client sur une valeur hors bornes (refus ou valeur ramenée dans la plage) n'est pas vérifié.

## À tester en jeu

Parcours complet et à jour : `tests/en-jeu/experts-fps-ville.md` (sections 1 à 7). Résumé :

D'abord `/console scriptErrors 1` puis `/reload`, avec Panorama actif.

1. **Image** : Effets de calcul et Éclairage secondaire dans « Ombres et lumière », Densité des effets de sorts après « Réduire les effets de sorts », 8 lignes dans « Experts » sous 5 sous-titres. Survoler SSAO donne « Coût estimé en IPS : élevé ».
2. **Préréglages** : cliquer Bas affiche « Actuel : Bas ». Changer ensuite la distance de vue affiche « Bas (modifié) ».
3. **Compteur** : Options > Compteur d'IPS à l'écran l'affiche. Le glisser, faire `/reload` : il reste à sa place.
4. **Zones de repos** : Ambiance en mode Selon le lieu, dehors à Hurlevent par temps clair. « Ici » indique « Zone de repos, extérieur ». Dans une auberge ou la banque, « Zone de repos, intérieur ».
5. **Bornes** :
   1. Désactiver Panorama et activer DetectionCheck.
   2. Lancer `/detectcheck bounds`, hors combat.
   3. Copier la sortie, pour corriger les bornes écrites dans `Panorama.lua`.

## Suite dans l'autre session

### Regroupement en version 1.11.0

Les évolutions de cette session et celles de l'autre (`EVOLUTIONS.md` : auberge, aube et heure dorée, sous-zones, fenêtre d'accueil, bandes noires qui glissent, teinte vivante, bandes à l'arrivée, correctif manette) sont regroupées en **1.11.0** :

- `Panorama.toc` : `## Version: 1.11.0`.
- `CHANGELOG.md` : section 1.11.0 par thème (Ambiance et filtres, Réglages graphiques, Fenêtre, Corrigé).
- `WhatsNew.lua` : fenêtre « What's new » 1.11.0, textes `NEWS_*` dans les 10 langues ; l'ancien texte inutilisé « Higher slider limits » est retiré.
- `README.md`, `GUIDE.md` et ses 9 traductions, `Guide/*.lua` régénérés.
- `tests/en-jeu/experts-fps-ville.md` : parcours en jeu de ces recommandations.

### Revue UX/UI (designer, 12 constats, tous corrigés)

1. **Onglet Ambiance, mode Avancé** : la règle choisie s'affiche juste sous le menu Règle (fonction `CreateRuleSections`, en tête de liste) ; ordre Jour, Nuit, puis sous-titre « Aube et heure dorée » ; aube et heure dorée en menus, plus en grilles de vignettes.
2. **Experts** : renommée « Experts » (sans « console seulement »), 5 sous-titres (Eau, Distances de détail, Particules, Ombres, Personnages). `spellClutter` n'a plus de `menu` : le menu natif Densité des sorts écrit `graphicsSpellDensity` (vérifié par wow-api, `GraphicsOverrides.lua:20`).
3. **Zones de repos** : libellés et groupe du menu Règle, bulle d'aide avec l'ordre de priorité.
4. **Sous-zone** : bouton « Retour à la zone » (`AMBIANCE_SUBZONE_RESET`) quand la zone a ses réglages, qui la rouvre (`NS.ParentZone`).
5. **Fenêtre d'accueil** : bulle d'aide sur chaque préréglage et mode, texte qui cite `/pano` et la minicarte, bouton « Fermer » tant que rien ne change.
6. **« Les vôtres : … »** à la place de « Actuel : … » quand un lieu impose ses réglages.
7. **Bandeau « Aspect actuel »** : sans le moment de la journée, bouton « Modifier la règle ».
8. **Filtre** : « Réglages ci-dessous » partout (clé `LOOK_BASE` supprimée) ; coupure générale « effets à l'écran coupés ».
9. **Teinte vivante** en tête de la section renommée « Ciel, bandes et mouvement ».
10. **Heures** dans les bulles d'« Aube et crépuscule » et de l'heure dorée.
11. **Coût FPS** retiré de deux réglages qui font gagner des images ; compteur FPS lisible.
12. **`DESIGN.md`** à jour.

Relecture : 1 bloquant trouvé et corrigé (la règle ne s'affichait plus : test sur le titre traduit au lieu de `setting.titleKey`, avec un test de non-régression), 2 mineurs corrigés.

### Description CurseForge et images

- `DESCRIPTION.md` : version de l'utilisateur (`Panorama-CurseForge.md`), avec les 7 captures de `images/` en ligne (`raw.githubusercontent.com/dldvlpr-addons-wow/Panorama/main/images/…`), boutons shields.io (Guide, Discord, MuscaLab, Buy me a coffee `buymeacoffee.com/dldvlpr`), titres de section en texte. Corrections : « single town, camp or dungeon », « Close the window to skip setup », limites HDR et sous-zones.
- `images/` : `banner.png`, `lake-sunset.png`, `forest-blue-night.png`, `village-lantern-night.png`, `forest-green-tint.png`, `forest-purple-tint.png`, `dwarven-city.png`. Exclu de l'archive par `.pkgmeta`.
- `tests/run_tests.lua` : le contrôle du nombre de réglages et de filtres accepte « 58 graphics settings » et « 21 screen filters ».

### Publication

- Commit `e8a5d79` (« 1.11 », 59 fichiers) poussé sur `main` de `dldvlpr-addons-wow/Panorama`, sans tag : pas de release, la CI ne lance que les tests.
- `lua5.1 tests/run_tests.lua` : `ok` avant le push.
- Reste à faire : vérifier la CI dans l'onglet Actions, coller `DESCRIPTION.md` dans la page CurseForge, faire les parcours de `tests/en-jeu/`, lancer `/detectcheck bounds` et rapporter la sortie.

## Suivis

- `EVOLUTIONS.md` : l'item #2 semble déjà fait, et le fichier cite un #7 qui n'existe pas.
- CodeGraph 1.6.7 est disponible (1.6.4 installée) : `codegraph upgrade`.
