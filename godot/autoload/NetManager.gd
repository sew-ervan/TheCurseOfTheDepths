extends Node
## Réseau coop (Phase 1). Héberge/rejoint une partie LAN via ENet, suit la liste
## des joueurs (peers) et diffuse le démarrage. Autorité à l'hôte (id 1).
## Voir godot/MULTIPLAYER_DESIGN.md.

signal players_changed
signal game_started
signal connection_failed
signal peer_dropped(id)          # un joueur s'est déconnecté EN COURS de partie (anti-softlock)
signal host_left                 # l'hôte a quitté (les clients reviennent au menu)

const PORT := 24565
const MAX_PLAYERS := 4

# id du peer -> {"name": String, "class": int, "ready": bool}
var peers: Dictionary = {}
var is_host := false
var started := false
var active := false             # true SEULEMENT en session réseau (héberger/rejoindre) : sert
                                # à distinguer coop du solo (has_multiplayer_peer() est trompeur)
var friendly_fire := false
var coop_mode := 0              # 0 = Donjon partagé ("solo à plusieurs") ; 1 = Énigmes (salles croisées)
var session_seed := 0           # graine partagée : tous les postes génèrent le même monde

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func _local_name() -> String:
	# Utilise le pseudo Social choisi par le joueur (sinon repli « Joueur <id> »).
	if Social and Social.player_name != "" and Social.player_name != "Joueur":
		return Social.player_name.substr(0, 24)
	return "Joueur %d" % (multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1)

## Titre de succès actif (texte affichable), ou "" — transmis aux autres pour le lobby.
func _local_title() -> String:
	if GameData.active_title == "":
		return ""
	return GameData.title_text(GameData.active_title).substr(0, 28)

## Modificateurs de stats issus de la MÉTA-PROGRESSION PERSONNELLE (forgeron + déblocages).
## Transmis par pair : sinon l'hôte (autoritaire) applique SA propre méta à TOUS les joueurs
## (les bonus/déblocages d'un client seraient ignorés — fuite de données entre profils).
func _local_mstats() -> Dictionary:
	return {
		"h": GameData.meta_bonus("health"), "d": GameData.meta_bonus("damage"),
		"a": GameData.meta_bonus("armor"), "s": GameData.meta_bonus("speed"),
		"c": 1 if GameData.is_unlocked("crit") else 0,
	}

## Borne défensive des mstats reçus (données réseau = pair potentiellement malveillant).
func _clamp_mstats(m) -> Dictionary:
	var d: Dictionary = m if m is Dictionary else {}
	return {
		"h": clampi(int(d.get("h", 0)), 0, 5000), "d": clampi(int(d.get("d", 0)), 0, 2000),
		"a": clampi(int(d.get("a", 0)), 0, 500), "s": clampi(int(d.get("s", 0)), 0, 2000),
		"c": 1 if int(d.get("c", 0)) != 0 else 0,
	}

## Vrai uniquement si GodotSteam est installé (singleton "Steam"). Permet de basculer
## le transport ENet (LAN) vers SteamMultiplayerPeer (online) sans casser sans l'extension.
## Voir godot/STEAM_INTEGRATION.md. Tout le reste (RPC, CoopWorld) est agnostique au transport.
func steam_available() -> bool:
	return Engine.has_singleton("Steam")

# ------------------------------------------------------------------ héberger / rejoindre
func host_game() -> String:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, MAX_PLAYERS)
	if err != OK:
		return "Erreur hôte (%d)" % err
	multiplayer.multiplayer_peer = peer
	is_host = true
	start_loop = int(GameData.load_coop_point().get("loop", 0))     # descente interrompue : proposée d'office
	started = false
	active = true
	peers = {1: {"name": _local_name(), "class": GameData.selected_class, "ready": false,
		"code": Social.player_code, "score": Social.best_score(), "loop": Social.best_loop(),
		"title": _local_title(), "avatar": Social.avatar, "mstats": _local_mstats()}}
	players_changed.emit()
	return ""

func join_game(ip: String) -> String:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, PORT)
	if err != OK:
		return "Erreur connexion (%d)" % err
	multiplayer.multiplayer_peer = peer
	is_host = false
	started = false
	active = true
	return ""

func leave() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	peers.clear()
	is_host = false
	started = false
	active = false

# ------------------------------------------------------------------ callbacks bas niveau
func _on_peer_connected(_id: int) -> void:
	# L'hôte attend que le client s'enregistre (_register_me) puis rediffuse.
	pass

func _on_peer_disconnected(id: int) -> void:
	if is_host:
		var was_in_game := started
		peers.erase(id)
		_broadcast_peers()
		if was_in_game:
			# Partie en cours : préviens CoopWorld pour éviter un blocage (levier resté à
			# tirer, joueur figé qui empêche l'objectif d'être validé).
			peer_dropped.emit(id)

func _on_connected_to_server() -> void:
	# Côté client : s'enregistrer auprès de l'hôte (avec code d'ami + meilleur score).
	rpc_id(1, "_register_me", _local_name(), GameData.selected_class,
		Social.player_code, Social.best_score(), Social.best_loop(), _local_title(), Social.avatar, _local_mstats())

func _on_connection_failed() -> void:
	leave()
	connection_failed.emit()

func _on_server_disconnected() -> void:
	# L'hôte a fermé/quitté. La migration d'hôte transparente n'est pas possible en
	# ENet client-serveur (le serveur EST parti) : on revient proprement au menu avec
	# un message dédié plutôt qu'une erreur générique. (Re-hébergement = manuel.)
	var in_game := started
	leave()
	if in_game:
		host_left.emit()
	else:
		connection_failed.emit()

# ------------------------------------------------------------------ RPC : liste des joueurs
## Nombre de classes valides (garde les entrées réseau dans les clous).
const CLASS_COUNT := 6

@rpc("any_peer", "reliable")
func _register_me(pname: String, pclass: int, code := "", score := 0, loop := 0, title := "", avatar := 0, mstats := {}) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	# Bornes défensives : pseudo tronqué (anti-chaîne géante) + classe valide
	# (une classe hors plage laisserait les stats du joueur à 0 au spawn).
	peers[id] = {
		"name": pname.substr(0, 24),
		"class": clampi(pclass, 0, CLASS_COUNT - 1),
		"ready": false,
		"code": str(code).substr(0, 9),
		"score": clampi(int(score), 0, 100_000_000),
		"loop": clampi(int(loop), 0, 100_000),
		"title": str(title).substr(0, 28),
		"avatar": clampi(int(avatar), 0, GameData.AVATAR_COUNT - 1),
		"mstats": _clamp_mstats(mstats),
	}
	_broadcast_peers()

func _broadcast_peers() -> void:
	rpc("_sync_peers", peers)
	rpc("_net_ff", friendly_fire)   # garde l'option tir ami synchro à chaque changement
	rpc("_net_mode", coop_mode)     # + le mode coop choisi par l'hôte
	rpc("_net_loop", start_loop)    # + le monde et la boucle de départ, identiques pour tout le groupe

func set_friendly_fire(v: bool) -> void:
	if not is_host:
		return
	friendly_fire = v
	rpc("_net_ff", v)

@rpc("authority", "reliable", "call_local")
func _net_ff(v: bool) -> void:
	friendly_fire = v

func set_coop_mode(m: int) -> void:
	if not is_host:
		return
	coop_mode = clampi(m, 0, 1)
	_broadcast_peers()   # rediffuse (peers + ff + mode) -> les clients rafraîchissent le lobby

## Monde de départ du groupe (boucle × 7 + monde), choisi par l'HÔTE parmi ce que SON profil a débloqué.
var start_loop := 0
func set_start_loop(l: int) -> void:
	if not is_host or started:
		return
	start_loop = l if l == int(GameData.load_coop_point().get("loop", -1)) \
		else clampi(l / GameData.WORLD_COUNT, 0, GameData.coop_unlocked_tier()) * GameData.WORLD_COUNT
	_broadcast_peers()

@rpc("authority", "reliable", "call_local")
func _net_loop(l: int) -> void:
	start_loop = clampi(l, 0, GameData.WORLD_COUNT * 50)

## Fin d'un monde coop : le salon reste ouvert, chacun se remet « prêt » pour la suite.
func back_to_lobby() -> bool:
	if not active or multiplayer.multiplayer_peer == null \
			or multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return false
	started = false
	if is_host:
		for id in peers:
			peers[id]["ready"] = false
		_broadcast_peers()
	return true

@rpc("authority", "reliable", "call_local")
func _net_mode(m: int) -> void:
	coop_mode = clampi(m, 0, 1)

@rpc("authority", "reliable", "call_local")
func _sync_peers(p: Dictionary) -> void:
	peers = p
	# Classement vivant : chaque coéquipier rencontré (avec un code d'ami) alimente
	# la liste d'amis + le classement local, sans serveur (Steam le rendra mondial).
	var my_id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	for id in peers:
		if id == my_id:
			continue
		var pc: Dictionary = peers[id]
		var code := str(pc.get("code", ""))
		if code != "":
			Social.note_peer(code, str(pc.get("name", "")), int(pc.get("score", 0)), int(pc.get("loop", 0)), int(pc.get("class", 0)))
	players_changed.emit()

func set_class(c: int) -> void:
	GameData.selected_class = c
	if is_host:
		if peers.has(1): peers[1]["class"] = c
		_broadcast_peers()
	else:
		rpc_id(1, "_set_class_rpc", c)

@rpc("any_peer", "reliable")
func _set_class_rpc(c: int) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if peers.has(id): peers[id]["class"] = clampi(c, 0, CLASS_COUNT - 1)
	_broadcast_peers()

func set_ready(r: bool) -> void:
	if is_host:
		if peers.has(1): peers[1]["ready"] = r
		_broadcast_peers()
	else:
		rpc_id(1, "_set_ready_rpc", r)

@rpc("any_peer", "reliable")
func _set_ready_rpc(r: bool) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if peers.has(id): peers[id]["ready"] = r
	_broadcast_peers()

func all_ready() -> bool:
	if peers.size() < 1:
		return false
	for id in peers:
		if not peers[id].get("ready", false):
			return false
	return true

# ------------------------------------------------------------------ démarrage
func start_game() -> void:
	if not is_host:
		return
	if started:          # anti double-lancement : une session déjà démarrée ne se relance pas
		return
	session_seed = randi()
	rpc("_do_start", session_seed, start_loop, int(GameData.difficulty))

## Le monde (loop_count) est imposé par l'HÔTE : avant, chaque poste générait le donjon depuis SA
## propre progression en mémoire -> même graine mais monde/échelle différents = désynchronisation.
@rpc("authority", "reliable", "call_local")
func _do_start(seed: int, loop: int = 0, diff: int = -1) -> void:
	session_seed = seed
	# La DIFFICULTÉ entre dans la génération (nombre de salles) : sans elle, un invité réglé sur une
	# autre difficulté que l'hôte construisait un AUTRE donjon à graine égale -> salles inexistantes,
	# aucune porte, carte vide chez lui seulement (« une partie sur deux »).
	if diff >= 0:
		GameData.difficulty = clampi(diff, 0, 2)
	GameData.daily_mode = false        # restes d'une partie solo : ils modifiaient ennemis/joueurs
	GameData.daily_mods = []
	GameData.run_omen = {}
	GameData.loop_count = clampi(loop, 0, GameData.WORLD_COUNT * 50)   # borné (donnée réseau)
	GameData.nightmare_mode = false
	# Équipement gardé d'un monde coop à l'autre : seulement si CE poste a bien fini le monde précédent.
	var pt := GameData.load_coop_point()
	GameData.coop_loadout = GameData.loadout_from_run(pt) if int(pt.get("loop", -1)) == GameData.loop_count else {}
	started = true
	game_started.emit()

# ------------------------------------------------------------------ emotes de lobby
signal emote_received(id, e)

## Envoie une emote (depuis le lobby). En solo : affichage local ; en coop : diffusée.
func send_emote(e: int) -> void:
	if active and multiplayer.has_multiplayer_peer():
		rpc("_emote_rpc", e)
	else:
		emote_received.emit(1, e)

@rpc("any_peer", "call_local", "reliable")
func _emote_rpc(e: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if id == 0:
		id = multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	emote_received.emit(id, e)
