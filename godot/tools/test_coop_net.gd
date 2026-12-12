extends SceneTree
## Test coop RÉSEAU RÉEL à 2 processus (localhost) : vrai Main + NetManager + SharedWorld.
## Lancer deux instances :  ... --script tools/test_coop_net.gd -- host
##                          ... --script tools/test_coop_net.gd -- client
## L'hôte fait apparaître le boss FINAL (Le Créateur), déclenche la GARDE puis le DÉSESPOIR, et
## invoque un ennemi rattaché à la salle 3. Le client vérifie ce qu'il REÇOIT par le réseau :
##  - garde visible (halo + état) puis retombée automatique (cycle piloté par l'hôte) ;
##  - désespoir (état + teinte) ;
##  - home_room de l'invocation transmis par le spawner réseau.
## Écritures disque bloquées (GameData.dev_run) des deux côtés. Chaque processus est borné.
var _fails := 0
var _role := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_role = args[0] if args.size() > 0 else "host"
	await process_frame
	var gd = get_root().get_node("GameData")
	var nm = get_root().get_node("NetManager")
	gd.dev_run = true                       # aucune écriture de sauvegarde
	# Hôte au monde 6 (Le Créateur, boss final = garde). L'invité part VOLONTAIREMENT d'une autre
	# progression (monde 1) : le monde doit lui être IMPOSÉ par l'hôte au lancement (anti-désync).
	gd.loop_count = 0
	gd.coop_save = {}
	gd.shaders_enabled = false
	gd.high_particles = false
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	if _role == "host":
		await _run_host(gd, nm)
		await _next_world(gd, nm, main)
	else:
		await _run_client(gd, nm)
		await _next_world(gd, nm, main)
	nm.leave()
	print("[%s] FAILS: %d" % [_role, _fails])
	quit(1 if _fails > 0 else 0)

# ------------------------------------------------------------------ monde suivant
## Victoire -> retour au SALON (connexion gardée) -> monde suivant, équipement conservé par chacun.
func _next_world(gd, nm, main) -> void:
	var w = get_first_node_in_group("coop_world")
	if w == null:
		_check("monde coop encore là avant la victoire", false)
		return
	var me = w._players.get_node_or_null(str(get_multiplayer().get_unique_id()))
	me.grant_relic("damage"); me.grant_relic("armor")
	var relics: Array = me.relics.duplicate()
	await _sleep(1.0)
	if _role == "host":
		w.net_win.rpc()
	if not await _wait(func(): return main._state == main.State.LOBBY, 20.0):
		_check("victoire : retour au salon", false)
		return
	await _sleep(1.5)
	_check("victoire : retour au salon, toujours connectés", nm.active and nm.peers.size() == 2)
	_check("salon : monde suivant annoncé à tous (%d)" % nm.start_loop, nm.start_loop == 6)
	_check("salon : chacun doit se remettre prêt", not nm.all_ready())
	if _role == "host":
		nm.start_game()
	w = await _wait_node(func(): return get_first_node_in_group("coop_world"), 10.0)
	_check("deuxième monde lancé", w != null and gd.loop_count == 6)
	if w == null:
		return
	await _sleep(2.0)
	me = w._players.get_node_or_null(str(get_multiplayer().get_unique_id()))
	_check("équipement conservé : %s" % str(me.relics if me != null else []), me != null and me.relics == relics)
	await _sleep(1.0 if _role == "host" else 0.0)

# ------------------------------------------------------------------ hôte
func _run_host(_gd, nm) -> void:
	var err: String = nm.host_game()
	_check("hôte : serveur ouvert", err == "")
	if not await _wait(func(): return nm.peers.size() >= 2, 20.0):
		_check("hôte : client connecté", false)
		return
	_check("hôte : client connecté", true)
	nm.coop_mode = 0
	nm.start_loop = 5                        # monde choisi au salon par l'hôte
	nm.start_game()
	var w = await _wait_node(func(): return get_first_node_in_group("coop_world"), 10.0)
	_check("hôte : monde coop lancé", w != null)
	if w == null:
		return
	await _sleep(1.5)                        # joueurs spawnés + salle prête des deux côtés
	w._spawn_boss()
	var b = await _wait_node(func(): return _find_boss(), 5.0)
	_check("hôte : boss final apparu", b != null and b._has_guard())
	if b == null:
		return
	await _sleep(1.0)                        # le client reçoit le boss (spawner)
	b._in_intro = false
	b.active = true
	b.phase = 2
	b._set_guard(true)                       # -> RPC _net_guard_fx(true)
	await _sleep(2.5)                        # cycle hôte : la garde retombe seule (1,4 s) -> RPC
	b._act("sig3", true)                     # -> RPC _net_act (geste affiché par le NEXT)
	b._trigger_desperation()                 # -> RPC _net_desperation_fx()
	await _sleep(0.8)
	w.spawn_enemy_at(0, Vector2(-30.0, 300.0), 3)   # invocation « sous le mur » rattachée à la salle 3
	await _sleep(3.0)                        # laisse le client constater puis quitter

# ------------------------------------------------------------------ client
func _run_client(_gd, nm) -> void:
	await _sleep(2.0)                        # laisse l'hôte ouvrir le port
	var err: String = nm.join_game("127.0.0.1")
	_check("client : connexion lancée", err == "")
	var w = await _wait_node(func(): return get_first_node_in_group("coop_world"), 20.0)
	_check("client : monde coop reçu (game_started)", w != null)
	if w == null:
		return
	_check("client : monde imposé par l'hôte (loop 0 -> 5, même donjon)", _gd_loop() == 5 and w._world_idx == 5)
	var b = await _wait_node(func(): return _find_boss(), 15.0)
	_check("client : boss répliqué", b != null)
	if b == null:
		return
	_check("client : le boss est simulé par l'hôte (pas d'autorité ici)", not b.is_multiplayer_authority())
	var saw_on := false
	var saw_off_after := false
	var saw_desp := false
	var saw_home := false
	var saw_act := false
	var deadline := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < deadline and not (saw_on and saw_off_after and saw_desp and saw_home):
		await process_frame
		if not is_instance_valid(b):
			break
		var aura_on: bool = b._guard_aura != null and b._guard_aura.visible
		if b._guarding and aura_on:
			saw_on = true
		elif saw_on and not b._guarding and not aura_on and not b._desperate:
			saw_off_after = true
		if b.act == "sig3" and b.act_n > 0:
			saw_act = true
		if b._desperate and b._base_tint == Color(1.0, 0.25, 0.2):
			saw_desp = true
		for e in get_nodes_in_group("enemies"):
			if e != b and e.home_room == 3:
				saw_home = true
	_check("client : GARDE visible (halo + état) reçue de l'hôte", saw_on)
	_check("client : fin de garde reçue (cycle piloté par l'hôte)", saw_off_after)
	_check("client : geste d'attaque du boss reçu", saw_act)
	_check("client : DÉSESPOIR reçu (état + teinte)", saw_desp)
	_check("client : invocation rattachée à la salle 3 (home_room transmis)", saw_home)

# ------------------------------------------------------------------ utilitaires
func _gd_loop() -> int:
	return int(get_root().get_node("GameData").loop_count)

func _find_boss():
	for e in get_nodes_in_group("enemies"):
		if e.has_method("_set_guard"):
			return e
	return null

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
		print("  [%s] OK   %s" % [_role, label])
	else:
		_fails += 1
		print("  [%s] FAIL %s" % [_role, label])
