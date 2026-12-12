# HANDOFF : relève de session

Mis à jour le **2026-12-13**. État réel uniquement ; règles durables dans [`CLAUDE.md`](CLAUDE.md), détail par sujet dans
[`godot/ROADMAP.md`](godot/ROADMAP.md). 🟡 = codé et testé automatiquement, **jamais joué par l'utilisateur**.

## D. Prochaine étape exacte

Aucun bug confirmé n'est ouvert. La suite dépend de l'utilisateur :

### 1. Trancher la version 0.8.0 ou 0.9.0
Voir « Décision en attente » dans E. Si 0.9.0 est voulu :
- **Fichiers** : `godot/project.godot` (`config/version`), `godot/export_presets.cfg` (`version/name` et `version/code` de
  l'APK, `file_version` et `product_version` de Windows). Ce sont les seuls `0.8.0` du jeu.
- **Piège** : lancé dans le dossier principal, `make_packages.sh` nommerait dès maintenant les archives 0.9.0. Le lancer
  depuis le worktree tant que ce n'est pas tranché.
- **Terminé quand** : les deux lignes de rendu mobile sont conservées, builds et archives refaits avec le bon numéro,
  démarrage vérifié sous Windows et Linux.

### 2. Traiter les retours de jeu
L'utilisateur joue `godot/VALIDATION_CHECKLIST.md`, d'abord les duels de boss (F10, équipement « max », désormais juste).
Valeurs dans `BALANCE.md`, constantes dans `GameData.gd` et `Boss.gd`. Une ligne passe en ✅ seulement sur son retour.

### 3. Tâche sans dépendance, si rien d'autre n'est demandé
Donner un verdict `FAILS: n` à `tools/test_{ach,ai,anim,class}.gd`, qui n'affichent aujourd'hui aucun résultat exploitable.
Terminé quand chacun échoue si on casse volontairement ce qu'il vérifie.

## A. État du développement

**Terminé et testé automatiquement** : jeu OG solo, coop LAN (donjon partagé et énigmes), déconnexions, sauvegardes,
builds Windows et Linux.

**Codé, à valider en jeu (🟡)** : rééquilibrage ; 23 effets de salle ; NEXT 3D complet (héros, monstres, boss, décors,
hub, coop) ; attaque au clavier et curseur caché ; boucliers ; formes de boss (mondes 4 à 7 et Reflet) ; cinq armes
NG+ ; plafonds 10, 20, 30 ; inventaire ; navigation des menus ; HUD commun ; APK Android. NEXT est **jouable de bout en
bout, pas terminé**.

**Partiel ou absent** :
- Coop : armes et boucliers n'arrivent que par `Player.net_find_gear` (tirage au sort, avec la relique d'équipe) ; pas de
  coffres d'armes comme en solo.
- Android : jamais lancé sur un appareil. Pas de signature de production ni d'AAB. NEXT coupé par défaut sur mobile.
- Steam : guide seulement, pas d'App ID. Boss transformés : parties lumineuses en formes simples, choix voulu.

**Derniers changements fonctionnels** (`964527b`, `34a62ab`) :
- Créés : `Arsenal.gd`, `ui/CursorGuard.gd`, `ui/InventoryPanel.gd`, `ui/ItemIcon.gd`, `tools/check_combat.gd`,
  `check_boss_forms.gd`, `check_next_anim.gd`, `check_cursor.gd`, neuf sons `assets/sounds/sfx_{block,parry,guard_break,reaper,quake,void,star,curse,transform}.wav`.
- Modifiés : `GameData.gd`, `Player.gd`, `Boss.gd`, `World.gd`, `SharedWorld.gd`, `ui/GameHud.gd`, tout le cœur de
  `scripts/next/`, `assets/next/sculpt.res` (577 maillages), `tools/next_sculpt/export.gd`, `tools/sfxgen/main.go`.
- `9386056` : `packaging/make_packages.sh` (APK, zips sans l'outil `zip`).
- `32b02e4` : `GameData.free_when_done()` libère les gerbes de `BombFx.gd`, `Enemy.gd` et `Projectile.gd` par minuterie
  (elles restaient en mémoire en NEXT) ; `dev_apply_forge()` suit le plafond de la boucle testée ; `check_bombs.gd` joué
  dans les deux rendus.

**Architecture** : armes et boucliers sont définis une seule fois dans `Arsenal.gd`. Les formes de boss ajoutent leurs
pièces par `NextBosses.evolve()`, puis `NextKit.bake()` ; les pièces déjà cuites portent la marque `keep`.

**Binaires** : `dist/` du dossier principal, compilés le 2026-12-13 à 0 h 03 depuis `32b02e4`, version 0.8.0 ; APK
debug `version/code` 3. Archives dans `dist/packages/`. Démarrage vérifié sous Windows et Ubuntu, sans interface. Rien n'est publié.

## B. Bugs, pistes et tests

**Bugs** : aucun confirmé ouvert. Message sans effet constaté sur le jeu : `HTTPRequest is processing a request` venant de
`DiscordPresence.gd:105` quand deux envois se suivent.

**Pistes qui n'ont pas marché, à ne pas refaire**
- Compter sur `CPUParticles2D.finished` pour libérer un effet : jamais émis quand le monde 2D est masqué.
- Deviner quel tir a touché avec l'instantané de la simulation : le tir en a déjà disparu. On cherche parmi les modèles
  affichés (`NextStage._blame`).
- `SurfaceTool.append_from` sur un maillage étiré fausse les normales : utiliser `NextKit._placed`.
- HDR sans torche dynamique : donjon noir. Passer par `GameData.world_fx()`.
- `dev_run` pour protéger les sauvegardes dans un test : le menu le lève. C'est `GameData.sandbox` qui protège.
- Très longues commandes en ligne : refusées par le shell Windows. Écrire un script.
- `sculpt.js` : manque parfois de mémoire. Relancer, après avoir supprimé l'ancien résultat.

**Hypothèses non vérifiées**
- Gros coups en NEXT bridés par le plafond de dégâts par coup des boss.
- Curseur en plein écran et avec deux écrans ; manette réelle ; NEXT sur PC modeste.

**Résultats des tests**
| Quand, sur quel code | Résultat |
|---|---|
| 2026-12-13, `32b02e4` : `check_{bombs,compile,next,next_rooms,combat,weapons,boss_forms}`, `test_{devjump,bugpass,launch}`, et à deux processus `test_coop_net`, `check_next_coop`, `test_coop_drop` (quatre scénarios) | `FAILS: 0` |
| 2026-12-12, `9386056` : `check_{merchant,portal,puzzle_mode,room_fx,world_start}`, `test_{abyss,anticheat,audio,avatar,boss_anim,boss_baked,bosshit,bossmech,bosssig,bugpass,coop_stats,coopevents,curse,curse_ending,death,doors,events,forge,forge_ui,friends_avatar,hub_classswap,launch,menuflow,music_crossfade,nav,pause,portraits,projvisual,relics,roomclear,world_music}` | `FAILS: 0` |
| idem : `test_{bossdlg,omen,daily_obj}` | verdict positif |
| idem : `test_{ach,ai,anim,class}` | se terminent sans erreur, mais n'affichent aucun verdict |
| idem : `test_friends` | non concluant : il exige le service Go `server/friends` lancé |
| 2026-12-11, `34a62ab` : `check_{compile,next,next_anim,next_moves,next_hub,next_rooms,combat,weapons,boss_forms,hud,mobile_ui,transfer,launch_flow}`, `test_{passives,statcaps,coherence}`, et à deux processus `test_coop_net`, `check_next_coop` | `FAILS: 0` |
| 2026-12-11, `964527b` (avant les derniers sons et maillages) : `check_nav`, `check_cursor`, `check_next_puzzle` | `FAILS: 0` |

**À faire par l'utilisateur** : jouer `godot/VALIDATION_CHECKLIST.md` (aucune run complète jouée depuis la refonte),
essayer l'APK sur un téléphone, jouer en coop sur deux postes, confirmer les licences tierces (`godot/legal/`).

## C. Contraintes techniques

Godot 4.7, GDScript ; outils en Go et Node ; presets Windows, Linux, Android arm64. Architecture, OG/NEXT, réseau,
sauvegardes et performances : voir `CLAUDE.md`.

**À ne surtout pas casser** : sauvegardes existantes, rendu OG, coop mixte OG/NEXT, `GameData.sandbox`, génération
déterministe par graine, libération des écrans du menu (`Main.gd`).

**Décisions validées, à ne pas rouvrir**
- NEXT est une couche de rendu au-dessus de la simulation 2D, pas un second jeu.
- Visée au clavier ou au stick ; la souris ne vise plus. Curseur caché en combat.
- Boss : formes multiples dès le monde 4, vie pleine à chaque forme. Boss à trois salles au moins du départ.
- Plafonds d'amélioration de 10 par boucle. Au-delà du plafond, les niveaux d'une ancienne
  sauvegarde sont ignorés à l'usage, pas effacés.
- Rythme NEXT ralenti à dégâts par seconde égaux. Coop : la mort du boss termine la session.
- L'APK se distribue en Wi-Fi local uniquement. « Packages distants » désignait les builds du `dist/` principal : pas
  de publication en ligne.

## E. État Git

- Branche de travail : `claude/curse-depths-context-resume-554d67`. `main` et `mission-systemes` suivent `origin`.
- Dernier commit fonctionnel : `32b02e4`. Ensuite, documentation seule.
- Worktree : seuls des `.uid` ne sont pas suivis. Aucun stash, aucun conflit.
- **Dossier principal, modifications de l'utilisateur à préserver** : environ 80 `.import` modifiés, des `.uid`,
  `godot/tools/_repro_player.gd`, `godot/tools/repro_w4.gd`, et `godot/project.godot`.
- **Décision en attente** : ce `project.godot` non commité passe la version de 0.8.0 à **0.9.0** et retire deux lignes
  de rendu mobile (`rendering_method.mobile`, `fallback_to_opengl3`), sans doute par un enregistrement de l'éditeur.
  Les builds actuels sont en 0.8.0. Si 0.9.0 est voulu : le commiter avec `version/name` de l'APK, contrôler les deux
  lignes, recompiler. D'ici là, une fusion qui touche `project.godot` sera refusée dans le dossier principal.
