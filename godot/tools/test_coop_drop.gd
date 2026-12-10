extends SceneTree
## Test coop RÉSEAU RÉEL (2 processus, localhost) : DÉCONNEXIONS en pleine partie (#8 anti-softlock).
##   ... --script tools/test_coop_drop.gd -- host   <scénario>
##   ... --script tools/test_coop_drop.gd -- client <scénario>
## Scénarios :
##   client_leave        mode énigmes (1) : l'invité QUITTE en pleine salle (fermeture propre).
##   client_crash        mode énigmes (1) : le processus de l'invité est TUÉ (coupure brutale,
##                       détectée par le délai ENet).
##   shared_client_leave mode partagé (0) : l'invité quitte -> son perso disparaît chez l'hôte.
##   host_leave          mode énigmes (1) : l'HÔTE quitte -> écran « hôte parti » chez l'invité.
## Côté hôte (scénarios invité) : leviers de la salle de l'invité tirés automatiquement -> portes de
## la salle de l'hôte (qui en dépendent) OUVERTES ; réanimation en cours annulée ; perso figé retiré ;
## la partie continue. Écritures disque bloquées (GameData.sandbox, auto en --script).
var _fails := 0
var _role := ""
var _scen := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_role = args[0] if args.size() > 0 else "host"
	_scen = args[1] if args.size() > 1 else "client_leave"
	await process_frame
	var gd = get_root().get_node("GameData")
	var nm = get_root().get_node("NetManager")
	_check("bac à sable disque actif", gd.sandbox)
	gd.loop_count = 1
	gd.shaders_enabled = false
	gd.high_particles = false
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	if _role == "host":
		await _run_host(nm, main)
	else:
		await _run_client(nm, main)
	nm.leave()
	print("[%s/%s] FAILS: %d" % [_role, _scen, _fails])
	quit(1 if _fails > 0 else 0)

func _mode() -> int:
	return 0 if _scen == "shared_client_leave" else 1

# ------------------------------------------------------------------ hôte
func _run_host(nm, main) -> void:
	_check("hôte : serveur ouvert", nm.host_game() == "")
	if not await _wait(func(): return nm.peers.size() >= 2, 20.0):
		_check("hôte : invité connecté", false)
		return
	nm.set_coop_mode(_mode())
	await _sleep(0.3)
	nm.start_game()
	var w = await _wait_node(func(): return get_first_node_in_group("coop_world"), 10.0)
	_check("hôte : monde coop lancé (mode %d)" % _mode(), w != null)
	if w == null:
		return
	await _sleep(1.5)
	var cid := 0
	for id in nm.peers:
		if int(id) != 1:
			cid = int(id)
	_check("hôte : perso de l'invité présent", w._players.get_node_or_null(str(cid)) != null)

	if _scen == "host_leave":
		await _sleep(2.0)                    # l'invité a le temps de recevoir le monde
		nm.leave()                           # = « Quitter » côté hôte (Main._end_coop)
		await _sleep(3.0)                    # laisse l'invité constater
		return

	var r := -1
	if _mode() == 1:
		r = int(w._peer_room.get(cid, -1))
		_check("hôte : salle de l'invité connue (%d)" % r, r == 1)
		var closed_before := true
		for k in w._gates[0].size():
			if w._gates[0][k].open:
				closed_before = false
		_check("hôte : portes de MA salle fermées avant (dépendent des leviers de l'invité)", closed_before)
		_check("hôte : leviers de l'invité non tirés avant", not w._levers[1][0].pulled and not w._levers[1][1].pulled)
	w._revive[str(cid)] = 1.2                # réanimation en cours sur l'invité (doit être annulée)

	var t0 := Time.get_ticks_msec()
	var timeout_s := 45.0 if _scen == "client_crash" else 10.0
	var dropped: bool = await _wait(func(): return nm.peers.size() == 1, timeout_s)
	var dt := (Time.get_ticks_msec() - t0) / 1000.0
	_check("hôte : départ de l'invité détecté (%.1f s)" % dt, dropped)
	if not dropped:
		return
	await _sleep(0.6)                        # RPC leviers/portes appliqués (call_local) + queue_free
	_check("hôte : réanimation en cours annulée", not w._revive.has(str(cid)))
	_check("hôte : perso figé de l'invité retiré", w._players.get_node_or_null(str(cid)) == null)
	if _mode() == 1:
		_check("hôte : leviers de l'invité tirés automatiquement", w._levers[1][0].pulled and w._levers[1][1].pulled)
		var open_after := true
		for k in w._gates[0].size():
			if not w._gates[0][k].open:
				open_after = false
		_check("hôte : portes de MA salle OUVERTES (pas de softlock)", open_after)
	_check("hôte : la partie continue (monde toujours là, état JEU)",
		is_instance_valid(w) and nm.started and int(main._state) == 3)
	_check("hôte : mon perso toujours là", w._players.get_node_or_null("1") != null)

# ------------------------------------------------------------------ invité
func _run_client(nm, main) -> void:
	await _sleep(1.5)
	_check("invité : connexion lancée", nm.join_game("127.0.0.1") == "")
	var w = await _wait_node(func(): return get_first_node_in_group("coop_world"), 20.0)
	_check("invité : monde coop reçu", w != null)
	if w == null:
		return
	if _scen == "host_leave":
		var left: bool = await _wait(func(): return int(main._state) == 0 and not nm.started, 15.0)
		_check("invité : départ de l'hôte détecté -> retour état MENU", left)
		await _sleep(0.3)
		_check("invité : monde coop nettoyé", main._current == null or not is_instance_valid(main._current))
		_check("invité : session réseau fermée", not nm.active and nm.peers.is_empty() and not nm.started)
		_check("invité : écran « hôte parti » affiché", main._ui != null and is_instance_valid(main._ui)
			and _has_text(main._ui, get_root().get_node("GameData").L("host_left_title")))
		_check("invité : jeu non figé en pause", not paused)
		return
	await _sleep(3.0)                        # en pleine salle
	if _scen == "client_crash":
		print("[client/%s] FAILS: %d (coupure brutale maintenant)" % [_scen, _fails])
		OS.kill(OS.get_process_id())         # processus tué : aucune déconnexion propre
		return
	nm.leave()                               # quitte proprement
	await _sleep(1.0)

# ------------------------------------------------------------------ utilitaires
func _has_text(n: Node, txt: String) -> bool:
	if (n is Label or n is RichTextLabel) and txt in str(n.text):
		return true
	for c in n.get_children():
		if _has_text(c, txt):
			return true
	return false

func _sleep(s: float) -> void:
	await create_timer(s, true).timeout

func _wait(cond: Callable, timeout_s: float) -> bool:
	var t := 0.0
	while t < timeout_s:
		if cond.call():
			return true
		await create_timer(0.1, true).timeout
		t += 0.1
	return bool(cond.call())

func _wait_node(getter: Callable, timeout_s: float):
	var t := 0.0
	while t < timeout_s:
		var n = getter.call()
		if n != null and is_instance_valid(n):
			return n
		await create_timer(0.1, true).timeout
		t += 0.1
	return null

func _check(label: String, ok: bool) -> void:
	if ok:
		print("  [%s/%s] OK   %s" % [_role, _scen, label])
	else:
		_fails += 1
		print("  [%s/%s] FAIL %s" % [_role, _scen, label])
