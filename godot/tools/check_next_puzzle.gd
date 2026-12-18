extends SceneTree
## NEXT — coop « énigmes » (CoopWorld) en 3D : test RÉSEAU RÉEL à 2 processus (localhost) :
##   ... --script tools/check_next_puzzle.gd -- host     et     ... -- client
## Chaque poste vérifie SA couche 3D :
##  - activation sur le monde « énigmes », 2D masquée, salle 3D = la salle de SON héros
##    (hôte : salle 0, client : salle 1) ;
##  - éléments d'énigme construits : 2 leviers, 2 herses, clé, zone d'arrivée ;
##  - levier tiré (salle 1, RPC hôte) -> bras basculé + lampe verte chez le client ;
##    herse correspondante de la salle 0 enfoncée dans le sol chez l'hôte ;
##  - clé ramassée (RPC) -> clé 3D masquée ;
##  - début du boss (RPC) -> chaque héros téléporté -> salle de boss reconstruite, boss rendu en 3D.
## Écritures disque bloquées (GameData.dev_run) ; chaque processus est borné dans le temps.
var _fails := 0
var _role := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_role = args[0] if args.size() > 0 else "host"
	await process_frame
	var gd = get_root().get_node("GameData")
	var nm = get_root().get_node("NetManager")
	gd.dev_run = true
	gd.loop_count = 0
	gd.shaders_enabled = false
	gd.high_particles = false
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	var stage = null
	for c in main.get_children():
		if c.get_script() != null and str(c.get_script().resource_path).ends_with("NextStage.gd"):
			stage = c
	gd.render_mode = 1
	if _role == "host":
		await _run_host(nm, stage)
	else:
		await _run_client(nm, stage)
	gd.render_mode = 0
	nm.leave()
	print("[%s] FAILS: %d" % [_role, _fails])
	quit(1 if _fails > 0 else 0)

func _common(w, stage, my_room: int) -> void:
	await _wait(func(): return stage._active and stage._room3d != null and stage._puzzle_mode, 10.0)
	_check("couche 3D active sur le monde « énigmes »", stage._active and stage._puzzle_mode and stage._room3d != null)
	_check("2D du monde masquée", not w.visible)
	var hud_ok := false
	for c in w.get_children():
		if c is CanvasLayer and c.layer >= 5 and c.visible:
			hud_ok = true
	_check("HUD coop (indications, clés) visible par-dessus la 3D", hud_ok)
	await _wait(func(): return stage._puzzle_idx == my_room and stage._room3d != null and stage._room3d._pz_levers.size() == 2, 6.0)
	_check("salle rendue = salle de MON héros (%d attendu, %d)" % [my_room, stage._puzzle_idx], stage._puzzle_idx == my_room)
	var r = stage._room3d
	_check("énigme construite : 2 leviers, 2 herses, clé, arrivée",
		r._pz_levers.size() == 2 and r._pz_gates.size() == 2 and r._pz_key != null and r._pz_goal != null)
	await _wait(func(): return _players(stage).size() >= 2, 8.0)
	var locals := 0
	for a in _players(stage):
		if bool(a.get_meta("local", false)):
			locals += 1
	_check("2 héros rendus, un seul « local » (%d)" % locals, _players(stage).size() >= 2 and locals == 1)

func _boss_phase(w, stage) -> void:
	await _wait(func(): return stage._active and stage._puzzle_idx == w._n, 8.0)
	_check("début du boss -> salle de boss reconstruite (%d)" % stage._puzzle_idx, stage._active and stage._puzzle_idx == w._n)
	var has_boss := func():
		for k in stage._actors:
			var a = stage._actors[k]
			if is_instance_valid(a) and a.kind == "boss":
				return true
		return false
	await _wait(has_boss, 10.0)
	_check("boss rendu en 3D dans la salle de boss", has_boss.call())

# ------------------------------------------------------------------ hôte
func _run_host(nm, stage) -> void:
	_check("hôte : serveur ouvert", nm.host_game() == "")
	if not await _wait(func(): return nm.peers.size() >= 2, 20.0):
		_check("hôte : client connecté", false)
		return
	nm.set_coop_mode(1)                        # répliqué aux clients (comme le bouton du lobby)
	await _sleep(0.5)
	nm.start_game()
	var w = await _wait_node(func(): return get_first_node_in_group("coop_world"), 10.0)
	if w == null:
		_check("hôte : monde « énigmes » lancé", false)
		return
	await _sleep(1.5)
	for e in get_nodes_in_group("enemies"):
		e.queue_free()                         # test de rendu : pas de combat pendant l'énigme
	await _common(w, stage, 0)
	_check("PB7 : herse 0 étiquetée « ← <nom de l'invité> », levier correspondant « → toi »", \
		w._gates[0][0].visual.label.begins_with("← ") and w._gates[0][0].visual.label != "← " + gd_L("coop_you") \
		and w._levers[1][0].visual.label == "→ " + gd_L("coop_you") and w._gates[0][0].visual.color == w._levers[1][0].visual.color)
	_shop(w, stage, 0)
	await _sleep(1.0)
	w.request_pull_lever(1, 0)                 # levier 0 de la salle 1 -> ouvre la herse 0 de la salle 0
	await _wait(func(): return stage._room3d._pz_gates[0].position.y < -1.5, 4.0)
	_check("herse ouverte -> enfoncée dans le sol en 3D (y=%.2f)" % stage._room3d._pz_gates[0].position.y,
		stage._room3d._pz_gates[0].position.y < -1.5 and stage._room3d._pz_gates[1].position.y > -0.01)
	# Coffre de SA salle, rendu seul ; l'ouvrir profite aussi à l'invité, dans une autre salle.
	var ch: Dictionary = w._chests.list[0]
	_check("un coffre par salle, seul celui de la salle affichée est rendu", w._chests.list.size() == 2 \
		and stage._room3d._props.has("k_%d" % ch.node.get_instance_id()) and not stage._room3d._props.has("k_%d" % w._chests.list[1].node.get_instance_id()))
	w._local_player().global_position = ch.pos + Vector2(0, 60)
	_check("hôte : coffre ouvert", w._chests.try_open(w._local_player()) and ch.opened)
	w.net_collect_key.rpc(0)
	await process_frame
	await process_frame
	_check("clé ramassée -> clé 3D masquée", not stage._room3d._pz_key.visible)
	await _sleep(1.5)
	w.net_boss_begin.rpc()
	await _boss_phase(w, stage)
	await _sleep(1.5)
	var gold0: int = get_root().get_node("GameData").meta_gold
	w.net_win.rpc()
	await _check_prize(gold0)
	await _sleep(4.0)                          # le client constate puis quitte

# ------------------------------------------------------------------ client
func _run_client(nm, stage) -> void:
	await _sleep(2.0)
	_check("client : connexion lancée", nm.join_game("127.0.0.1") == "")
	var w = await _wait_node(func(): return get_first_node_in_group("coop_world"), 20.0)
	if w == null:
		_check("client : monde « énigmes » reçu", false)
		return
	await _common(w, stage, 1)
	_shop(w, stage, 1)
	var lever_on := func():
		var lv: Node3D = stage._room3d._pz_levers[0]
		var lamp: StandardMaterial3D = (lv.get_node("lamp") as MeshInstance3D).material_override
		var pc: Color = lv.get_node("lamp").get_meta("pair", Color.BLACK)   # (PB7) couleur de la paire, pleine une fois tiré
		return lv.get_node("arm").rotation.z < -0.4 and lamp.albedo_color.is_equal_approx(pc) and pc.v > 0.8
	await _wait(lever_on, 10.0)
	_check("client : levier tiré (RPC) -> bras basculé + lampe pleine (couleur de paire)", lever_on.call())
	_check("client : l'autre levier reste relevé", stage._room3d._pz_levers[1].get_node("arm").rotation.z > 0.4)
	await _wait(func(): return w._chests.list[0].opened, 8.0)
	_check("client : coffre de la salle de l'hôte ouvert, butin reçu ici (%d or)" % w._local_player().gold, w._chests.list[0].opened and w._local_player().gold >= 10)
	_check("client : les coffres sont aux mêmes places, le sien reste fermé", w._chests.list.size() == 2 and not w._chests.list[1].opened)
	var gold0: int = get_root().get_node("GameData").meta_gold
	await _boss_phase(w, stage)
	await _check_prize(gold0)

## Un marchand par salle, aux mêmes places partout ; seul celui de la salle affichée est rendu.
func _shop(w, stage, i: int) -> void:
	var gd = get_root().get_node("GameData")
	var want: Vector2 = gd.room_origin(i) + gd.ROOM_SIZE * Vector2(0.88, 0.20) - Vector2(0, 10)
	_check("marchands aux places communes", w._merchant.list.size() == 2 and w._merchant.list[i].distance_to(want) < 1.0)
	_check("marchand de cette salle dans le décor 3D", load("res://scripts/next/NextBridge.gd").puzzle_layout(w, stage._puzzle_idx).get("merchant", Vector2.ZERO) == w._merchant.list[i])

## Victoire : chaque poste reçoit la prime sur SA progression, une seule fois.
func _check_prize(gold0: int) -> void:
	var gd = get_root().get_node("GameData")
	await _wait(func(): return gd.meta_gold != gold0, 12.0)
	await _sleep(0.5)
	_check("victoire : prime de %d or reçue ici (%d)" % [gd.coop_win_gold(), gd.meta_gold - gold0], gd.meta_gold - gold0 == gd.coop_win_gold())
# ------------------------------------------------------------------ utilitaires
func _players(stage) -> Array:
	var out := []
	for k in stage._actors:
		var a = stage._actors[k]
		if is_instance_valid(a) and a.kind == "player" and not a.is_queued_for_deletion():
			out.append(a)
	return out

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
	print(("  [%s] OK   " if ok else "  [%s] FAIL ") % _role + label)
	if not ok:
		_fails += 1

func gd_L(k: String) -> String:
	return get_root().get_node("GameData").L(k)
