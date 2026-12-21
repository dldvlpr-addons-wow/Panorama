# Test en jeu : refonte de l'onglet Image, onglet Caméra, brouillard

> **Historique.** Plan joué avant la réorganisation des sections et le retrait du brouillard de test :
> l'ordre des sections, les noms et la partie 7 décrits ici ne correspondent plus à l'addon.

Client WoW Forever 1.60.x, en français, Panorama de la copie de travail (après la 1.11.0).
Issue de départ : le brouillard ne se coupe pas, son curseur clignote puis revient, et le HDR ne tient pas
après un redémarrage.

Avant la première connexion, sauvegarder `WTF/Account/<compte>/SavedVariables/Panorama.lua` (copie à côté).

Au début de chaque session de jeu :

```
/console scriptErrors 1
/reload
```

Aucune erreur Lua ne doit s'afficher pendant tout le parcours. Noter toute erreur avec sa pile complète.

Relever le build une fois, pour les notes : `/dump GetBuildInfo()`.

## 0. Avant de toucher à quoi que ce soit

1. `/pano diag`.
   - Attendu : aucun réglage refusé.
2. Noter les valeurs de départ :
   ```
   /dump C_CVar.GetCVar("volumeFog"), C_CVar.GetCVar("volumeFogLevel")
   /dump C_CVar.GetCVar("ClientSettings_VolumeFog"), C_CVar.GetCVar("volumeFogInterior"), C_CVar.GetCVar("gxMTVolFog")
   /dump C_CVar.GetCVar("HDROutput"), C_CVar.GetCVar("useHDRPeakBrightness"), C_CVar.GetCVar("HDRPeakBrightness")
   ```
   - Attendu : `ClientSettings_VolumeFog` vide (`""`), `volumeFogInterior` et `gxMTVolFog` à `"1"`.

## 1. Onglet Image : une section ouverte à la fois (mode Avancé)

1. `/pano`, mode Avancé, onglet Image.
   - Attendu : sections dans l'ordre Distance d'affichage, Végétation et détails, Ombres et lumière,
     Environnement, Rendu, Effets, Experts.
   - Attendu : seule « Distance d'affichage » est ouverte (icône moins), les autres sont fermées (icône plus).
2. Cliquer sur le titre « Ombres et lumière ».
   - Attendu : « Ombres et lumière » s'ouvre, « Distance d'affichage » se ferme, la liste remonte en haut.
3. Recliquer sur « Ombres et lumière ».
   - Attendu : toutes les sections sont fermées.
4. Ouvrir « Experts ».
   - Attendu : elle s'ouvre seule, comme les autres. Sous-titres Eau, Distances de détail, Particules,
     Ombres, Personnages, Brouillard (test).
5. Ouvrir « Rendu », `/reload`, rouvrir `/pano`.
   - Attendu : « Rendu » est toujours la section ouverte.
6. Fermer toutes les sections, `/reload`, rouvrir `/pano`.
   - Attendu : toutes restent fermées.
7. Taper « ombre » dans la recherche.
   - Attendu : toutes les sections qui contiennent le mot sont dépliées, icônes plus et moins cachées, un
     clic sur un titre ne fait rien.
8. Effacer la recherche.
   - Attendu : retour à la section ouverte avant la recherche.
9. Changer un réglage d'une section, puis fermer cette section.
   - Attendu : le titre fermé affiche « 1 modifiés » (ou plus).

## 2. Rendu et Effets

1. Ouvrir « Rendu ».
   - Attendu : Anticrénelage (MSAA), Filtre de netteté, Atténuation de la netteté, Mode faible latence,
     Intensité du flou lumineux, Contraste, Luminosité, Gamma.
2. Ouvrir « Effets ».
   - Attendu : Écran gris à la mort, Niveau de violence, Textures projetées, Alléger les sorts, puis Densité
     des effets de sorts (seulement si le client la prend en charge).
3. Survoler chaque libellé.
   - Attendu : une bulle d'aide en français, aucun texte manquant (`nil` ou nom de clé en majuscules).

## 3. Onglet Caméra

1. Cliquer sur l'onglet « Caméra » (deuxième onglet).
   - Attendu : une seule section « Caméra, souris et interface » : Recul de la caméra, Souris brute,
     Qualité des captures, Vitesse du zoom, Décalage latéral de la caméra.
   - Attendu : ces réglages ne sont plus dans l'onglet Image.
2. Changer le recul de la caméra, puis faire défiler la molette en jeu.
   - Attendu : le zoom va plus loin ou moins loin selon la valeur.
3. Mes préréglages : enregistrer les réglages actuels sous le nom « test ».
4. Changer le recul de la caméra et la qualité des captures, puis appliquer le préréglage « test ».
   - Attendu : les deux valeurs reviennent à celles enregistrées.
5. Survoler « Mes préréglages ».
   - Attendu : la bulle parle des onglets Image et Caméra.
6. Supprimer le préréglage « test ».

## 4. Mode Simple

1. Passer en mode Simple, onglet Image.
   - Attendu : pas de ligne « Brouillard volumétrique ».
   - Attendu : pas de titres repliables (pas d'icônes plus et moins).
2. Onglet Caméra.
   - Attendu : le recul de la caméra est là.
3. Repasser en mode Avancé.
   - Attendu : la section ouverte est celle d'avant.

## 5. Rangée d'onglets

1. Client en français.
   - Attendu : 5 onglets (Image, Caméra, HDR, Ambiance, Mes filtres), aucun ne chevauche la recherche.
2. Si possible, client en russe, puis en allemand (changer la langue du client, ou `/console textLocale ruRU`
   et relancer le jeu).
   - Attendu : aucun onglet ne chevauche la recherche. Un libellé tronqué (« … ») est accepté.
   - Remettre la langue d'origine après.

## 6. Brouillard : reproduction de l'issue

Se placer dehors, dans une zone où le brouillard se voit bien (Bois de la Pénombre, Marécage des Chagrins, ou
Durotar au lever du jour). Afficher les FPS : Ctrl+R ou le compteur Panorama.

1. Onglet Image > Distance d'affichage : décocher « Brouillard volumétrique ».
   - Attendu (limite du jeu) : le brouillard reste. Noter s'il disparaît, même un instant.
   - `/dump C_CVar.GetCVar("volumeFog")` : `"0"`.
2. Le recocher, puis bouger le curseur « Qualité du brouillard volumétrique » de 3 à 0.
   - Attendu (limite du jeu) : le brouillard disparaît une fraction de seconde puis revient. C'est le
     « clignotement » de l'issue.
   - `/dump C_CVar.GetCVar("volumeFogLevel")` : `"0"`. Le curseur doit rester sur 0, pas revenir à 3.
3. Survoler ces deux réglages.
   - Attendu : les bulles disent que le jeu dessine le brouillard quand même, et qu'il se reforme en quelques
     images.
4. Remettre la qualité à 3.

## 7. Brouillard (test) : les trois réglages cachés

Même endroit qu'à l'étape 6. Onglet Image > Experts > Brouillard (test). Faire un réglage à la fois et noter
pour chacun : brouillard visible ou non, FPS avant et après, image correcte ou non.

### 7.1 Brouillard volumétrique (carte graphique)

1. Décocher.
   - Attendu : le bouton « Redémarrer » s'allume (un réglage attend le redémarrage).
   - `/dump C_CVar.GetCVar("ClientSettings_VolumeFog")` : `"0"`.
2. Cliquer « Redémarrer ».
   - Attendu : l'écran clignote une seconde.
   - À noter : le brouillard disparaît-il ? FPS ?
3. Si rien ne change : quitter le jeu, le relancer, revenir au même endroit.
   - À noter : brouillard, FPS, et la case toujours décochée.
   - `/dump C_CVar.GetCVar("ClientSettings_VolumeFog")` : toujours `"0"`.
4. Recocher, puis « Redémarrer ».
   - `/dump C_CVar.GetCVar("ClientSettings_VolumeFog")` : `""` (vide), pas `"1"`.
   - Si le chat de Panorama dit que le jeu refuse la valeur : noter le message exact.
5. Décocher, puis cliquer « Défaut » sur la ligne.
   - Attendu : case recochée, valeur `""`.
6. Décocher, puis « Annuler ».
   - Attendu : case recochée, valeur `""`.

### 7.2 Brouillard volumétrique en intérieur

1. Entrer dans un bâtiment ou une grotte avec du brouillard (Mortemines, grotte de Durotar).
2. Décocher.
   - Attendu : pas de demande de redémarrage.
   - `/dump C_CVar.GetCVar("volumeFogInterior")` : `"0"`.
   - À noter : le brouillard intérieur change-t-il ? Rien dehors ?
3. Si rien ne change : `/console gxRestart`, puis noter.
4. Recocher.

### 7.3 Brouillard volumétrique en parallèle

1. Dehors, noter les FPS.
2. Décocher, puis « Redémarrer ».
   - `/dump C_CVar.GetCVar("gxMTVolFog")` : `"0"`.
   - À noter : FPS, brouillard, image (clignotement, artefacts).
3. Recocher, puis « Redémarrer ».

### 7.4 Tenue après relance

1. Décocher les trois cases, « Redémarrer », quitter le jeu complètement, le relancer.
   - Attendu : les trois cases toujours décochées, `/pano diag` sans réglage refusé.
2. Cliquer « Tout réinitialiser… » et confirmer.
   - Attendu : les trois cases recochées ; `ClientSettings_VolumeFog` vide, les deux autres à `"1"`.

## 8. HDR après redémarrage (issue)

Seulement avec un écran HDR et le HDR activé dans Windows (Paramètres > Système > Écran > Utiliser HDR).

1. Onglet HDR : cocher la sortie HDR et la luminosité de crête, régler la crête (ex. 600).
   - Attendu : l'image change tout de suite.
2. Quitter le jeu complètement, le relancer.
   - Attendu : les cases et la valeur sont gardées, l'image est toujours en HDR.
   - Sinon : noter les trois valeurs `/dump` de l'étape 0, et si le HDR Windows est toujours actif.
3. Même test avec le HDR Windows coupé avant de relancer le jeu.
   - À noter : ce que le jeu fait des cases.

## 9. Fin

1. Remettre les réglages d'origine (« Tout réinitialiser… » ou la sauvegarde des SavedVariables).
2. `/pano diag`.
   - Attendu : aucun réglage refusé.

## Résultats à rapporter

Pour les étapes 6 à 8, noter l'observation brute : commande tapée, sortie de `/dump`, FPS, ce qui se voit à
l'écran. Les réglages de la partie 7 qui n'ont aucun effet seront retirés avant la publication.
