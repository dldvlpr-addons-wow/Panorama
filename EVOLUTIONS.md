# Évolutions retenues (2026-12-15)

Origine : comparaison de Panorama avec l'addon Cinematic v2.1.57, faite sur son README public.
Le code de Cinematic n'a pas été lu : sa licence (All Rights Reserved) et son `AGENTS.md`
interdisent de s'en servir comme source pour un autre projet. Chaque évolution ci-dessous est
conçue à partir de Panorama seul.

API vérifiées dans le source Blizzard de WoW Forever 1.60.1.70862 (Blizzard_APIDocumentationGenerated).
Leur comportement en jeu reste à relever (voir chaque ticket).

Ordre conseillé : 2, 6, 3, 4, 5, 7 (du meilleur rapport valeur / coût au moins bon).

---

## 1. Contexte « Auberge » dans le mode Selon le lieu

**Pourquoi.** Les contextes de `NS.ambianceContexts` (`Ambiance.lua:36-50`) couvrent donjon,
intérieur, météo, biomes et moments du jour, mais pas l'auberge ni la ville. Une auberge prend
aujourd'hui la teinte « Intérieur ».

**Valeur.** Une ambiance chaude et feutrée à l'auberge, distincte d'une grotte ou d'un bâtiment
quelconque.

**Comment.**
- `IsResting()` (`PlayerScriptDocumentation.lua:1471`, sans valeur secrète) et l'événement
  `PLAYER_UPDATE_RESTING` (`UnitDocumentation.lua:3990`, sans contenu).
- Nouveau contexte `inn` dans le groupe des lieux fermés, valeurs par défaut chaudes (teinte chaude,
  vignette légère).
- Décider de sa priorité par rapport à `indoor` : le repos vaut aussi dans une ville entière, en
  extérieur. Proposition : Auberge passe avant Intérieur seulement quand le joueur est aussi à
  l'intérieur ; sinon le biome s'applique.

**À relever en jeu d'abord.** `IsResting()` dans une auberge, dans une capitale en extérieur, et
après le départ (délai de `PLAYER_UPDATE_RESTING`).

**Coût.** S. **Risque.** Faible. Ordre de priorité des contextes à documenter.

**Fichiers.** `Ambiance.lua` (contexte, détection, événement), `Locale/*.lua` (libellé du contexte,
10 langues), `tests/run_tests.lua` (détection), `README.md`, `GUIDE*.md`.

---

## 2. Phases fines du jour dans le mode Jour et nuit

**Pourquoi.** Le ciel connaît déjà trois moments (jour, aube et crépuscule, nuit : `Ambiance.lua:48-50`),
mais le mode Jour et nuit ne pose que deux teintes, avec une bascule de 19 h à 21 h et de 5 h à 7 h.
Le matin et le soir ont la même couleur.

**Valeur.** Une aube rosée et une heure dorée en fin de journée, sans passer par le mode Selon le lieu.

**Comment.**
- Ajouter une teinte d'aube et une teinte d'heure dorée, chacune avec sa force, aux réglages du
  mode Jour et nuit (onglet Ambiance).
- Plages horaires sur l'heure du serveur (`GetGameTime`), comme aujourd'hui ; fondu entre phases
  avec le fondu existant (`Filter.lua:215-220`).
- Valeurs par défaut qui gardent le rendu actuel pour un joueur existant (phases nouvelles à 0 %
  de force, ou égales à la teinte de jour), pour ne rien changer sans action de sa part.

**Coût.** M. **Risque.** Nouvelles clés dans `NS.db.filters` : valeurs par défaut et lecture d'une
sauvegarde ancienne à tester. Lignes en plus dans l'onglet Ambiance (place à vérifier en allemand
et en russe).

**Fichiers.** `Ambiance.lua`, `Filter.lua`, `Options.lua`, `Panorama.lua` (valeurs par défaut),
`Locale/*.lua`, `tests/run_tests.lua`, `README.md`, `DESIGN.md`.

---

## 3. Ambiance par sous-zone

**Pourquoi.** Une règle vise aujourd'hui une zone entière (uiMapID). Un lieu marquant à
l'intérieur d'une zone (un village, une ville, une crypte) ne peut pas avoir son propre rendu.

**Valeur.** Régler un lieu précis sans toucher au reste de la zone.

**Comment.**
- `GetSubZoneText()` (`ZoneScriptDocumentation.lua:43`, sans valeur secrète) et
  `ZONE_CHANGED` / `ZONE_CHANGED_INDOORS` (`MapDocumentation.lua:651-657`).
- Aucune API ne donne l'identifiant de la sous-zone du joueur (`C_Map.GetAreaInfo` ne rend qu'un
  nom à partir d'un identifiant). La règle est donc rangée sous le nom affiché, avec la zone
  parente pour éviter les homonymes.
- Dans le menu de la règle : ligne « Cette sous-zone : <nom> » sous « Cette zone ». Priorité :
  sous-zone, puis zone, puis contexte.

**À relever en jeu d'abord.** Quel événement se déclenche à l'entrée d'une sous-zone, en
intérieur, à un changement d'étage ; ce que renvoie `GetAreaText`.

**Coût.** M. **Risque.** Une règle rangée par nom se perd si le joueur change la langue du client :
le dire dans l'infobulle. Nouvelle table dans `NS.db.ambiance`.

**Fichiers.** `Ambiance.lua`, `Options.lua` (menu de la règle, `Options.lua:1524-1620`),
`Locale/*.lua`, `tests/run_tests.lua`, `README.md`.

---

## 4. Choix guidé au premier lancement

**Pourquoi.** Un nouveau joueur arrive en mode Simple sur un panneau de 47 réglages, sans
point de départ proposé. Le mode Simple est déjà posé au premier lancement
(`tests/run_tests.lua` : « nouveau joueur : mode simple »).

**Valeur.** En une fenêtre : un préréglage graphique (Low, Medium, High, Extra ou « garder mes
réglages ») et un mode d'ambiance (Fixe sans filtre, Jour et nuit, Selon le lieu).

**Comment.**
- Fenêtre unique, à la première connexion seulement, jamais pour un joueur existant (même
  détection que `WhatsNew.lua`, qui ne s'affiche pas sur une première installation).
- « Garder mes réglages » par défaut : rien n'est écrit sans choix du joueur.
- Rouvrable depuis le menu Options.

**Coût.** M. **Risque.** Une fenêtre de plus à la connexion ; à ne pas cumuler avec la fenêtre des
nouveautés.

**Fichiers.** Nouveau fichier `FirstLaunch.lua`, `Panorama.toc`, `Panorama.lua`, `Options.lua`
(entrée du menu Options), `Locale/*.lua`, `DESIGN.md`.

---

## 5. Barres noires animées

**Pourquoi.** Les barres noires apparaissent et disparaissent d'un coup, alors que teinte,
vignette et grain passent déjà en fondu (`Filter.lua:215-220`).

**Valeur.** Un effet cinéma plus doux, notamment au changement de contexte en mode Selon le lieu.

**Comment.** La hauteur des barres suit le même fondu que les autres filtres (`fade.from` vers
`fade.to`), au lieu d'être posée directement.

**Coût.** S. **Risque.** Faible. Vérifier qu'aucun `OnUpdate` ne reste actif après le fondu.

**Fichiers.** `Filter.lua`, `tests/run_tests.lua` (hauteur pendant et après le fondu).

---

## 6. Teinte qui varie lentement (option, désactivée par défaut)

**Pourquoi.** La teinte est fixe tant que le contexte ne change pas.

**Valeur.** Une légère variation de la force de la teinte dans le temps, pour un rendu moins figé.

**Comment.** Case dans l'onglet Ambiance ; variation de quelques points autour de la force
choisie, sur une période longue.

**Coût.** S. **Risque.** Performance : l'`OnUpdate` de `Filter.lua` est coupé aujourd'hui quand il
n'y a ni grain ni fondu ; il tournerait en permanence avec cette option. Mesurer le coût par image
avant de livrer, ou ne mettre à jour qu'une fois par seconde.

**Fichiers.** `Filter.lua`, `Options.lua`, `Panorama.lua` (valeur par défaut), `Locale/*.lua`.

---

## Non retenu

- **Détection de Cinematic** (cumul des teintes, vignettes et barres quand les deux addons sont
  actifs) : non retenu.

## Écarté

- Fondu de l'interface, caméras scénarisées, Visions, thèmes, plaques de nom, musique, confort de
  jeu : hors du périmètre de Panorama (réglages graphiques et rendu de l'écran).
- Vignette quand la vie est basse : `UnitHealth` est marqué `SecretReturns = true` sur Forever.
- Partage de profil en texte : déjà refusé le 3 novembre et le 8 décembre.
- Caméra par-dessus l'épaule : déjà en tickets #27 à #29.
- Garder le rendu avec Alt+Z : déjà le cas (filtres enfants de `WorldFrame`, `Filter.lua:355`).
- Diagnostic copiable : déjà retenu le 8 décembre (`/pano diag`).
