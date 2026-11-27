# Refonte visuelle & correctifs critiques — Rapport final

Jeu : **The Curse of the Depths** (Godot 4.7 / GDScript). Branche : `mission-systemes`
(poussée) ← `main`. Build Windows ré-exporté : `dist/windows/The Curse of the Depths.exe`.

Tous les diagnostics (`launch_step`, `sec_log`) restent **désactivés en build distribué** et
n'ont pas été modifiés par cette mission.

---

## 1. Objectif
Refonte visuelle et correctifs de jeu, sans placeholder, en créant les ressources manquantes,
en documentant les licences et en testant dans Godot. Aucun service payant introduit.

## 2. P1 — Réorganisation des menus
**Avant :** menu principal = une seule liste verticale de 10 boutons (Reprendre, Jouer, Run
quotidienne, Multijoueur, Classement, Succès, Codex, Réglages, Crédits, Quitter).
**Après :** menu court et catégorisé, le fréquent au 1er niveau, le reste rangé :
- 1er niveau : **Reprendre** (si partie en cours) · **Jouer** · **Progression** · **Options** · **Quitter**
- Sous-panneau **Jouer** : Nouvelle partie · Run quotidienne · Multijoueur
- Sous-panneau **Progression** : Classement · Succès · Codex
- Sous-panneau **Options** : Réglages · Crédits
Chaque sous-panneau a un bouton **Retour**. Les écrans-feuilles reviennent au menu principal
(comportement inchangé). Fichiers : `scripts/Main.gd`, clés i18n fr/en dans `autoload/GameData.gd`.

## 3. P2 — Projectiles
**Avant :** seules les flèches du Rôdeur avaient une vraie texture ; **tous les autres tirs
(mage inclus) réutilisaient un vieux spritesheet SFML modulé** = « cercle coloré générique ».
**Après :** textures procédurales distinctes (`autoload/GameData.gd`) :
- **Joueur** — orbe arcanique : cœur lumineux + étoile à 4/8 branches + halo. Variante **dorée**
  sur critique, **verte** sur poison. Rotation lente + pulsation d'échelle + **traînée** lumineuse.
- **Ennemi** — mote d'ombre à 6 pointes irrégulières, nettement différente du joueur.
- Flèche du Rôdeur : déjà une vraie texture → inchangée.
Blend additif conservé. **Aucun changement de signature RPC** → coop intacte. `scripts/Projectile.gd`.

## 4. P3 — Portes & passages
**Avant :** porte verrouillée = rectangle **rouge** plat ; porte franchissable = bloc **vert** à 50 %.
**Après :**
- Porte verrouillée : **herse de fer** (barreaux cylindriques ombrés + rails rivetés), orientée
  selon la porte (barreaux verticaux nord/sud, horizontaux est/ouest), **teintée par biome**.
- Porte franchissable : **seuil lumineux dégradé** (vert = passable, nuancé biome), plus clair
  côté mur, estompé vers l'intérieur.
Collisions (StaticBody des grilles) et détection/transition de porte **inchangées**.
`scripts/Room.gd`, `autoload/GameData.gd`.

## 5. P4 — Boss
- **P4.13 Textures.** Audit de toutes les textures de boss : les **6 portraits** (Roi Gobelin …
  Créateur) sont de **haute qualité et complets → aucun à refaire**. Seul manque réel : le **7e
  monde** (L'Ombre Primordiale / L'Abysse) réutilisait la texture du Créateur avec un simple tint
  violet. Le récit en fait l'**ombre** du Créateur → `abyss_boss_texture()` en dérive une vraie
  forme d'ombre (silhouette quasi-noire violacée + **liseré violet lumineux** par détection de bord
  + veines internes faibles). Distincte, cohérente, **non placeholder**. `autoload/GameData.gd`,
  `scripts/Boss.gd`.
- **P4.14 Portrait de dialogue** *(fait précédemment)* : énorme image 380×380 centrée remplacée par
  un portrait discret 96×96 + nom en bas de l'écran.
- **P4.15/16 Hitbox** *(fait précédemment)* : `get_bounds()` recalé sur la taille réellement rendue
  du sprite (~90 % de la silhouette), cohérent entre tous les boss (avant : 207 px pour l'un,
  52 px pour l'autre).

## 6. P5 — Vraie pause solo *(fait précédemment)*
Le monde héritait `PROCESS_MODE_ALWAYS` de `Main` → le jeu tournait pendant la pause. Le monde est
passé en `PAUSABLE` → `get_tree().paused` **fige réellement** ennemis/boss/projectiles/cooldowns,
le menu pause restant actif. Coop inchangé.

## 7. P6 — Bug critique de la mort *(fait précédemment)*
En solo, la mort n'avait **aucun état logique** → le joueur continuait à jouer. Ajout de l'état
bloquant `is_dead` : `_physics_process` figé, `attack`/`shoot`/`use_active_item`/`take_damage`
gardés, anti double-mort, collision désactivée, visuel de mort.

## 8. Ressources créées & licences
Toutes les nouvelles ressources visuelles sont **générées procéduralement par le code du jeu**
(aucun fichier externe) à partir de primitives ou d'assets déjà présents dans le dépôt :
orbe/mote de projectile, herse, seuil, forme d'ombre du boss (dérivée de `Boss_6`, asset existant).
→ **Aucune dépendance ni licence tierce ajoutée.** Aucun service payant.

## 9. Tests (dans Godot, headless)
Un test par fonctionnalité, tous à **FAILS 0** :
| Test | Couvre |
|---|---|
| `tools/test_menuflow.gd` | Navigation menus **par clics réels** + catégories + chaîne de lancement + relance |
| `tools/test_projvisual.gd` | Textures de projectiles (joueur/ennemi/flèche), traînée, cache |
| `tools/test_doors.gd` | Herse (barreaux + trous, orientation, teinte biome) + seuil |
| `tools/test_abyss.gd` | Forme d'ombre distincte (luminance 0.07 vs 0.41), appliquée au boss monde 6 |
| `tools/test_death.gd` | Système de mort solo |
| `tools/test_pause.gd` | Monde figé en pause |
| `tools/test_bosshit.gd` | Hitbox calé sur le sprite |
| `tools/test_anticheat.gd` | Anti-triche (régression) |
| `tools/test_coopevents.gd` | Événements de salle coop (régression) |

Aperçus visuels rendus et fournis : projectiles, portes, forme d'ombre du boss.

## 10. Régressions
**Aucune** détectée : les 9 tests passent. Les changements P2/P3 sont purement visuels (pas de
signature RPC, pas de logique de collision/transition modifiée) ; P4.13 ne touche que le monde 6.

## 11. Risques & limites restants
- **Portrait de dialogue du 7e monde** : si un portrait dédié manque, il retombe sur celui du
  Créateur (cosmétique, image discrète). À doter d'un portrait propre si souhaité.
- **Boss 0/1** : spritesheets animés 8×4 de qualité dont le jeu n'affiche **qu'une pose fixe** ;
  les animer serait un gain visuel (hors périmètre « texture »).
- Tests **headless** : ils valident génération, câblage et transitions, pas le rendu pixel à
  l'écran (fenêtré) ni le ressenti manette — un passage en jeu reste recommandé.
- Build distribué à re-tester sur une machine propre (Smart App Control / SmartScreen).
