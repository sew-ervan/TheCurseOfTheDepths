# The Curse of the Depths : règles permanentes du projet

Rogue-lite d'action en vue de dessus, Godot 4.7 / GDScript. Auteur affiché : **Ervan34** (git : `sew-ervan`).
Ce fichier ne contient que du **durable**. L'avancement, les bugs et la prochaine tâche sont dans [`HANDOFF.md`](HANDOFF.md).

## Démarrer une session

1. Lire `HANDOFF.md`, puis ce fichier.
2. `git status` et `git log --oneline -5`.
3. Repérer les fichiers de la « Prochaine étape exacte » et ne lire que ceux-là.
4. Reprendre à l'étape indiquée. Ne pas rescanner tout le projet ni refaire une analyse déjà consignée.
5. Si `HANDOFF.md` contredit le code : le code a raison. Vérifier, corriger `HANDOFF.md`, puis continuer.

## Gérer le contexte et passer le relais

- **Seuil** : préparer la relève dès 50 à 60 % de contexte, ou après une sous-tâche importante, avant d'ouvrir un
  gros chantier. Ne jamais rogner sur la qualité pour prolonger une session.
- `/context`, `/clear`, `/compact` et `/rewind` sont tapées par l'utilisateur. Ne jamais prétendre les avoir
  exécutées : demander à l'utilisateur de les lancer, en disant laquelle et pourquoi.
  - `/clear` : session chargée ou nouvelle tâche importante. `HANDOFF.md` doit être à jour et commité **avant**.
  - `/compact <objectif précis>` : même tâche à poursuivre. Pas de compactions en série : préférer `/clear`.
  - `/rewind` : mauvaise piste récente. Vérifier d'abord quels fichiers seront touchés.
- **Avant chaque relève** : fichiers réellement modifiés, état Git, `HANDOFF.md` comparé au code, relecture, prochaine
  étape exécutable sans nouvelle analyse (fichiers, changement attendu, critères de fin, dépendances).
- `HANDOFF.md` décrit l'état réel : aucune fonctionnalité, aucun test ni changement inventé. On n'en retire que ce
  qui est périmé ; l'historique durable va dans `godot/ROADMAP.md`.

## Règles de travail

- Corriger la **cause réelle**, pas le symptôme. Pas de contenu provisoire (« placeholder »).
- Ne pas supprimer de code fonctionnel pour se simplifier la tâche, ni toucher aux systèmes non concernés, ni changer
  l'architecture sans raison exposée.
- Décider seul des choix techniques et graphiques raisonnables. Signaler clairement ce qui exige l'utilisateur.
- **Un test n'est réussi que s'il a été exécuté et que son résultat a été lu.** Ce qui n'a pas été joué reste 🟡
  (`godot/ROADMAP.md`, `godot/VALIDATION_CHECKLIST.md`) : ne jamais écrire « validé en jeu » à la place de l'utilisateur.
- Commandes courtes, chaque test sous 5 minutes. Pas de campagne de tests refaite sans raison.
- Réponses et textes de suivi en français.

### Interdits
- Le vrai nom ou l'e-mail de l'auteur, où que ce soit. **Le dépôt GitHub est public** : pas de donnée personnelle,
  d'adresse réseau locale ni de secret dans un fichier versionné.
- Toute mention de Claude ou d'une IA **dans le jeu**.
- Publier (Steam, itch.io, release GitHub, Google Play) sans demande explicite. Déclarer le jeu prêt à vendre tant
  que les licences tierces ne sont pas confirmées (`godot/legal/`).
- Ressources payantes ou sans licence claire : gratuit et CC0, ou création originale.
- Afficher le contenu de `user://friends.cfg` (adresse et jeton de service).

## Architecture

| Chemin | Rôle |
|---|---|
| `godot/autoload/GameData.gd` | état de run et méta, équilibrage, sauvegardes, sons, textes FR/EN (`L()`), réglages, mobile |
| `godot/autoload/NetManager.gd` | coop LAN ENet : port 24565, 4 joueurs, graine et mode partagés |
| autres autoloads | `Social`, `FriendsClient`, `DiscordPresence`, `BossDialogue`, `AIBrain`, `UI`, `Secret` |
| `godot/scripts/Main.gd` | écrans et navigation : menu, hub, donjon, mort, victoire |
| `World.gd` + `Room.gd` | donjon solo |
| `SharedWorld.gd` / `CoopWorld.gd` | coop « donjon partagé » / coop « énigmes » |
| `Player.gd`, `Enemy.gd`, `Boss.gd`, `Projectile.gd` | simulation 2D, seule source des règles |
| `Arsenal.gd`, `RoomFx.gd` | armes et boucliers / effets de salle |
| `scripts/ui/GameHud.gd` | HUD commun aux trois mondes |
| `scripts/next/` | rendu 3D NEXT |
| `godot/tools/` | tests, captures, générateurs (Go, Node) ; exclu des exports |
| `server/`, `packaging/` | services Go optionnels / distribution |
| `legacy/`, `archive/` | ancien C++/SFML et anciens visuels : référence seulement |

### OG (2D) et NEXT (3D)
- Même jeu, deux rendus. **OG est le défaut** et doit rester complet. NEXT **lit** la simulation et n'y écrit jamais de
  règle : seul contrat, `scripts/next/NextBridge.gd` (1 m = 64 px).
- Seul écart de rythme admis : `Player._pace` allonge les coups en NEXT, à dégâts par seconde égaux.
- Toute fonctionnalité visible doit être traitée dans les **deux** rendus, en solo et en coop.
- En NEXT, le monde 2D est masqué : ne pas compter sur un nœud 2D invisible pour s'animer ou se libérer tout seul
  (`CPUParticles2D.finished` n'est alors jamais émis).
- Après tout changement de modèle 3D, refaire la sculpture (ci-dessous), sinon retour **silencieux** aux formes simples.
- `CanvasLayer` : couche < 5 = ambiance, masquée en NEXT ; ≥ 5 = interface, gardée dans la zone sûre sur mobile. Effet
  plein écran : `set_meta("fullscreen_fx", true)`. Lignes en haut à gauche : `GameData.hud_column()`.

### Multijoueur
- L'hôte fait autorité : il valide et borne chaque RPC (émetteur, index, portée, dégâts). Ne jamais croire un client.
- Même graine, même boucle NG+ et même difficulté sur tous les postes, imposées par l'hôte.
- `NetManager.active` distingue coop et solo ; `has_multiplayer_peer()` est trompeur.
- Les hôtes et invités peuvent mélanger OG et NEXT. Toucher au réseau impose les tests à deux processus.

### Sauvegardes (`user://`)
- `meta.cfg` (progression), `run.cfg` (run en cours), `settings.cfg`, `social.cfg`, `friends.cfg`, `secret.cfg`,
  `discord.cfg`. Ne jamais casser une sauvegarde existante : toute nouvelle clé a un défaut, toute lecture est bornée.
- `loop_count` n'est remis à zéro que par `GameData.start_new_run()`.
- `GameData.sandbox` s'active seul avec `--script` (build debug) : écritures disque bloquées, et ni `FriendsClient` ni
  `DiscordPresence` n'y lisent l'identité réelle du joueur ou ne joignent ses vrais services. Ne pas le lever.

### Sécurité et performance
- Aucun secret dans le code. Aucun service exposé hors du réseau local ; l'APK ne se sert qu'en Wi-Fi
  (`packaging/serve_apk_lan.ps1`). Ne pas désactiver le pare-feu. Détails : `godot/SECURITY_AUDIT.md`.
- Cible : 60 i/s. Chaque effet créé doit être libéré, borné, et respecter la Qualité 3D et la densité de particules.
- HDR et lueurs passent par `GameData.world_fx()` : activés sans la torche, ils rendent le donjon noir.

## Conventions de code
- GDScript typé quand c'est utile, tabulations, commentaires en français qui expliquent le **pourquoi**.
- Textes affichés en français **et** en anglais.
- Réutiliser les aides existantes (`GameData.play_sfx`, `UI`, `NextKit`) avant d'en créer.
- Équilibrage : constantes dans `GameData.gd` / `Arsenal.gd`, raison consignée dans `godot/BALANCE.md`.

## Commandes
Depuis `godot/`, en Bash. `$GODOT` = exécutable **console** de Godot 4.7 (chemin propre à la machine, non versionné).

```bash
timeout 60 "$GODOT" --headless --path . --script tools/check_compile.gd   # compilation
timeout 60 "$GODOT" --headless --path . --script tools/<test>.gd          # un test : attendre « FAILS: 0 »
timeout 120 "$GODOT" --headless --path . --import                          # après ajout d'un son ou d'une image
```

- `check_nav.gd` et `check_cursor.gd` se lancent **sans** `--headless`.
- Les tests tournent avec les réglages réels de la machine (OG ou NEXT compris) : fixer `gd.render_mode` si cela compte.
- Dans un test, charger les scènes par `load()` après `await process_frame`, jamais `preload`, et toujours finir par `quit()`.
- Deux processus (`test_coop_net`, `test_coop_drop`, `check_next_coop`, `check_next_puzzle`) : lire l'en-tête du test, puis

```bash
(timeout 80 "$GODOT" --headless --path . --script tools/T.gd -- host > h.log 2>&1 &); sleep 1
timeout 70 "$GODOT" --headless --path . --script tools/T.gd -- client > c.log 2>&1
```

- Captures, sans `--headless` : `tools/shot_next_actors.gd -- <image> heroes|armes|ng|boucliers|garde|foes|bosses|formes2|formes3`
  et `tools/shot_next_rooms.gd -- <dossier> <monde 0-6> boss|salle|depart|hub`.
- Mouvements, image par image : `tools/shot_next_motion.gd -- <image> heroes|foes|bosses <geste> [numéros]` (liste en tête du fichier,
  avec `--fixed-fps 60`) ; `check_next_motion.gd` vérifie pieds au sol, armes tenues et coups calés sur la simulation.
- Sculpture des modèles : trois étapes décrites en tête de `tools/next_sculpt/export.gd` (`dump`, `node sculpt.js`, `pack`).
  Supprimer l'ancien fichier de maillages avant : Node peut manquer de mémoire et l'ancien serait réemballé sans erreur.
- Sons : `cd tools/sfxgen && go run . ../../assets/sounds`, puis `--import`.

Compilation (écrit dans `dist/` du checkout courant, non versionné) :

```bash
"$GODOT" --headless --path . --export-release "Windows Desktop"
"$GODOT" --headless --path . --export-release "Linux"
"$GODOT" --headless --path . --export-debug "Android"
```

Depuis un worktree, recopier ensuite les binaires dans `dist/` du **dossier principal**, c'est là que l'utilisateur les
prend. Archives : `packaging/make_packages.sh`. Monter ensemble `version/code`
(`export_presets.cfg`) et `NetManager.BUILD` à chaque nouvel APK **et** à chaque changement de RPC ou de génération : la coop
refuse deux numéros différents (`test_coop_version.gd`).

## Git
- Travailler sur la branche du worktree, puis fusionner dans `main` et `mission-systemes`, et pousser. Jamais de push forcé.
- Indexer des chemins explicites ou `git add -u` sur des dossiers précis, jamais `git add -A` : des `.uid` et `.import`
  non suivis traînent. Un nouveau son ou une nouvelle image se commite **avec** son `.import`.
- Le dossier principal contient des modifications de l'utilisateur non commitées : ne pas les écraser.
- Message de commit en français ; ne commiter que ce qui a été vérifié.

## Documents de référence
`godot/ROADMAP.md` (état par sujet) · `godot/VALIDATION_CHECKLIST.md` (à jouer) · `godot/BALANCE.md` (valeurs et raisons) ·
`godot/MULTIPLAYER_DESIGN.md` · `godot/SECURITY_AUDIT.md` · `godot/PATCHNOTE.md` · `godot/legal/` (licences)
