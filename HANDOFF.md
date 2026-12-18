# HANDOFF : relève de session

Mis à jour le **2026-12-19**. État réel uniquement ; règles durables dans [`CLAUDE.md`](CLAUDE.md), détail par sujet dans
[`godot/ROADMAP.md`](godot/ROADMAP.md). 🟡 = codé et testé automatiquement, **jamais joué par l'utilisateur**.

## D. Prochaine étape exacte

### 00. Audit global (2026-12-18) : sept volets traités
Résultats : `godot/SECURITY_AUDIT.md`, `godot/BALANCE.md`, mesures dans `CHANTIER.md`, propositions classées dans
`godot/ROADMAP.md` (« Audit global »). **Prochaine action** : l'utilisateur choisit parmi les propositions et joue la partie
« Audit du 2026-12-18 » de `godot/VALIDATION_CHECKLIST.md`. Ne rien implémenter de ces propositions sans son accord.
- Défauts corrigés (`2dafab2`) : or reversé à chaque monde ; PV max achetés et amulette perdus ou réarmés d'un monde à
  l'autre ; défi du jour qui écrasait la partie normale ; Retour et Échap sur un panneau ouvert ; combat relancé sous le
  dialogue du Reflet ; compteur de boucle sans plafond ; fiches de classe périmées ; service d'amis (comptes perdus).
- Proposition acceptée et faite (🟡) : prime d'or à la victoire en coop « énigmes » (`GameData.coop_win_gold()`).
- Proposition acceptée et faite (🟡) : coffres partagés dans les deux modes coop. `scripts/coop/CoopChests.gd` (placement et
  ouverture décidés par l'hôte), `scripts/ChestLoot.gd` (tirage unique, solo compris) ; tests : `test_coop_chests`,
  `check_next_coop`, `check_next_puzzle`. `Player.net_find_gear` (tirage sans coffre) a été retiré.
- Proposition acceptée et faite (🟡) : marchand dans les deux modes coop. `scripts/ShopPanel.gd` (boutique unique, solo compris),
  `scripts/coop/CoopMerchant.gd` (posé par chaque poste au même endroit, aucun RPC ; `Player.ui_busy` immobilise l'acheteur,
  le panneau se ferme au premier coup reçu) ; tests : `test_coop_merchant`, `check_next_coop`, `check_next_puzzle`.
- Nouveaux outils : `test_run_integrity`, `test_monkey` (actions au hasard, graine et nombre en arguments), `sim_economy`,
  `sim_profile` (profils fixes : ne plus jamais mesurer avec la progression réelle de la machine), `main_test.go`.
- `test_anticheat` peut être relancé : il n'écrit plus dans le vrai `security.log`.
- Pas couvert : relecture ligne à ligne de `Boss.gd`, `Room.gd`, `Hub.gd` et des deux mondes coop (couverts par les tests
  et les actions au hasard seulement) ; coop sur deux machines ; téléphone ; PC modeste ; `check_cursor` non relancé.

**Chantier en cours : [`CHANTIER.md`](CHANTIER.md)**, à lire juste après ce fichier. Lots 1 à 5 codés et testés (🟡) ;
lot 8 (transformation artistique de NEXT) : premier passage de ses neuf étapes codé et testé (🟡).

### 0. Lot 8 : premier passage terminé
Toutes les étapes de `CHANTIER.md` ont eu un premier passage (🟡). Le second passage part des retours de jeu de
l'utilisateur (section 1) : ne pas reprendre un modèle ou un effet sans retour, sauf défaut visible sur capture.
Mouvements : `tools/shot_next_motion.gd` (une ligne par modèle, huit instants), règles dans `tools/check_next_motion.gd`.
Captures : `GROS_PLAN=1` avec `tools/shot_next_actors.gd`, et `tools/shot_next_rooms.gd`, en fenêtre hors écran
(`--position -8000,-8000`). Fiche avant/après obligatoire dans `CHANTIER.md`.

### 0 bis. Ordre demandé par l'utilisateur le 2026-12-15 : A, puis C, puis B, puis D
Sans retour de jeu, l'utilisateur a demandé de traiter dans cet ordre (cocher au fur et à mesure) :
- [x] **A. Audit visuel NEXT complet (second passage du lot 8)** : recapturer héros, armes, monstres, boss (toutes formes)
  et les sept mondes avec `shot_next_actors.gd` (`heroes|armes|foes|bosses|formes2|formes3`) et `shot_next_rooms.gd`,
  lister dans `CHANTIER.md` les défauts encore visibles, puis les reprendre un par un (fiche avant/après).
  Terminé quand chaque planche ne montre plus de défaut listé et que `check_next*` donne `FAILS: 0`.
  **Fait** : planches `heroes`, `foes`, `bosses` vues ; cercles des boss refaits. robes des deux lanceurs refaites (étole) ; planches `armes`,
  `formes2`, `formes3` vues (gros plans `GROS_PLAN=1`, sinon l'éclat de transformation cache tout), teinte des formes
  évoluées corrigée ; sept mondes vus (salle et boss), pièges au sol repris. **Étape A terminée** ; prochaine : C.
- [x] **C. Performances mobile** : `bench_memory.gd`, `bench_draws.gd` et `bench_gfx.gd` en profil bas et moyen sur les sept
  mondes ; alléger ce qui dépasse les budgets de `CHANTIER.md` (étape 9), mesures avant/après consignées.
  **Fait** : `bench_gfx` Faible et Moyen sur les sept mondes (tableau dans `CHANTIER.md`) ; le monde 4 en Moyen doublait
  les triangles (décor fusionné qui perdait les réglages des menues pièces, `Kit.bake`) : 1 285 k → 739 k (`d2944f7`).
  `bench_memory` Faible et Moyen, OG et NEXT, sept mondes : pas de fuite, pics 178 à 291 Mo (`CHANTIER.md`).
  **Étape C terminée** ; prochaine : B.
- [x] **B. Chasse aux bugs** : lancer toute la batterie `tools/check_*.gd` et `tools/test_*.gd` (deux processus pour les tests
  réseau, sans `--headless` pour `check_nav` et `check_cursor`), corriger la cause de chaque échec, consigner le tableau.
  **Fait** : 73 des 74 tests lancés, tous à `FAILS: 0` ou verdict positif (tableau en section B). Seul échec, `test_friends` :
  en script outil, `FriendsClient` chargeait l'identité réelle du joueur (`friends.cfg`), envoyait sa présence au vrai
  service et faussait le test. Corrigé, et `DiscordPresence` isolé de même (`4c0be5b`). `check_cursor` lancé ensuite avec
  l'accord de l'utilisateur : test à corriger (voir le tableau), puis 74 sur 74. **Étape B terminée** ; prochaine : D.
- [ ] **D. S'arrêter** et attendre les retours de jeu (section 1). **En cours.**

Le reste dépend de l'utilisateur :

### 1. Traiter les retours de jeu
L'utilisateur joue `godot/VALIDATION_CHECKLIST.md`, d'abord les duels de boss (F10, équipement « max », désormais juste).
Valeurs dans `BALANCE.md`, constantes dans `GameData.gd` et `Boss.gd`. Une ligne passe en ✅ seulement sur son retour.

### 2. Tâche sans dépendance
Aucune en attente. Ne pas ouvrir de chantier sans demande de l'utilisateur.

## A. État du développement

**Terminé et testé automatiquement** : jeu OG solo, coop LAN (donjon partagé et énigmes), déconnexions, sauvegardes,
builds Windows et Linux.

**Codé, à valider en jeu (🟡)** : rééquilibrage ; 23 effets de salle ; NEXT 3D complet (héros, monstres, boss, décors,
hub, coop) ; attaque au clavier et curseur caché ; boucliers ; formes de boss (mondes 4 à 7 et Reflet) ; cinq armes
NG+ ; plafonds 10, 20, 30 ; inventaire ; navigation des menus ; HUD commun ; APK Android. NEXT est **jouable de bout en
bout, pas terminé**.

**Partiel ou absent** :
- Coop : des coffres et un marchand, mais ni casino, ni caisses, ni butin au sol (donc moins d'or qu'en solo, `BALANCE.md`).
- Android : jamais lancé sur un appareil. Pas de signature de production ni d'AAB. NEXT coupé par défaut sur mobile.
- Steam : guide seulement, pas d'App ID. Boss transformés : parties lumineuses en formes simples, choix voulu.

**Derniers changements fonctionnels** (`964527b`, `34a62ab`) :
- Créés : `Arsenal.gd`, `ui/CursorGuard.gd`, `ui/InventoryPanel.gd`, `ui/ItemIcon.gd`, `tools/check_combat.gd`,
  `check_boss_forms.gd`, `check_next_anim.gd`, `check_cursor.gd`, neuf sons `assets/sounds/sfx_{block,parry,guard_break,reaper,quake,void,star,curse,transform}.wav`.
- Modifiés : `GameData.gd`, `Player.gd`, `Boss.gd`, `World.gd`, `SharedWorld.gd`, `ui/GameHud.gd`, tout le cœur de
  `scripts/next/`, la bibliothèque sculptée (depuis découpée en `assets/next/sculpt_<famille>.res`), `tools/next_sculpt/export.gd`, `tools/sfxgen/main.go`.
- `9386056` : `packaging/make_packages.sh` (APK, zips sans l'outil `zip`).
- `32b02e4` : `GameData.free_when_done()` libère les gerbes de `BombFx.gd`, `Enemy.gd` et `Projectile.gd` par minuterie
  (elles restaient en mémoire en NEXT) ; `dev_apply_forge()` suit le plafond de la boucle testée ; `check_bombs.gd` joué
  dans les deux rendus.
- `6954db7` : version 0.9.0. `a64e985` : `NextStage.gd` ne lève plus d'erreur quand une salle perdue est rechargée.

**Architecture** : armes et boucliers sont définis une seule fois dans `Arsenal.gd`. Les formes de boss ajoutent leurs
pièces par `NextBosses.evolve()`, puis `NextKit.bake()` ; les pièces déjà cuites portent la marque `keep`.

**Binaires** : `dist/` du dossier principal, Windows, Linux et APK debug recompilés le 2026-12-19 avec le marchand en coop,
**version 0.9.0**, APK `version/code` 14. Démarrage vérifié sous Windows, sans interface ; APK jamais installé. Rien n'est
publié. Archives de `dist/packages/` refaites le même jour par `packaging/make_packages.sh`. **Les binaires plus anciens
contiennent la faille critique des sauvegardes : ne pas les diffuser.**

## B. Bugs, pistes et tests

**Bugs** : aucun connu. Versions coop : `NetManager.BUILD` (= `version/code`) est échangé par l'authentification de Godot avant
tout RPC ; un écart est refusé avec un message. Un jeu d'avant la fabrication 13 est écarté au bout de 6 s, et lui n'affiche que
« Connexion impossible ». Corrigés le 2026-12-18 : onze failles (`godot/SECURITY_AUDIT.md`) et les défauts listés en D.00.

**Pistes qui n'ont pas marché, à ne pas refaire**
- Compter sur `CPUParticles2D.finished` pour libérer un effet : jamais émis quand le monde 2D est masqué.
- Deviner quel tir a touché avec l'instantané de la simulation : le tir en a déjà disparu. On cherche parmi les modèles
  affichés (`NextStage._blame`).
- `SurfaceTool.append_from` sur un maillage étiré fausse les normales : utiliser `NextKit._placed`.
- HDR sans torche dynamique : donjon noir. Passer par `GameData.world_fx()`.
- `dev_run` pour protéger les sauvegardes dans un test : le menu le lève. C'est `GameData.sandbox` qui protège.
- Très longues commandes en ligne : refusées par le shell Windows. Écrire un script.
- `sculpt.js` : manque parfois de mémoire. Relancer, après avoir supprimé l'ancien résultat.

- Lancer `check_combat` dans une fenêtre, même hors écran : le vrai curseur remplace la souris simulée et six vérifications
  échouent à tort. Toujours `--headless` (seuls `check_nav` et `check_cursor` ont besoin d'une fenêtre).
- Chercher un curseur retenu par une fenêtre de test hors écran : mesuré le 2026-12-15 (sonde Windows, 6 s de combat),
  elle ne passe jamais au premier plan et ne retient pas le curseur. Godot y déclare pourtant `has_focus()` vrai :
  inutilisable pour un test.

**Hypothèses non vérifiées**
- Gros coups en NEXT bridés par le plafond de dégâts par coup des boss.
- Curseur en plein écran et avec deux écrans ; manette réelle ; NEXT sur PC modeste.

**Résultats des tests**
| Quand, sur quel code | Résultat |
|---|---|
| 2026-12-19, marchand en coop : batterie sans interface (72 tests, dont `test_coop_merchant`, port 24565), sept parties à deux processus, trois exports, exe démarré sans interface ; captures des deux modes en OG et en NEXT relues. `test_friends` non lancé (service local absent) | OK |
| 2026-12-18, contrôle de version coop : `test_coop_version` (nouveau, port 24565), batterie sans interface, sept parties à deux processus ; le code de `b67cf20` est bien refusé comme hôte et comme invité. `test_friends` non vérifié (service local absent) | OK |
| 2026-12-18, coffres coop : 70 tests sans interface (dont `test_coop_chests`), sept parties à deux processus, trois exports, exe démarré sans interface ; captures des deux modes en OG et en NEXT relues | OK |
| 2026-12-18, fin d'audit (Mage compris) : batterie de 70 tests hors réseau, `test_friends` avec le service local, `check_nav` en fenêtre hors écran ; `test_monkey` (81 mondes battus, boucle 17, plus deux graines après le réglage du Mage) ; tests Go | `FAILS: 0` ou verdict positif |
| 2026-12-18, sept lancements à deux processus (`test_coop_net`, `check_next_coop`, `check_next_puzzle`, `test_coop_drop` × 4), sur le code final ; plus aucun faux signalement de triche dans les journaux | `FAILS: 0` des deux côtés |
| 2026-12-18, `bench_gfx` (mondes 2, 4, 7, quatre profils), `bench_memory` Ultra : OG stable sur près de deux tours (183 Mo) ; NEXT stable aussi (monde 4 : 616 puis 620 Mo, pic 652 Mo) | OK |
| 2026-12-18, audit sécurité : `test_save_safety` (nouveau ; son témoin exécute bien le code piégé, la voie du jeu le refuse), `test_anticheat` (13 vérifications nouvelles), `check_{compile,transfer,discord,launch_flow}`, `test_{launch,bugpass,menuflow,coherence,class}` ; à deux processus `test_coop_net`, `check_next_coop`, `check_next_puzzle`, `test_coop_drop` (quatre scénarios) ; `secscan` (règle nouvelle vérifiée sur un témoin), `go vet` des deux services | `FAILS: 0` ; `shared_client_leave` d'abord à 2 échecs (port 24565 encore tenu par le test précédent), 0 relancé seul |
| 2026-12-16, binaires et archives refaits depuis `86b4eef` (APK code 9) : trois exports sans erreur, exe démarré sans interface, copies identiques dans le `dist/` principal, droits du zip Linux lus, `sha256sum -c` | OK |
| 2026-12-15, étape B sur `ac08bd1` : 68 tests à un processus (`check_*`, `test_*`, sans fenêtre), `check_nav` en fenêtre hors écran, et à deux processus `test_coop_net`, `test_coop_drop` (quatre scénarios), `check_next_coop`, `check_next_puzzle` | `FAILS: 0`, sauf `test_{bossdlg,omen,daily_obj}` (verdict positif) et `test_friends` (ligne suivante) |
| 2026-12-15, `4c0be5b` : `test_friends` avec le service Go local en mémoire (`go run . -addr 127.0.0.1:8099`) | verdict positif (avant : délai dépassé, identité réelle chargée) |
| 2026-12-15, `4c0be5b` : `check_discord` (deux vérifications nouvelles, la première échoue sur l'ancien code), `check_compile`, `test_{launch,menuflow,friends_avatar}` | `FAILS: 0` |
| 2026-12-16, `check_cursor` (vraie souris, fenêtre à l'écran) | `FAILS: 2` puis `FAILS: 0` : le bac à sable met toute fenêtre de script hors écran, `warp_mouse` visait donc hors de l'écran. Le test ramène désormais sa fenêtre à l'écran ; le jeu n'était pas en cause |
| 2026-12-15, pièges au sol : `check_{compile,next,next_rooms}`, `bench_draws -- 5` (459 appels, sans erreur après correction de l'outil) | `FAILS: 0` |
| 2026-12-15, teinte des formes évoluées : `check_{compile,next,boss_forms,next_moves,next_anim}` ; gros plans `formes2`, `formes3` | `FAILS: 0` |
| 2026-12-15, étole des lanceurs + sculpture refaite : `check_{compile,next,next_moves,weapons,next_anim,boss_forms}` ; capture `foes` | `FAILS: 0` |
| 2026-12-15, cercles runiques des boss : `check_{compile,next,boss_forms,next_anim}` ; capture `bosses` (fenêtre sans focus) | `FAILS: 0` |
| 2026-12-15, présence Discord : deux états coup sur coup ne se chevauchent plus (le dernier attend la fin de l'envoi) ; `check_discord` (nouveau, échoue sur l'ancien code), `check_compile`, `test_launch` | `FAILS: 0` |
| 2026-12-15, binaires et archives refaits depuis `0f2816a` (APK code 8) : exe démarré, droits du zip Linux lus, `sha256sum -c` | OK |
| 2026-12-15, « Esquive totale » (`pacifist_room`) : condition « salle de combat du cycle maudit nettoyée sans dégât », solo (`World`) et coop (`SharedWorld`, par poste) ; `check_compile`, `test_ach` (nouvelle vérification), `test_launch`, `check_combat`, `test_coop_net` et `test_coop_drop` à deux processus | `FAILS: 0` |
| 2026-12-15, archives : `make_packages.sh` sous Windows (repli sur le tar intégré), droits du zip Linux lus, binaires extraits identiques aux originaux, `sha256sum -c` | OK |
| 2026-12-15, motifs muraux : `check_{compile,next,next_rooms,next_hub,next_anim,combat}`, `test_launch` ; `bench_draws` mondes 1, 3, 4, 5 (+5 à +10 appels) ; binaires recompilés (APK code 7), exe démarré | `FAILS: 0` |
| 2026-12-15, gerbes et colonne : `check_{compile,next,next_anim,next_rooms,boss_forms,combat}`, `test_launch` | `FAILS: 0` |
| 2026-12-15, ambiance (monde 2 « Glacier », colonnes, monolithes, rosaces, caisses) : `check_{compile,next,next_rooms,next_hub,next_ui,next_anim,combat}`, `test_launch`, `check_next_coop` à deux processus | `FAILS: 0` |
| 2026-12-15, ondes au sol : `check_{compile,next,next_anim,next_rooms,boss_forms,combat}`, `test_launch` ; binaires Windows, Linux et APK (code 6) recompilés | `FAILS: 0` |
| 2026-12-14, capes, éclat, lave : `check_{compile,next,next_anim,next_motion,next_moves,next_rooms,next_hub,boss_forms,weapons,combat}`, `test_launch`, et à deux processus `check_next_coop` | `FAILS: 0` |
| 2026-12-13, appels de dessin : `check_{compile,next,next_rooms,next_hub,next_motion,next_ui,boss_forms}`, `test_launch`, et à deux processus `check_next_coop`, `check_next_puzzle` | `FAILS: 0` |
| 2026-12-13, interface : `check_{compile,next_ui,hud,mobile_ui,touch,room_fx,next,next_anim,next_motion,next_moves,next_rooms,next_hub,combat,boss_forms}`, `test_{events,launch}`, et à deux processus `check_next_coop`, `test_coop_net`, `check_next_puzzle` | `FAILS: 0` |
| 2026-12-13, animations : `check_{compile,next,next_anim,next_moves,next_rooms,next_motion,next_hub,boss_forms,weapons,combat}`, et à deux processus `check_next_coop` | `FAILS: 0` |
| 2026-12-13, tirs, mondes 4 et 7, halos : `check_{compile,next,next_anim,next_moves,next_rooms,weapons,boss_forms,gfx,room_fx,combat}`, `test_launch`, et à deux processus `check_next_coop`, `test_coop_net`, `test_coop_drop`, `check_next_puzzle` | `FAILS: 0` |
| 2026-12-13, lot NEXT (modèles, salles) : `check_{compile,next,weapons,next_moves,next_rooms,boss_forms,next_anim,gfx,room_fx,combat,hud,mobile_ui,launch_flow,nav}`, `test_{doors,ach,launch}`, et à deux processus `test_coop_net`, `test_coop_drop`, `check_next_coop`, `check_next_puzzle` | `FAILS: 0` |
| 2026-12-13, tests réécrits : `test_{ach,ai,anim,class}`. 13 sabotages du code du jeu, tous détectés | `FAILS: 0` |
| 2026-12-13, `a64e985` : `check_{compile,launch_flow,next,next_rooms,bombs}` ; `6954db7` : `check_mobile_ui`, `test_launch` | `FAILS: 0` |
| 2026-12-13, `32b02e4` : `check_{bombs,compile,next,next_rooms,combat,weapons,boss_forms}`, `test_{devjump,bugpass,launch}`, et à deux processus `test_coop_net`, `check_next_coop`, `test_coop_drop` (quatre scénarios) | `FAILS: 0` |
| 2026-12-12, `9386056` : `check_{merchant,portal,puzzle_mode,room_fx,world_start}`, `test_{abyss,anticheat,audio,avatar,boss_anim,boss_baked,bosshit,bossmech,bosssig,bugpass,coop_stats,coopevents,curse,curse_ending,death,doors,events,forge,forge_ui,friends_avatar,hub_classswap,launch,menuflow,music_crossfade,nav,pause,portraits,projvisual,relics,roomclear,world_music}` | `FAILS: 0` |
| idem : `test_{bossdlg,omen,daily_obj}` | verdict positif |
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
- Visée à la souris (décision du 2026-12-13, remplace la visée au clavier), au stick ou au doigt. Le bouclier fait face à la visée.
- NEXT : on améliore la réalisation des modèles, jamais leur design (`CHANTIER.md`, règle permanente).
- Boss : formes multiples dès le monde 4, vie pleine à chaque forme. Boss à trois salles au moins du départ.
- Plafonds d'amélioration de 10 par boucle. Au-delà du plafond, les niveaux d'une ancienne
  sauvegarde sont ignorés à l'usage, pas effacés.
- Rythme NEXT ralenti à dégâts par seconde égaux. Coop : la mort du boss termine la session.
- L'APK se distribue en Wi-Fi local uniquement. « Packages distants » désignait les builds du `dist/` principal : pas
  de publication en ligne.

## E. État Git

- Branche de travail : `claude/interesting-austin-166358`. `main` et `mission-systemes` suivent `origin`.
- Derniers commits fonctionnels : `5e9e053` (souris, bouclier), `f5073ba` (boucles NG+, reprise), `cfcdba8` (profils), `fbd336a`
  (mobile), puis le lot NEXT du 2026-12-13. Binaires : voir plus haut.
- Worktree : seuls des `.uid` ne sont pas suivis. Aucun stash, aucun conflit.
- **Dossier principal, modifications de l'utilisateur à préserver** : environ 80 `.import` modifiés, des `.uid`,
  `godot/tools/_repro_player.gd` et `godot/tools/repro_w4.gd`.
- Changer de version : `config/version` (`project.godot`), puis dans `export_presets.cfg` `file_version`, `product_version`,
  `version/name`, `version/code`, et `NetManager.BUILD` (égal à `version/code`). L'éditeur retire de `project.godot` les réglages égaux aux valeurs par défaut : normal.
