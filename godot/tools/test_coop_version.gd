extends SceneTree
## Contrôle de version à la connexion coop, par de vraies connexions ENet locales (un seul processus).
## Le poste d'en face est un SceneMultiplayer nu, à qui l'on fait annoncer ce que l'on veut ; sans
## auth_callback, il se comporte exactement comme un jeu d'avant ce contrôle.
## Utilise le port 24565 : ne pas lancer en même temps qu'un autre test réseau.
var _fails := 0
var _refusals: Array = []
var _failed := 0
var _peer: SceneMultiplayer            # poste d'en face
var _peer_in := false                  # admis par l'autre côté
var nm
var main

func _initialize() -> void:
	await process_frame
	nm = get_root().get_node("NetManager")
	var gd = get_root().get_node("GameData")
	_check("bac à sable disque actif", gd.sandbox)
	nm.version_refused.connect(func(t): _refusals.append(t))
	nm.connection_failed.connect(func(): _failed += 1)
	main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	var mine: String = nm.version_text()

	# --- le numéro suit celui des binaires
	var cfg := ConfigFile.new()
	cfg.load("res://export_presets.cfg")
	var code := -1
	var vname := ""
	for s in cfg.get_sections():
		if cfg.has_section_key(s, "version/code"):
			code = int(cfg.get_value(s, "version/code"))
			vname = str(cfg.get_value(s, "version/name"))
	_check("BUILD (%d) = version/code de l'APK (%d)" % [nm.BUILD, code], nm.BUILD == code)
	_check("version du projet = version/name de l'APK", mine == "%s (%d)" % [vname, code])

	# --- lecture d'une annonce : données hostiles
	_check("annonce normale lue", nm.read_version(mine.to_ascii_buffer()) == mine)
	for bad in ["", "abc", "0.9.0", "0.9.0 (13) ", "0.9.0 (13)\n", "0.9.0 (x)", "%s%d%n (1)", "1".repeat(5000), "0.9.0 (1234567890123)"]:
		_check("annonce refusée : %s" % bad.substr(0, 20).c_escape(), nm.read_version(bad.to_utf8_buffer()) == "")
	_check("annonce refusée : octets nuls", nm.read_version(PackedByteArray([48, 0, 46, 0, 48, 0])) == "")

	# --- nous sommes l'HÔTE
	_check("hôte : serveur ouvert", nm.host_game() == "")
	main._nav_goto(main._show_lobby)
	_join(mine)
	_check("même version : admis", await _wait(func(): return _peer_in and nm.multiplayer.get_peers().size() == 1, 5.0))
	_check("même version : aucun refus", _refusals.is_empty())
	_drop()
	await _wait(func(): return nm.multiplayer.get_peers().is_empty(), 5.0)
	_join("0.9.0 (12)")
	_check("autre version : l'hôte est prévenu", await _wait(func(): return _refusals == ["0.9.0 (12)"], 5.0))
	_check("autre version : jamais admis", not _peer_in and nm.multiplayer.get_peers().is_empty())
	_check("hôte : salon toujours ouvert", nm.active and nm.is_host and main._state == main.State.LOBBY)
	_join("0.9.0 (11)")
	await _sleep(0.6)
	_check("refus en série : un seul message", _refusals.size() == 1)
	_drop()
	nm._refusal_seen = -100000
	_refusals.clear()
	_join("")                                # ancien jeu : n'annonce rien
	_check("ancien jeu : signalé après le délai", await _wait(func(): return _refusals == [""], nm.AUTH_TIMEOUT + 3.0))
	_check("ancien jeu : jamais admis", nm.multiplayer.get_peers().is_empty())
	_check("ancien jeu : déconnecté", await _wait(func(): return _peer.multiplayer_peer.get_connection_status() == 0, 3.0))
	_drop()
	main._leave_lobby()
	await _sleep(0.3)

	# --- nous sommes l'INVITÉ
	main._nav_goto(main._show_join)
	for c in [["0.9.0 (99)", "0.9.0 (99)"], ["", ""]]:
		_refusals.clear()
		_failed = 0
		_serve(c[0])
		_check("invité : connexion lancée", nm.join_game("127.0.0.1") == "")
		main._nav_goto(main._show_lobby)
		_check("invité, hôte « %s » : refus annoncé" % c[0], await _wait(func(): return _refusals == [c[1]], nm.AUTH_TIMEOUT + 3.0))
		await _sleep(0.3)
		_check("invité : session fermée, sans « connexion impossible » en plus", not nm.active and _failed == 0)
		_check("invité : écran d'explication", _has_text(main._ui, GameData_L("ver_title")) and _has_text(main._ui, mine))
		_check("invité : retour = page de connexion", main._nav.cur == main._show_join)
		main._nav.cur.call()
		_drop()
		await _sleep(0.3)
	_refusals.clear()
	_failed = 0
	_serve(mine)
	nm.join_game("127.0.0.1")
	_check("invité, même version : admis", await _wait(func(): return nm.multiplayer.get_peers().has(1), 5.0))
	_check("invité, même version : aucun refus", _refusals.is_empty())
	nm.leave()
	_drop()
	print("FAILS: %d" % _fails)
	quit(1 if _fails > 0 else 0)

func GameData_L(k: String) -> String:
	return get_root().get_node("GameData").L(k)

func _has_text(n: Node, t: String) -> bool:
	if n is Label and t in (n as Label).text:
		return true
	for c in n.get_children():
		if _has_text(c, t):
			return true
	return false

func _make(announce: String) -> void:
	_drop()
	_peer_in = false
	_peer = SceneMultiplayer.new()
	_peer.peer_connected.connect(func(_i): _peer_in = true)
	if announce != "":
		var p := _peer
		p.auth_callback = func(id: int, data: PackedByteArray):
			if data == announce.to_ascii_buffer():
				p.complete_auth(id)
		p.peer_authenticating.connect(func(id: int): p.send_auth(id, announce.to_ascii_buffer()))

func _join(announce: String) -> void:
	_make(announce)
	var e := ENetMultiplayerPeer.new()
	e.create_client("127.0.0.1", nm.PORT)
	_peer.multiplayer_peer = e

func _serve(announce: String) -> void:
	_make(announce)
	var e := ENetMultiplayerPeer.new()
	_check("faux hôte ouvert", e.create_server(nm.PORT, 4) == OK)
	_peer.multiplayer_peer = e

func _drop() -> void:
	if _peer != null and _peer.multiplayer_peer != null:
		_peer.multiplayer_peer.close()
	_peer = null

func _process(_d: float) -> bool:
	if _peer != null and _peer.has_multiplayer_peer() and _peer.multiplayer_peer.get_connection_status() != 0:
		_peer.poll()
	return false

func _wait(cond: Callable, limit: float) -> bool:
	var end := Time.get_ticks_msec() + int(limit * 1000.0)
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return false

func _sleep(s: float) -> void:
	await create_timer(s).timeout

func _check(what: String, ok: bool) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_fails += 1
