# HANDOFF : relève de session

Mis à jour le **2026-12-12**. État réel uniquement ; règles durables dans [`CLAUDE.md`](CLAUDE.md), détail par sujet dans
[`godot/ROADMAP.md`](godot/ROADMAP.md). 🟡 = codé et testé automatiquement, **jamais joué par l'utilisateur**.

## D. Prochaine étape exacte

### 1. NEXT : particules 2D jamais libérées (bug confirmé, non corrigé)
- **Constat** : en NEXT, chaque explosion laisse 4 `CPUParticles2D` dans la salle ; 0 en OG. Reproduit avec
  `tools/check_bombs.gd` en forçant `gd.render_mode` à 1 puis à 0.
- **Cause** : `NextStage.gd:168` masque le monde 2D. Invisible, une `CPUParticles2D` n'avance plus et n'émet jamais
  `finished`, or la libération en dépend.
- **Fichiers** : `godot/scripts/fx/BombFx.gd:117` (fuite mesurée) ; `godot/scripts/Enemy.gd:777` (mort) et
  `godot/scripts/Projectile.gd:249` (impact) ont le même code, fuite **probable mais pas mesurée**.
- **À faire** : libérer par une minuterie liée à la durée de vie, ou ne pas créer ces particules quand le rendu 3D est
  actif. Une seule aide commune aux trois endroits. Ne rien changer à l'aspect en OG. Attention au passage de NEXT à
  OG en pleine partie.
- **Tests** : faire tourner `check_bombs.gd` dans les deux rendus (il dépend aujourd'hui du réglage de la machine) et
  y ajouter la mort d'un ennemi et l'impact d'un tir.
- **Terminé quand** : `check_bombs`, `check_next`, `check_next_rooms`, `check_combat` et `check_compile` donnent
  `FAILS: 0`, avec zéro nœud restant en OG **et** en NEXT.
- **Dépendances** : aucune.

### 2. Menu de test F10 : la forge « moyen » et « max » vaut 0 (bug confirmé, non corrigé)
- **Cause** : `GameData.gd:3857` lit `UPGRADE_DEFS[k]["max"]`, clé disparue quand les plafonds sont devenus
  `upgrade_cap()` (10 par boucle NG+). Le défaut 0 s'applique.
- **Effet** : seul l'outil de test est touché, pas le jeu normal. Mais les duels de la checklist joués en équipement
  « max » le seraient sans forge : **à corriger avant que l'utilisateur ne chronomètre les boss**.
- **À faire** : calculer le maximum à partir du plafond de la boucle **testée**. Attention : `upgrade_cap()` prend la plus
  haute valeur entre `loop_count` et `max_loop`, donc une progression réelle plus avancée gonflerait le profil « max »
  d'un test en première descente. Partir plutôt de `UPGRADE_STEP * (1 + ngplus_tier())`.
- **Test** : `tools/test_devjump.gd:55` attend encore 8 ; le faire dépendre du plafond. Terminé à `FAILS: 0`.

### 3. Ensuite
Corriger `VALIDATION_CHECKLIST.md`, bloc P3 : il annonce 75 % de critique maximum, le code dit 60 (`MAX_CRIT_PCT`).
Puis attendre les retours de jeu de l'utilisateur.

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
- 2026-12-12 : documentation seule (`CLAUDE.md`, `HANDOFF.md`). Aucun code du jeu modifié.

**Architecture** : armes et boucliers sont définis une seule fois dans `Arsenal.gd`. Les formes de boss ajoutent leurs
pièces par `NextBosses.evolve()`, puis `NextKit.bake()` ; les pièces déjà cuites portent la marque `keep`.

**Binaires** : `dist/` du dossier principal, compilés le 2026-12-11 à 17 h 10 depuis `34a62ab`, version 0.8.0 ; APK
debug `version/code` 2. Démarrage vérifié sous Windows et Ubuntu, sans interface. Rien n'est publié.

## B. Bugs, pistes et tests

**Bugs** : les deux ci-dessus. Message sans effet constaté sur le jeu : `HTTPRequest is processing a request` venant de
`DiscordPresence.gd:105` quand deux envois se suivent.

**Pistes qui n'ont pas marché, à ne pas refaire**
- Deviner quel tir a touché avec l'instantané de la simulation : le tir en a déjà disparu. On cherche parmi les modèles
  affichés (`NextStage._blame`).
- `SurfaceTool.append_from` sur un maillage étiré fausse les normales : utiliser `NextKit._placed`.
- HDR sans torche dynamique : donjon noir. Passer par `GameData.world_fx()`.
- `dev_run` pour protéger les sauvegardes dans un test : le menu le lève. C'est `GameData.sandbox` qui protège.
- Très longues commandes en ligne : refusées par le shell Windows. Écrire un script.
- `sculpt.js` : manque parfois de mémoire. Relancer, après avoir supprimé l'ancien résultat.

**Hypothèses non vérifiées**
- Fuite de particules aussi à la mort des ennemis et à l'impact des tirs en NEXT.
- Gros coups en NEXT bridés par le plafond de dégâts par coup des boss.
- Curseur en plein écran et avec deux écrans ; manette réelle ; NEXT sur PC modeste.

**Résultats des tests**
| Quand, sur quel code | Résultat |
|---|---|
| 2026-12-12, `9386056` : `check_{merchant,portal,puzzle_mode,room_fx,world_start}`, `test_{abyss,anticheat,audio,avatar,boss_anim,boss_baked,bosshit,bossmech,bosssig,bugpass,coop_stats,coopevents,curse,curse_ending,death,doors,events,forge,forge_ui,friends_avatar,hub_classswap,launch,menuflow,music_crossfade,nav,pause,portraits,projvisual,relics,roomclear,world_music}` | `FAILS: 0` |
| idem : `test_{bossdlg,omen,daily_obj}` | verdict positif |
| idem : `check_bombs` (en NEXT), `test_devjump` | **`FAILS: 1` chacun**, voir D |
| idem : `test_{ach,ai,anim,class}` | se terminent sans erreur, mais n'affichent aucun verdict |
| idem : `test_friends` | non concluant : il exige le service Go `server/friends` lancé |
| 2026-12-11, `34a62ab` : `check_{compile,next,next_anim,next_moves,next_hub,next_rooms,combat,weapons,boss_forms,hud,mobile_ui,transfer,launch_flow}`, `test_{passives,statcaps,coherence}`, et à deux processus `test_coop_net`, `check_next_coop` | `FAILS: 0` |
| 2026-12-11, `964527b` (avant les derniers sons et maillages) : `check_nav`, `check_cursor`, `check_next_puzzle` | `FAILS: 0` |
| `test_coop_drop` | réussi le 2026-12-10, **pas relancé depuis** |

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
- Dernier commit fonctionnel : `34a62ab` ; dernier avant cette relève : `9386056`. Ensuite, documentation seule.
- Worktree : seuls des `.uid` ne sont pas suivis. Aucun stash, aucun conflit.
- **Dossier principal, modifications de l'utilisateur à préserver** : environ 80 `.import` modifiés, des `.uid`,
  `godot/tools/_repro_player.gd`, `godot/tools/repro_w4.gd`, et `godot/project.godot`.
- **Décision en attente** : ce `project.godot` non commité passe la version de 0.8.0 à **0.9.0** et retire deux lignes
  de rendu mobile (`rendering_method.mobile`, `fallback_to_opengl3`), sans doute par un enregistrement de l'éditeur.
  Les builds actuels sont en 0.8.0. Si 0.9.0 est voulu : le commiter avec `version/name` de l'APK, contrôler les deux
  lignes, recompiler. D'ici là, une fusion qui touche `project.godot` sera refusée dans le dossier principal.
