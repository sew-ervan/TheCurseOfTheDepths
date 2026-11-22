# The Curse of the Depths — Design Multijoueur (coop)

> Document de design. Décisions prises : **cible = salles séparées (façon Zelda
> Triforce Heroes)**, **connexion IP directe / LAN d'abord**, **premier prototype
> = 2 joueurs dans la MÊME salle en LAN** (valider le netcode avant la complexité).
> Édition **payante** (Steam) ; la version solo reste gratuite/don sur itch.io.

---

## 1. Vision & piliers

Coop 2–4 joueurs dans les Profondeurs. Le sel du mode : les joueurs **explorent
des salles différentes en même temps** et doivent **coopérer à distance** (clés
partagées, énigmes qui traversent les salles), avant de **converger dans la salle
du boss** pour l'affrontement final.

Piliers :
1. **Interdépendance** — ce que fait un joueur débloque la progression d'un autre.
2. **Gameplay "à l'ancienne"** conservé (mêlée/tir/dash, mêmes classes).
3. **Accessible** — rejoindre en une IP (LAN), difficulté qui s'adapte au nombre.

---

## 2. Modèle réseau (netcode)

- **API haut niveau de Godot 4** : `ENetMultiplayerPeer`, RPC (`@rpc`),
  `MultiplayerSynchronizer`, `MultiplayerSpawner`.
- **Autorité à l'hôte** (host-authoritative) : un joueur héberge et fait tourner
  la simulation qui fait foi (ennemis, boss, dégâts, loot, clés, portes, énigmes).
  Les clients **envoient leurs intentions** (input, demandes d'attaque) et
  **reçoivent l'état**. Simple, anti-triche, pas de désynchro sur 2–4 joueurs.
- **Mouvement** : le joueur local est **prédit** chez son propriétaire (réactif),
  l'hôte valide/synchronise. (MVP possible en 100 % hôte-autoritaire, puis on
  ajoute la prédiction.)
- **Transport** : IP directe / LAN via ENet au départ. Le vrai online (hors LAN)
  demandera du **port forwarding** OU le **réseau Steam** (SteamNetworkingSockets
  via GodotSteam) — c'est l'argument pour faire Steam à la sortie payante.

---

## 3. Impact sur l'architecture actuelle

| Élément actuel | Évolution multi |
|---|---|
| `GameData` (autoload) | + infos session : `is_host`, `local_id`, liste des peers {id → {nom, classe, prêt}} |
| **`NetManager`** (NOUVEAU autoload) | héberge/rejoint, spawn un `Player` par peer, gère connexions/déconnexions |
| `Main` (états) | + écrans **Héberger / Rejoindre / Lobby** (choix de classe, "prêt") à côté du flux solo |
| `World` | devient **simulé par l'hôte** ; à terme gère **N salles actives** (une par joueur) ; `MultiplayerSpawner` pour salles/ennemis |
| `Player` | `set_multiplayer_authority(peer_id)` ; input lu **seulement chez le propriétaire** ; position/anim via `MultiplayerSynchronizer` |
| `Enemy` / `Boss` | autorité = **hôte** (id 1) ; l'IA ne tourne QUE sur l'hôte ; état (pos/PV/anim) synchronisé aux clients ; dégâts résolus par l'hôte |
| `Room` | identifiée par (monde, grille) ; **plusieurs actives** à la fois ; loot/clés/portes/énigmes autoritaires hôte |

Le refactor clé, déjà à moitié amorcé en solo : **découpler l'input du `Player`**
(pour qu'il puisse venir du réseau) et **faire résoudre les dégâts au propriétaire
de la salle** (déjà le cas : `Room` centralise mêlée/projectiles).

---

## 4. Mécaniques coop distinctives (cible : salles séparées)

- **Spawn en salles différentes** : à l'entrée du donjon, chaque joueur reçoit une
  **salle de départ distincte**. Toutes ces salles sont "actives" et simulées par
  l'hôte en parallèle. Chaque client suit **sa propre caméra**.
- **Clés partagées (Triforce)** : un **pool de clés commun**. N'importe qui ramasse
  une clé → le compteur d'équipe monte. Les portes verrouillées puisent dans le pool.
  Certaines portes de la salle de A s'ouvrent avec une clé trouvée par B.
- **Énigmes qui traversent les salles** : une plaque/levier dans la salle de A
  ouvre une grille dans la salle de B. L'hôte résout et diffuse l'état.
- **Converger pour le boss** : après l'exploration séparée, un chemin mène tous les
  joueurs dans **une salle de boss commune** (climax partagé).
- **Porter ses alliés** : quand deux joueurs sont dans la même salle, l'un peut
  **porter l'autre** (allié à terre ou volontaire) ; état réseau porté/porteur.
- **À terre & réanimation** : PV à 0 = **"à terre"** (pas mort) tant qu'un allié est
  debout ; un allié réanime en atteignant le corps. La run échoue seulement si **tous**
  sont à terre. (Choix design coop — évite le "spectateur frustré".)
- **Tir ami On/Off** : option de session ; l'hôte applique (les projectiles/mêlée
  touchent les alliés seulement si activé).
- **Difficulté auto** : multiplicateur selon le nombre de joueurs
  (×1 / ×1.6 / ×2.2 / ×2.8 pour 1/2/3/4), **cumulé** au multiplicateur de difficulté
  existant. S'ajoute proprement à `Enemy._configure_type` / `Boss._configure_type`.

---

## 5. Qui décide quoi (autorité)

| Donnée | Autorité | Synchronisation |
|---|---|---|
| Déplacement d'un joueur | Propriétaire (prédit) | `MultiplayerSynchronizer` (pos, vel, facing, frame) |
| Attaque / tir / dégâts | **Hôte** (client demande par RPC) | l'hôte applique, diffuse PV/mort |
| Ennemis, boss (IA, PV, mort) | **Hôte** | synchro pos/PV/anim ; pas d'IA côté client |
| Loot, clés, portes, énigmes | **Hôte** | RPC d'événements + état partagé |
| Musique, HUD, particules, caméra | **Local** | non réseau |

---

## 6. Plan de phases (incrémental)

- **Phase 0 — Préparer l'autorité (en solo).** Découpler l'input du `Player`
  (source injectable), confirmer que `Room` résout tous les dégâts. Aucun risque,
  aucune régression solo. *Prépare tout le reste.*
- **Phase 1 — MVP : 2 joueurs, MÊME salle, LAN.** ← *ton premier jalon.*
  `NetManager` (héberger/rejoindre par IP), lobby (choix de classe + prêt), spawn de
  2 `Player` dans une salle, synchro mouvement + combat + ennemis. **But : prouver le
  netcode de bout en bout.** Tir ami off, pas encore de clés/énigmes.
- **Phase 2 — Salles séparées + caméra par joueur.** `World` simule plusieurs salles
  actives ; chaque client suit son joueur ; ennemis de toutes les salles synchronisés.
  *Le gros pas d'architecture vers le modèle cible.*
- **Phase 3 — Clés partagées + portes + énigmes cross-salle.** Pool de clés commun,
  portes verrouillées, leviers/plaques inter-salles. *Le cœur Triforce Heroes.*
- **Phase 4 — Ressenti coop.** À terre/réanimation, porter les alliés, tir ami On/Off,
  difficulté auto par nombre de joueurs, salle de boss commune.
- **Phase 5 — 3–4 joueurs + Steam.** Montée à 4, gestion des déconnexions, puis
  **lobbies Steam (GodotSteam)** (inviter des amis, réseau NAT-friendly) pour la
  sortie payante.

---

## 7. Risques & points ouverts

- **Online hors LAN** : ENet seul exige du port forwarding. Le confort "inviter un
  ami" viendra du **réseau Steam** (Phase 5). LAN/IP directe marche sans rien.
- **Coût de synchro des salles séparées** : plusieurs salles simulées + synchro
  d'ennemis. À surveiller ; borne le nombre d'ennemis actifs par salle.
- **Sauvegarde de run en multi** : reportée. Le MVP multi n'aura **pas** de reprise
  mi-partie (la session vit tant que l'hôte est là).
- **Déconnexion de l'hôte** = fin de session (pas de migration d'hôte au début).
- **Écran** : chacun sur **son propre écran** (online). Le splitscreen local est une
  autre fonctionnalité, hors périmètre pour l'instant.

---

## 8. Monétisation

- **Base solo** : gratuite / don sur itch.io (déjà en place, C++ et Godot).
- **Édition multi payante** (Steam) : le multi est la valeur ajoutée. GodotSteam pour
  lobbies, invitations, réseau, succès. Le prix se justifie par le mode coop complet.

---

## 9. État d'avancement

**Phase 0 + socle Phase 1 : FAITS (2026-07).**
- `NetManager` (autoload) : héberger/rejoindre LAN (ENet, port 24565), liste des joueurs
  synchronisée (RPC), choix de classe, "prêt", démarrage diffusé. Hôte-autoritaire.
- `Player` réseau : autorité = propriétaire, input lu seulement chez lui, caméra locale,
  position/état synchronisés par RPC (`_net_sync`, non fiable ordonné). Torche par joueur.
- `CoopWorld` (`scenes/CoopWorld.tscn`) : arène partagée, `MultiplayerSpawner` réplique un
  Player par peer (spawn côté hôte, après court délai anti-race).
- `Main` : écrans **Multijoueur → Héberger / Rejoindre (IP) → Salon** (classes + prêt +
  démarrer) ; le solo est intact.
- **Validé** par tests deux-processus (127.0.0.1) : liste des joueurs `peers=2` des deux
  côtés, puis démarrage coop `players=2` répliqués chez le client.

**Phase 1 COMPLÈTE (2026-07)** — ennemis + combat synchronisés :
- Ennemis spawnés par l'hôte via `MultiplayerSpawner.spawn_function` (le TYPE/position sont
  répliqués → les clients recréent le bon ennemi) ; IA sur l'hôte seulement, position+PV
  diffusés (`_enemy_sync`) ; clients interpolent.
- Combat mêlée **résolu par l'hôte** : chaque joueur diffuse son état d'attaque
  (`is_attacking`/`attack_id`/`melee_rect`) ; `CoopWorld` (hôte) applique les coups aux
  ennemis (id d'attaque unique par joueur). Dégâts de contact subis côté client (santé
  propriétaire-autoritaire).
- **Difficulté auto** : nombre d'ennemis = 3 + 2×joueurs.
- **Validé** (tests 2 process) : `players=2 enemies=7 e0_type=3` identiques hôte/client ;
  mêlée hôte tue un ennemi (15 PV, 25 dégâts).

**Projectiles synchronisés (FAIT)** : host-autoritaire. Un client demande un tir par RPC
(`request_projectile`) → l'hôte spawn via `ProjectileSpawner.spawn_function` (répliqué) ;
l'hôte simule le déplacement + résout les impacts sur les ennemis ; les clients interpolent
(`_proj_sync`). Le Mage joue donc en coop. NB : l'hôte tire en direct (pas de RPC à soi-même).
**Validé** 2 process : client Mage tire → `max_projectiles=1` des deux côtés.

**➡️ PHASE 1 TERMINÉE.** Coop LAN jouable : connexion/salon, joueurs + ennemis + mêlée +
projectiles + contact, difficulté auto. Ennemis à distance (Shooter/Sorcerer/Boss) et leurs
projectiles→joueur : à activer en réutilisant le même canal (hôte spawn + dégât joueur par RPC).

**PHASE 2 FAITE (salles séparées + caméra par joueur)** : approche simple et robuste —
UNE scène monde, les salles **juxtaposées horizontalement** (salle `i` à `x = i × stride`,
stride = ROOM_SIZE.x + 400). Chaque entité **déduit sa salle de sa position x** (helpers
`GameData.room_index_at/room_origin/room_stride`), donc clamp/caméra/ciblage deviennent
« par salle » sans re-câbler, et la mêlée/les tirs restent résolus **spatialement** (salles
trop éloignées pour interférer). `CoopWorld` bâtit N salles (déterministe sur tous les peers,
biome par salle), 1 joueur par salle, 5 ennemis par salle. Solo = salle 0 (rétro-compatible).
**Validé** 2 process : `rooms=[0,1]`, `enemies=10`, `orphans=0`, caméras `cam_left` 0 et 2000.

**PHASE 3 FAITE (cœur Triforce Heroes)** : dans `CoopWorld`, chaque salle a un **levier**
(gauche), une **porte** (milieu, barrière physique), une **zone d'arrivée** (droite) et une
**clé** partagée. Mécanique croisée : **le levier de la salle `i` ouvre la porte de la salle
`(i+1)`** → chacun dépend de son voisin. Interaction locale (E) → RPC hôte `request_pull_lever`
→ l'hôte recalcule les portes et diffuse (`net_set_gates`, `net_set_lever`, call_local).
**Clés partagées** : compteur d'équipe `_team_keys`, collecte détectée par l'hôte, diffusée
(`net_collect_key`). **Objectif** : tous les joueurs dans LEUR zone verte → `net_win` (victoire
coop synchronisée). Tout host-autoritaire. **Validé** 2 process : `gates=[true,true]` (leviers
croisés), `keys=2`, `won=true` des deux côtés.

**PHASE 4 — salle de boss commune (FAITE)** : quand l'objectif Phase 3 est atteint
(tous à leur zone), l'hôte déclenche `net_boss_begin` → chaque peer téléporte SON joueur
dans une **salle de boss commune** (salle nue à l'index `_n`, après les salles joueurs) ;
l'hôte y fait apparaître un **boss synchronisé** (`Boss` a reçu la synchro coop : client
interpole, hôte cible le joueur le plus proche + diffuse `_enemy_sync` ; projectiles/invocations
du boss désactivés en coop). Tous combattent ensemble (mêlée/tir/contact déjà gérés en salle
partagée). Boss vaincu → `net_win` = victoire coop → `session_ended` → Main revient au menu.
La caméra locale suit le joueur au changement de salle (`Player._update_camera_room`).
**Validé** 2 process : boss_started/won=true, boss présent, joueurs en salle `_n`.

**PHASE 4 COMPLÈTE** : (a) salle de boss commune (ci-dessus). (b) **À terre + réanimation** :
PV à 0 en coop → `is_downed` (pas mort), `net_set_downed` synchro (sprite couché, ennemis
l'ignorent) ; un allié debout à proximité 2 s → l'hôte déclenche `net_revive` (mi-vie).
(c) **Porter un allié** : interact près d'un allié à terre → l'hôte fixe porteur/porté
(`net_set_carrying`/`net_set_carried_by`) ; le porteur pilote la position du porté
(`net_carried_pos`). (d) **Défaite d'équipe** : tous à terre → `net_game_over`. (e) **Tir ami
On/Off** : option de salon (`NetManager.friendly_fire` synchro) ; projectiles tagués `owner_id` ;
si activé, l'hôte résout projectile→autre joueur (`net_hit` chez le propriétaire). **Validé**
2 process : downed/carried/revived=true (hp 220→110) ; FF : allié 60→40, tireur intact.

**PHASE 5 (en cours)** :
- **3-4 joueurs : FAIT & VALIDÉ.** Le netcode passe à l'échelle (tout est piloté par
  `NetManager.peers.size()`). Testé à 3 ET 4 instances : peers/players/salles distinctes =
  3 puis 4 sur TOUTES les instances (enemies 15 puis 20). Aucun changement de code nécessaire.
- **Lobbies Steam : guide livré, intégration côté user.** `NetManager.steam_available()`
  (via `Engine.has_singleton("Steam")`) prêt. Voir **`godot/STEAM_INTEGRATION.md`** : installer
  GodotSteam (GDExtension) + App ID + remplacer la création du peer par `SteamMultiplayerPeer`
  (`ClassDB.instantiate` pour éviter la dépendance dure). Le reste du netcode est agnostique au
  transport — RIEN d'autre à réécrire. Non testable en headless ici (nécessite le client Steam).

➡️ Le multijoueur coop est **fonctionnellement complet en LAN** (Phases 1-4) et **prêt pour Steam**
(Phase 5 : 3-4 joueurs validés, transport Steam documenté et branchable sans refonte).

## Améliorations post-phases (FAITES)
- **Génération de donjon branchée au coop** : `CoopWorld._generate_world()` appelle
  `WorldGenerator` avec la graine de session (`NetManager.session_seed`, diffusée dans `_do_start`)
  → tous les postes obtiennent les MÊMES salles/noms. Nom de salle réel affiché par joueur ;
  pool d'ennemis élargi selon la profondeur du monde (`_coop_pool`) ; plus d'ennemis aux mondes
  profonds ; boss = boss du monde courant. **Validé** : `room0="Couloir des Caves"` identique hôte/client.
- **Projectiles ennemis + boss synchronisés** : l'IA (hôte) route les tirs via
  `CoopWorld.spawn_enemy_projectile` (répliqués) et les invocations/divisions via `spawn_enemy_at` ;
  l'hôte résout projectile ennemi → joueur (`net_hit`). Le boss utilise à nouveau ses patterns
  (salve circulaire, invocation) en coop. `_to_owner()` gère l'appel direct vs RPC (le joueur de
  l'hôte ne peut pas se rpc à lui-même). **Validé** : tireur ennemi inflige des dégâts (60→40).

Reste optionnel : brancher le transport Steam (voir `STEAM_INTEGRATION.md`, côté user).
