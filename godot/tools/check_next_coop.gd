extends SceneTree
## NEXT Phase 4 (coop « donjon partagé ») — test RÉSEAU RÉEL à 2 processus (localhost) :
##   ... --script tools/check_next_coop.gd -- host     et     ... -- client
## Les DEUX postes passent en rendu NEXT et vérifient leur propre couche 3D :
##  - activation sur le monde coop, 2D masquée, salle 3D construite ;
##  - les 2 héros rendus, exactement UN marqué « local » (caméra/fondu suivent le sien) ;
##  - salle de départ NON sautée (régression : l'équipe apparaissait à ~80 px de la porte sud et
##    partait aussitôt dans la salle voisine -> portes « armées » seulement après s'en être éloigné) ;
##  - portes : herses levées quand la salle est sûre (état répliqué) ;
##  - passage de porte piloté par l'hôte -> décor reconstruit chez l'hôte ET chez le client ;
##  - ennemis de la vague répliqués -> rendus en 3D chez le client ;
##  - coffre posé par l'hôte : ouverture demandée par l'invité (refusée de loin), butin sur les DEUX postes, 3D ;
##  - explosion (RPC) -> boule de feu 3D chez le client ;
##  - tir de boss : style visuel transmis par le spawner réseau -> projectile propre au boss.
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

func _common(w, stage) -> void:
	await _wait(func(): return stage._active and stage._room3d != null, 8.0)
	_check("couche 3D active sur le monde coop (donjon partagé)", stage._active and stage._shared_mode and stage._room3d != null)
	_check("2D du monde coop masquée", not w.visible)
	await _wait(func(): return _players(stage).size() >= 2, 8.0)
	var ps := _players(stage)
	var locals := 0
	for a in ps:
		if bool(a.get_meta("local", false)):
			locals += 1
	_check("2 héros rendus en 3D (%d), un seul « local » (%d)" % [ps.size(), locals], ps.size() >= 2 and locals == 1)
	await _sleep(2.5)                         # l'équipe apparaît à ~80 px de la porte sud
	_check("salle de départ NON sautée (porte pas armée à l'apparition)", w._grid == Vector2i.ZERO)
	# PB6 : portes visibles en 3D quand LES DEUX postes sont en NEXT (le décor était construit avant
	# que net_setup_room ne crée les portes -> salle de départ sans porte, jamais reconstruite).
	_check("portes 3D = portes du monde coop (%d herses / %d portes)" % [stage._room3d._gates.size(), w._doors.size()], \
		w._doors.size() > 0 and stage._room3d._gates.size() == w._doors.size() and stage._room3d._thresholds.size() == w._doors.size())
	# PB8 : HUD coop — PV du joueur local, équipier (nom, PV, connecté) et latence mesurée.
	await _sleep(0.6)
	var hud = w._hud
	_check("HUD coop : PV du joueur local", hud != null and int(hud.p.get("max_hp", 0)) > 0)
	_check("HUD coop : 1 équipier affiché, connecté", hud != null and hud.mates.size() == 1 and bool(hud.mates[0].connected))
	_check("HUD coop : latence de l'équipier/hôte mesurée (%s)" % str(hud.mates[0].get("ping", "-") if hud and hud.mates.size() > 0 else "-"), \
		hud != null and hud.mates.size() > 0 and (hud.mates[0].has("ping") or not w.multiplayer.is_server()))
	await _wait(func(): return bool(w._doors_open), 6.0)
	await process_frame                       # la couche 3D se synchronise à l'image suivante
	await process_frame
	var g = stage._room3d._gates
	_check("salle de départ sûre : herses levées en 3D", w._doors_open and (g.is_empty() or not g[0].visible))

## Coffre partagé : seul l'invité agit ; chaque poste reçoit le butin de SON joueur, une fois.
func _chest(w, stage, opener: bool) -> void:
	if not await _wait(func(): return not w._chests.list.is_empty(), 10.0):
		_check("coffre reçu de l'hôte", false)
		return
	var ch: Dictionary = w._chests.list[0]
	var me = w._local_player()
	me.relics.clear()                         # « Bourse du Gredin » fausserait le compte
	var g0: int = me.gold
	await _sleep(0.3)
	var key := "k_%d" % ch.node.get_instance_id()
	_check("coffre doré rendu en 3D", ch.rare and stage._room3d._props.has(key))
	if opener:
		w._chests.rpc_id(1, "request_open", w._chests._gen, 0)   # client modifié : demande à distance
		await _sleep(0.8)
		_check("client : ouverture à distance refusée par l'hôte", not ch.opened)
		me.global_position = ch.pos + Vector2(0, 60)
		await _sleep(0.5)
		_check("client : coffre à portée", w._chests.try_open(me))
		w._chests.try_open(me)                   # double appui : une seule ouverture
	await _wait(func(): return ch.opened, 8.0)
	await _sleep(0.5)
	_check("coffre ouvert sur ce poste", ch.opened and ch.node.frame == 1)
	var lid: Node3D = stage._room3d._props[key].get_node("lid")
	_check("couvercle levé en 3D (%.2f)" % lid.rotation.x, lid.rotation.x < -1.0)
	_check("butin reçu par le joueur de ce poste, une fois (%d or)" % (me.gold - g0), me.gold - g0 >= 20 and me.gold - g0 <= 50)
	await _sleep(1.0)

## Marchand : posé par chaque poste au même endroit, rendu en 3D ; l'invité achète, l'hôte ne paie rien.
func _shop_common(w, stage) -> void:
	_check("marchand au centre sur ce poste", w._merchant.list.size() == 1 and w._merchant.list[0].distance_to(Vector2(800, 598)) < 1.0)
	_check("marchand rendu en 3D", load("res://scripts/next/NextBridge.gd").shared_layout(w).get("merchant", Vector2.ZERO) == w._merchant.list[0] and stage._room3d != null)

func _shop_host(w, stage) -> void:
	for r in w._world:
		if int(r.type) == load("res://scripts/WorldGenerator.gd").RoomType.SHOP:
			w._grid = Vector2i(r.gx, r.gy)
	w.net_setup_room.rpc(w._grid.x, w._grid.y)
	w._host_populate_room(-1)
	await _sleep(1.5)
	_shop_common(w, stage)
	var g0: int = w._local_player().gold
	await _sleep(3.0)
	_check("hôte : achat de l'invité sans effet sur l'or d'ici", w._local_player().gold == g0 and not w.shop_open())

func _shop_client(w, stage) -> void:
	if not await _wait(func(): return not w._merchant.list.is_empty(), 10.0):
		_check("client : marchand reçu", false)
		return
	await _sleep(1.5)
	_shop_common(w, stage)
	var me = w._local_player()
	me.global_position = w._merchant.list[0] + Vector2(0, 105)
	me.gold = 100
	_check("client : boutique ouverte", w._merchant.try_open(me) and w.shop_open())
	var hp: int = me.max_health
	for b in w._merchant.find_children("*", "Button", true, false):
		if root.get_node("GameData").L("shop_maxhp") in b.text:
			b.pressed.emit()
	_check("client : +30 PV max payés ici (%d or)" % me.gold, me.max_health == hp + 30 and me.gold == 45)
	_check("client : boutique refermée", w.close_overlay() and not me.ui_busy)

# ------------------------------------------------------------------ hôte
func _run_host(nm, stage) -> void:
	_check("hôte : serveur ouvert", nm.host_game() == "")
	if not await _wait(func(): return nm.peers.size() >= 2, 20.0):
		_check("hôte : client connecté", false)
		return
	nm.coop_mode = 0
	nm.start_game()
	var w = await _wait_node(func(): return get_first_node_in_group("coop_world"), 10.0)
	if w == null:
		_check("hôte : monde coop lancé", false)
		return
	await _sleep(1.5)
	await _common(w, stage)
	w._chests.net_add.rpc(Vector2(800, 620), true)
	await _chest(w, stage, false)
	await _shop_host(w, stage)
	var id0: int = stage._room_id
	var dir := -1
	for d in w._doors:
		if not w._room_at(w._grid + w._dir_delta(d)).is_empty():
			dir = d
	w._go_through_door(dir)
	await _wait(func(): return stage._active and stage._room_id != id0, 5.0)
	_check("coffres de la salle précédente retirés", w._chests.list.all(func(c): return not c.opened))
	_check("hôte : passage de porte -> décor 3D reconstruit", stage._active and stage._room_id != id0)
	await _sleep(2.0)
	w.explosion_hit(Vector2(800, 600), 10.0, 0)   # RPC net_explosion_fx -> tous les postes
	await _sleep(1.0)
	w.spawn_enemy_projectile(Vector2(800, 300), Vector2.DOWN, 40.0, 0, false, 3)   # tir de boss « monde 3 »
	await _sleep(5.0)                         # le client constate puis quitte

# ------------------------------------------------------------------ client
func _run_client(nm, stage) -> void:
	await _sleep(2.0)
	_check("client : connexion lancée", nm.join_game("127.0.0.1") == "")
	var w = await _wait_node(func(): return get_first_node_in_group("coop_world"), 20.0)
	if w == null:
		_check("client : monde coop reçu", false)
		return
	await _common(w, stage)
	var id0: int = stage._room_id             # relevé AVANT le coffre : l'hôte change de salle juste après
	await _chest(w, stage, true)
	await _wait(func(): return stage._active and stage._room_id != id0, 15.0)
	_check("client : salle changée par l'hôte -> décor 3D reconstruit", stage._active and stage._room_id != id0)
	await _shop_client(w, stage)
	var enemies := func():
		var n := 0
		for k in stage._actors:
			var a = stage._actors[k]
			if is_instance_valid(a) and a.kind in ["enemy", "boss"]:
				n += 1
		return n
	await _wait(func(): return enemies.call() > 0 or bool(w._doors_open), 8.0)
	_check("client : ennemis répliqués rendus en 3D (%d) ou salle sûre" % enemies.call(), enemies.call() > 0 or bool(w._doors_open))
	var saw_blast := false
	var deadline := Time.get_ticks_msec() + 12000
	while Time.get_ticks_msec() < deadline and not saw_blast:
		await process_frame
		saw_blast = not stage._blasts.is_empty()
	_check("client : explosion (RPC) rendue en boule de feu 3D", saw_blast)
	var styled := false
	deadline = Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < deadline and not styled:
		await process_frame
		for pj in w.get_node("Projectiles").get_children():
			if int(pj.get_meta("boss_style", -1)) == 3 and stage._actors.has("j_%d" % pj.get_instance_id()):
				styled = true
	_check("client : tir de boss reçu AVEC son style (3) et rendu en 3D", styled)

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
