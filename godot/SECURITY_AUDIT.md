# Audit sécurité & robustesse — The Curse of the Depths (Godot)

Passe de revue de fin de projet. Modèle de menace principal : **partie coop LAN**, où un
**client malveillant** peut envoyer des RPC forgés à l'hôte / aux autres joueurs. Second axe :
**robustesse** (fichiers de sauvegarde corrompus, valeurs hors plage) pour éviter les crashs.

## Failles réseau corrigées (RPC)

Le modèle est **hôte-autoritaire** : seul l'hôte (peer 1) doit piloter les dégâts et l'état de
jeu. Les RPC `@rpc("authority", …)` sont déjà protégés par Godot (l'appelant DOIT être l'autorité).
Le risque venait des `@rpc("any_peer", …)`, appelables par n'importe quel client.

| RPC | Avant | Après |
|-----|-------|-------|
| `Player.net_hit` | **tout client pouvait infliger des dégâts arbitraires à n'importe qui** (instakill) | n'accepte que l'hôte (sender ≤ 1) + **dégâts bornés** (0–500) |
| `Player.net_revive` | tout client pouvait relever n'importe qui | réservé à l'hôte |
| `Player.net_carried_pos` | tout client pouvait téléporter n'importe quel joueur | réservé au **porteur** réel (ou local) |
| `Player.net_set_carried_by` / `net_set_carrying` | état de portage falsifiable | réservé à l'hôte |
| `NetManager._register_me` / `_set_class_rpc` | classe/pseudo non bornés (classe hors plage = joueur à 0 PV ; pseudo géant) | **classe bornée** [0–5], **pseudo tronqué** (24 car.) |
| `CoopWorld.request_projectile` | dégâts/vitesse/rebonds contrôlés par le client, non bornés | **bornés** côté serveur (dmg ≤ 500, spd ≤ 2000, rebonds ≤ 8) |

Déjà sûrs (vérifiés) : `request_pull_lever` / `net_set_lever` / `net_collect_key` / `net_set_gates`
(index validés, boucles bornées par `mini`), `request_carry` (`get_node_or_null`, états vérifiés),
`CoopChests.request_open` (débit, numéro de salle, index, coffre fermé, joueur debout et à côté).

### Nouvelle passe RPC (2e audit)

| RPC | Faille | Risque | Correctif |
|-----|--------|--------|-----------|
| `_emote_rpc` → `_play_lobby_emote` | **index d'emote non borné** : `EMOTES[int(e)]` indexé hors limites par un `_emote_rpc(9999)` forgé → **crash de TOUS les postes** (emote diffusée `call_local`) | **Élevé (DoS)** | borne `0 ≤ e < EMOTES.size()` au point d'usage ; index invalide ignoré |
| `request_carry` | **expéditeur non validé** : un client pouvait déclencher le portage d'AUTRES joueurs (`sender ≠ carrier_id`) | Faible (grief) | on ne déclenche que SON propre portage (`sender == carrier_id`) |

Revérifiés sûrs cette passe : `_set_class_rpc` / `_set_ready_rpc` (host-only + expéditeur ∈ peers + classe
bornée), `request_pull_lever` (index `i`/`k` bornés, levier déjà tiré ignoré). Les RPC `net_add_gold` /
`net_grant_relic` / `net_boss_hazard` (ajoutés récemment) sont hôte-autoritaires (`_from_host` / `authority`).

## Anti-triche & journalisation (Phase 3)

Modèle **hôte-autoritaire** : un client ne peut déjà plus léser autrui (RPC durcis). Cette phase
ajoute l'**observation + journalisation** des comportements anormaux, côté hôte, **sans sanction
automatique** (le modèle de menace « client local modifié » ne peut jamais être rendu inviolable —
cf. mission). Priorité : **ne pas compromettre les autres joueurs ni l'état partagé**, et **éviter
les faux positifs** (un build légitime puissant n'est jamais signalé).

**Journal de sécurité** (`GameData.sec_log` / `sec_summary` / `sec_peer_score` / `sec_report_player`) :
tampon circulaire borné (200 derniers) en mémoire, compteurs par type, score de suspicion par peer.
**Aucune donnée personnelle ni secret** — seulement type d'événement, id de peer (nombre), détail
technique. Signalement MANUEL possible (Phase 9), jamais de bannissement.

**Persistance disque (Phase 8/20)** : chaque événement est aussi écrit dans `user://security.log`
(une ligne `horodatage\tévénement\tpeer=N\tdétail`), pour l'analyse POST-incident. **Rotation + limite
de stockage** : à 256 KiB le fichier devient l'archive `security.log.1` (l'ancienne est écrasée) →
**~512 KiB au total maximum**, jamais de croissance disque non bornée (y compris sous flood, borné en
plus par la rareté des anomalies). I/O robuste (tout échec ignoré ; la mémoire reste la source). En
jeu normal (aucune anomalie), **zéro écriture disque**. *Vérifié par `test_anticheat.gd` : écriture,
contenu, rotation (archive créée + fichier courant réinitialisé), tous OK.*

**Détections câblées (hôte)** — chacune corrige/borne ET journalise, sans punir :

| Vecteur | Détection | Barrière dure |
|---|---|---|
| `_net_sync` : coup de mêlée résolu par le propriétaire (archi parité passifs) | `swing_forged` si `sdmg` absurde | **borne `sdmg ≤ 5000`** côté hôte (build légitime < ~1000) |
| `_net_sync` : position du propriétaire | `speed_anomaly` si vitesse impossible **soutenue** (5 syncs consécutifs) | — (détection ; correction de position = travail futur, mouvement serveur-autoritaire) |
| `request_projectile` : `owner_id` client | `proj_forged` + **attribution corrigée** (`owner_id = sender`) | anti-usurpation de crédit + bornes dmg/spd/rebonds |
| `_emote_rpc` | `emote_oob` (index forgé qui aurait crashé) | index invalide ignoré |
| `request_carry` | `carry_spoof` (expéditeur ≠ porteur) | rejeté |

**Anti faux positif** : la vitesse exige une anomalie **soutenue** (un pic isolé — téléport de
porte, dash, lag — est toléré) ; la borne de coup (5000) est très au-dessus de tout build réel.
*Vérifié par `tools/test_anticheat.gd` (FAILS 0) : coup 99999 signalé, coup 300 NON signalé,
vitesse soutenue signalée, téléport isolé NON signalé, journal borné, score de suspicion.*

**Reste à faire (anti-triche)** : correction serveur-autoritaire de la position (au-delà de la
détection), tests réels 2 machines avec un client modifié, seuils à affiner en playtest.

## Robustesse des sauvegardes

Les fichiers `settings.cfg` / `meta.cfg` (locaux) peuvent être corrompus ou édités à la main.
Un type ou un index invalide utilisé pour indexer un tableau planterait le jeu.

- **Réglages** : coercition de type (`int` / `float` / `bool`) + **bornes** sur tous les champs
  qui indexent des tableaux (résolution, FPS, daltonisme, taille du texte, langue, volumes) ;
  les dictionnaires de binds retombent sur `{}` si corrompus. *Validé par un test à config
  volontairement corrompue : aucune plantée, toutes les valeurs bornées.*
- **Méta-progression** : or/boucle max coercés en entiers ≥ 0 ; `unlocks` / `daily_scores` /
  `achievements` retombent sur `{}` si ce ne sont pas des dictionnaires ; niveaux d'upgrade ≥ 0.

## Audit du 2026-12-18 : sauvegardes, code de transfert, débit réseau

| # | Système | Faille | Gravité | Conséquence | Correction | Test |
|---|---|---|---|---|---|---|
| 1 | Code de transfert de progression | `ConfigFile.parse` construit les `Object(…)` du texte, **script compris** : un code partagé en ligne exécutait son code à l'import (vérifié sous Godot 4.7) | **Critique** | exécution de code arbitraire sur la machine du joueur, puis à chaque lancement (le texte était recopié dans `meta.cfg`) | `scripts/SafeCfg.gd` refuse **avant** l'analyse tout texte où `Object` ou `Resource` (donc `SubResource`, `ExtResource`) précède une parenthèse, même entre guillemets ou après un commentaire. La première version (`a91c86b`) sautait les chaînes et se contournait par un guillemet placé dans un commentaire ou un titre de section ; pseudos nettoyés à l'écriture, fichier refusé gardé en `.refused` | `test_save_safety.gd` : le témoin (analyse brute) exécute bien le code, la voie du jeu le refuse |
| 2 | Toutes les sauvegardes `user://` (méta, réglages, run, social, amis, secret, Discord) | même construction d'objets à la lecture d'un fichier téléchargé ou modifié | Élevé | idem, via une « sauvegarde » partagée | lecture par `SafeCfg.load_into` partout | idem (`run.cfg` et `meta.cfg` piégés refusés) |
| 3 | `meta.cfg` | écrit directement : une coupure (plantage, batterie, disque plein) laissait un fichier tronqué, relu comme vide, puis **écrasé** par la sauvegarde suivante | Élevé (perte de toute la progression) | | écriture d'un seul bloc (`.tmp` relu, ancien en `.prev`), lecture de `.prev` si le principal est abîmé ; `.bak` reste la copie d'avant import | `test_save_safety.gd` |
| 4 | `load_meta`, `load_settings`, `_clamp_mstats` | `int()` / `bool()` / `String()` sur un type faux (tableau, objet) = erreur de script, lecture **interrompue à moitié** puis réécrite ainsi | Moyen | progression ou réglages partiellement perdus | `GameData._cfg_int`, `_cfg_bool`, `_cfg_float`, `str()` : défaut au lieu d'une erreur | `test_save_safety.gd` (types faux) |
| 5 | `request_projectile` (coop, deux mondes) | aucun débit : un client modifié pouvait demander des milliers de tirs par seconde, chacun répliqué à tous ; position et direction non contrôlées (NaN, tir depuis l'autre bout de la salle) | Moyen (déni de service LAN) | partie figée pour tout le groupe | `NetManager.vet_shot` : seau à jetons (200/s, réserve 60), valeurs finies, point de tir ramené sur le tireur au-delà de 260 px, journal `proj_flood` une fois par seconde | `test_anticheat.gd` |
| 6 | Mêlée coop (`_net_sync`) | zone de coup (`melee_rect`) et cadence (`attack_id`) non contrôlées : un client touchait toute la salle, à chaque synchro | Moyen (triche, boss expédié pour tout le groupe) | | zone bornée (côté 160 px, centre à 110 px du joueur), cadence 20 coups/s (réserve 5), journaux `melee_forged`, `swing_flood` | `test_anticheat.gd` (cadence légitime maximale jamais refusée) |

`tools/secscan` signale désormais toute lecture directe d'un `ConfigFile` et tout `str_to_var` dans le code du jeu
(outils exclus) ; vérifié sur un fichier témoin (2 alertes, code de sortie 1), puis 0 sur le dépôt.

### Deuxième passe (même jour)
| # | Système | Faille | Gravité | Conséquence | Correction | Test |
|---|---|---|---|---|---|---|
| 7 | `DiscordPresence` | l'exécutable lancé venait tel quel de `discord.cfg` (`helper_path`) | Moyen (accès local requis) | un fichier modifié lançait n'importe quel programme | accepté seulement si le nom du fichier est celui du pont fourni | `check_discord` (non-régression) |
| 8 | Journal `security.log` | écriture sans limite de débit | Faible | un client bavard remplissait le disque de l'hôte | 60 lignes par minute | `test_anticheat` |
| 9 | Service d'amis, persistance | les jetons n'étaient pas enregistrés : **tous les comptes perdus au redémarrage** | Élevé (disponibilité) | identités inutilisables | jetons dans le fichier (`0o600`), écriture atomique, fichier illisible gardé en `.bad` | `main_test.go` |
| 10 | Service d'amis, blocage | une demande restait possible dans l'autre sens ; codes inconnus acceptés | Moyen | un joueur bloqué gardait un lien | demandes retirées dans les deux sens, code inconnu refusé | `main_test.go` |
| 11 | Service d'amis, mémoire | noms, textes, relations et comptes sans borne | Moyen (déni de service) | | 24 et 64 caractères, 200 relations, 20 000 comptes | `main_test.go` |

**Correction de la correction 6** : jugée à chaque synchro, la zone de mêlée signalait tout joueur honnête au repos
(journal noyé) et déplaçait un coup suivi d'une esquive. Elle n'est plus jugée qu'au départ d'un coup, puis reste en
place (`Player._net_sync`). Test écrit d'abord : 4 échecs avant, `FAILS: 0` après.

La restriction 7 ne porte que sur le **nom** du fichier : un programme renommé comme le pont, sur une machine déjà
compromise, reste lançable. `test_anticheat.gd` n'écrit plus dans le journal réel du joueur. `go test -race` non lancé.

## Chemins de crash vérifiés (OK)

- IA ennemie : cible `null` gérée, division par la distance protégée (`dist > 0`).
- Accès `[0]` / `pop_back` : tous précédés d'un test de vacuité.
- `gamepad_family` / `rumble` : `pads.is_empty()` vérifié avant `pads[0]`.
- Collisions de projectiles : arrêt net sur mur (requête ponctuelle physique), pas de traversée.

## Durcissement du service Go d'amis (`server/friends/main.go`)

Service HTTP/JSON autonome (comptes par token, amis, invitations). Audit de la **surface
d'attaque serveur** (Phase 6). Vulnérabilités trouvées et corrigées :

| # | Vulnérabilité | Risque | Correctif | Vérifié |
|---|---|---|---|---|
| 1 | **Corps de requête non borné** : `json.Decode(r.Body)` lisait un corps illimité → épuisement mémoire | Élevé (DoS) | `http.MaxBytesReader` (8 KiB) sur toutes les routes via `harden()` | lecture bornée à 8 KiB |
| 2 | **Aucun timeout serveur** : connexions lentes → Slowloris | Moyen (DoS) | `http.Server{Read/Write/IdleTimeout, MaxHeaderBytes}` | build OK |
| 3 | **Token accepté en query string** (`?token=`) → fuite dans les journaux/proxies | Moyen (fuite de secret) | en-tête `X-Token` **uniquement** | `?token=` → 401 |
| 4 | **`/register` sans limite** → création illimitée de comptes (flood mémoire) | Moyen-Élevé (DoS) | limite **par IP** (1 / 2 s) + méthode POST only | 2e inscription rapide → 429 ; GET → 405 |
| 5 | **Fichier de données `0o644`** (world-readable) contenant les tokens | Moyen (secrets au repos) | `0o600` (propriétaire seul) | — |
| 6 | **`lastAction` jamais purgé** → croissance mémoire non bornée | Faible | purge au-delà de 50 000 entrées inactives | — |

Auth confirmée fonctionnelle après durcissement (en-tête X-Token → 200 ; inscription → token).

### Risques résiduels du service (nécessitent une infrastructure réelle)
- **TLS** : le service est en HTTP clair (le client par défaut vise `127.0.0.1`). Un déploiement
  **public** DOIT être derrière un reverse-proxy TLS (le token transite sinon en clair). Documenté
  dans `server/friends/README.md` ; non applicable en LAN/local.
- **Tokens stockés en clair** (modèle « jeton de session porteur ») : atténué par `0o600` + en-tête
  seul + TLS en prod. Un hachage côté serveur est possible mais non requis pour ce modèle.
- Rate-limiting fin par action sociale (invite/block) : `request` est limité ; les autres actions
  mutantes restent à débit modéré (non critiques — plafonds déjà en place, ex. 10 invitations max).

## Contrôles automatisés (Phase 7)

Outil Go autonome **`tools/secscan/`** (stdlib, gratuit, hors-ligne, intégrable avant un build / en
CI). Ne modifie rien. Deux contrôles : **secrets en dur** (`.gd`/`.go`) et **RPC `any_peer` non
gardés** (absence de validation d'expéditeur/autorité ou de bornes dans le corps). Code de sortie 1
si problème CRITIQUE (gating CI).

- **Validé** contre des cas connus : un RPC `any_peer` sans garde ET une clé `sk_live_…` sont tous
  deux signalés (code 1) ; les faux positifs (`token=""`, en-têtes `X-Token`) sont ignorés.
- **Dernier scan du dépôt : 0 problème** → aucun secret en dur, et TOUS les RPC `any_peer` du projet
  sont gardés (confirme le durcissement des audits 1 & 2).

Suite complète avant distribution (cf. `tools/secscan/README.md`) : `secscan` + `test_anticheat.gd`
+ `test_launch.gd` (Godot headless, FAILS 0) + `go vet`/`go build` du service d'amis.

## Notes / hors périmètre

- **Migration d'hôte transparente** impossible en ENet client-serveur (le serveur EST parti) :
  géré proprement par un retour au menu avec message dédié.
- Un **client malveillant** reste limité au périmètre d'une partie LAN qu'il a rejointe (pas
  d'exécution de code distante : les RPC n'appellent que des méthodes déclarées `@rpc`). Le
  durcissement ci-dessus empêche le grief (dégâts/téléport) et les plantées par données forgées.

## Niveau de sécurité (évaluation finale)

> Un audit ne garantit JAMAIS l'absence de vulnérabilités, et un jeu exécuté sur la machine du
> joueur ne peut pas être rendu inviolable. Cette évaluation distingue ce qui est **audité**,
> **corrigé**, **testé**, et ce qui **reste à vérifier**.

**Systèmes AUDITÉS** : tous les RPC (`@rpc`), NetManager (lobby/identités/démarrage), SharedWorld /
CoopWorld, le système d'amis/invitations, les sauvegardes (`settings.cfg`/`meta.cfg`/run), le service
Go d'amis, le client HTTP `FriendsClient`. Surface d'attaque réelle hors-LAN = le seul service Go.

**Systèmes CORRIGÉS** : RPC `any_peer` (durcis + bornés + journalisés), sauvegardes (coercition +
bornes), service Go (DoS corps/timeouts, token en-tête seul, flood `/register`, `0o600`), anti-triche
(borne du coup forgé, détection vitesse, attribution corrigée). Scanner `secscan` = 0 problème.

**Systèmes TESTÉS** (headless / unitaire, reproductible) : `test_anticheat.gd` (détection + anti faux
positif + journal disque/rotation), robustesse sauvegardes (config corrompue), durcissement du serveur
Go (register/token/flood vérifiés à l'exécution), `secscan` validé contre cas connus. **Aucun test sur
2+ machines réelles** avec un client réellement modifié.

**RESTE À VÉRIFIER / limites** (nécessitent une infrastructure réelle) :
- **TLS** obligatoire pour un déploiement public du service d'amis (token sinon en clair) — s.o. en LAN.
- **Tests multi-machines** avec un client modifié : valider en conditions réelles le rejet des RPC
  forgés, la synchro et les seuils anti-triche.
- **Correction serveur-autoritaire de la position** (au-delà de la détection) : demande un mouvement
  piloté par l'hôte, non trivial à ajouter sans régression — actuellement on DÉTECTE + journalise.
- **Expiration/révocation de session** côté service d'amis : modèle jeton porteur permanent (pas de
  rotation) — acceptable pour l'usage, à renforcer si déploiement large.

**Conclusion** : pour une coop LAN, la surface est **raisonnablement robuste** — un client modifié ne
peut ni compromettre un compte, ni léser les autres joueurs, ni planter la session via des données
forgées, et ses anomalies sont journalisées. Le jeu **n'est pas déclaré inviolable** : les points
ci-dessus (surtout TLS en prod et les tests réels multi-machines) restent requis avant une diffusion
publique en ligne.
