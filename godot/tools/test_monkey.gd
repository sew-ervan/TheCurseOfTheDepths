extends SceneTree
## « Singe » : actions au hasard (graine fixe) à travers les VRAIS écrans et le donjon, avec contrôle
## d'invariants après chacune : jeu jamais figé sans écran ouvert, un seul joueur, un seul monde, PV et or
## cohérents, pas d'accumulation de nœuds. Les erreurs de script se lisent dans la sortie (SCRIPT ERROR).
## Arguments : --fixed-fps 30 … -- <graine> <nombre d'actions> [next] [deep : peu de menus, boss battus,
## mondes enchaînés jusqu'au Reflet et à la boucle suivante]. Bac à sable : rien n'est écrit sur disque.
var fails := 0
var gd
var main
var rng := RandomNumberGenerator.new()
var trace: Array = []
var seen := {}
var deaths := 0
var wins := 0
var rooms := 0
var deep := false
var top_loop := 0
var reflets := 0

func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	rng.seed = int(a[0]) if a.size() > 0 else 1
	seed(rng.seed)
	var steps := int(a[1]) if a.size() > 1 else 1500
	gd = get_root().get_node("GameData")
	gd.render_mode = gd.RenderMode.NEXT if a.has("next") else gd.RenderMode.OG
	gd.tutorial_seen = true
	deep = a.has("deep")
	gd.max_loop = 14
	main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	var base_nodes := -1
	for i in steps:
		_act()
		for _f in rng.randi_range(1, 4):
			await process_frame
		_invariants(i)
		if fails > 12:
			break
	# retour au menu : tout ce que la partie a créé doit être libéré
	var peak := get_node_count()
	for k in 3:
		paused = false
		main._show_menu()
		for _f in 200: await process_frame
		if k == 0: base_nodes = get_node_count()
	if get_node_count() > base_nodes + 60:
		_fail("nœuds accumulés au menu : %d -> %d" % [base_nodes, get_node_count()])
	print("graine %d : %d actions, %d salles, %d morts, %d mondes vaincus (Reflet %d), monde atteint %d, nœuds %d -> %d, orphelins %d" % [rng.seed, steps, rooms, deaths, wins, reflets, top_loop, peak, get_node_count(), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))])
	var tally := {}
	for t in trace: tally[t] = int(tally.get(t, 0)) + 1
	print("écrans vus : ", seen.keys().size(), "  actions : ", tally)
	print("FAILS: %d" % fails)
	quit()

func _fail(m: String) -> void:
	fails += 1
	print("  [KO] %s  <- %s" % [m, " | ".join(trace.slice(-8))])

func _world():
	var c = main._current
	return c if c != null and is_instance_valid(c) and c.has_method("_load_room") else null

func _buttons(n: Node, out: Array) -> Array:
	if n is BaseButton and n.is_visible_in_tree() and not n.disabled and not n.is_queued_for_deletion():
		out.append(n)
	for c in n.get_children(): _buttons(c, out)
	return out

## Boutons à ne pas presser : quitter, réseau, presse-papiers, liens, éditeur tactile (attend un glisser).
func _banned(t: String) -> bool:
	for k in ["quit", "multiplayer", "transfer_copy", "transfer_paste", "transfer_title", "friends"]:
		if t == gd.L(k): return true
	return false

func _key(action: String) -> void:
	for p in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action; ev.pressed = p
		Input.parse_input_event(ev)

func _act() -> void:
	var r := rng.randf()
	var w = _world()
	if deep and _deep(w):
		return
	var overlay := _buttons(main, []) if (main._ui != null or paused) else []
	if overlay.size() > 0 and r < 0.8:
		var b = overlay[rng.randi() % overlay.size()]
		var t: String = String(b.text) if b is Button else String(b.name)
		if _banned(t):
			return
		seen[t] = true
		trace.append("bouton « %s »" % t.substr(0, 28).replace("\n", " "))
		if b.toggle_mode: b.button_pressed = not b.button_pressed
		b.pressed.emit()
		return
	if r < 0.25 or main._ui != null:
		var acts := ["pause", "ui_cancel", "inventory", "map", "interact"]
		var act: String = acts[rng.randi() % acts.size()]
		trace.append("touche " + act)
		_key(act)
		return
	if w == null:
		if main._state == main.State.HUB and main._current != null:
			trace.append("porte du campement")
			main._current.enter_dungeon.emit()
		return
	if paused or w._player == null or w._player.is_dead:
		_key("interact")
		return
	var p = w._player
	match rng.randi() % 11:
		0, 1:
			trace.append("salle nettoyée")
			for e in get_nodes_in_group("enemies"):
				if w._room.is_ancestor_of(e): e.take_damage(9999999, Vector2.ZERO)
		2, 3:
			var dirs := []
			var d: Dictionary = w._find_room(w._grid)
			for k in ["north", "south", "east", "west"]:
				if d.get(k, false): dirs.append(k)
			if dirs.size() > 0:
				rooms += 1
				trace.append("porte")
				w._on_door_entered(dirs[rng.randi() % dirs.size()])
		4:
			trace.append("dégâts")
			p.take_damage(rng.randi_range(1, 60), Vector2(50, 0))
		5:
			trace.append("attaque, tir, bombe, objet")
			p.attack(p.global_position + Vector2(80, 0)); p.shoot(p.global_position + Vector2(80, 10))
			for a in ["bomb", "active_item", "weapon_next", "dash", "block"]: _key(a)
		6 when not deep:
			trace.append("salle du boss")
			w._load_room(_boss_grid(w), gd.ROOM_SIZE * 0.5)
			w._room.activate_boss()
		7:
			trace.append("interaction sur un objet")
			for c in w._room.get_children():
				if c is Node2D and c != p and rng.randf() < 0.3:
					p.global_position = c.global_position; break
			_key("interact")
		8:
			p.gold += rng.randi_range(0, 120)
			trace.append("or"); p.heal(40)
		9:
			trace.append("portail")
			if _boss_dead(w):
				wins += 1
				w.completed.emit()
		10:
			if rng.randf() < 0.25:
				trace.append("mort")
				deaths += 1
				p.revive_used = true; p._revive_ready = false
				p._invincible_t = 0.0; p.armor = 0
				p.take_damage(9999999, Vector2.ZERO)

## Avance la partie : écrans de fin vers l'avant, boss battu pour de vrai (toutes ses formes), portail.
func _deep(w) -> bool:
	top_loop = maxi(top_loop, gd.loop_count)
	if main._state == main.State.MENU and main._ui != null and rng.randf() < 0.5:
		trace.append("nouvelle partie")
		gd.daily_mode = false
		gd.start_new_run(); gd.roll_run_omen(); main._start_hub(rng.randi() % 3)
		return true
	if main._state == main.State.VICTORY and main._ui != null:
		trace.append("écran de victoire")
		if main._ui.has_signal("choice"):
			main._ui.choice.emit(true)
			return true
		for b in _buttons(main._ui, []):
			if b is Button and b.text in [gd.L("continue_next"), gd.L("reflet_enter")]:
				b.pressed.emit(); return true
	if w != null and not paused and w._player != null and not w._player.is_dead and rng.randf() < 0.5:
		w._player.health = w._player.max_health
		if w._grid != _boss_grid(w):
			trace.append("antre du boss")
			w._load_room(_boss_grid(w), gd.ROOM_SIZE * 0.5); w._room.activate_boss()
		elif _boss_dead(w):
			trace.append("portail")
			wins += 1
			if gd.nightmare_mode: reflets += 1
			w.completed.emit()
		else:
			trace.append("coup au boss")
			if w._room.boss_dormant(): w._room.activate_boss()
			var b = w._room.get_active_boss()
			if b != null:          # les coups sont plafonnés et trempés : PV amenés au bord, puis vrai coup
				b._in_intro = false; b._shift_t = 0.0; b._guarding = false
				b.health = 1 if b.form_count() > 1 or b.phase >= 3 else mini(b.health, int(b.max_health * (3 - b.phase) / 3.0) + 1)
				b.take_damage(int(b.max_health * 0.4), Vector2.ZERO)
		return true
	return false

func _boss_grid(w) -> Vector2i:
	var T = load("res://scripts/WorldGenerator.gd").RoomType.BOSS
	for rr in w._world:
		if rr.get("type", -1) == T: return Vector2i(rr.gx, rr.gy)
	return Vector2i.ZERO

func _boss_dead(w) -> bool:
	return bool(w._find_room(_boss_grid(w)).get("cleared", false)) and w._grid == _boss_grid(w)

func _invariants(i: int) -> void:
	var players := get_nodes_in_group("players").filter(func(x): return not x.is_queued_for_deletion())
	if main._state == main.State.PLAYING and players.size() != 1:
		_fail("action %d : %d joueurs" % [i, players.size()])
	var w = _world()
	if main._state == main.State.PLAYING:
		if w == null:
			_fail("action %d : en jeu sans monde" % i)
			return
		var p = w._player
		if p.health > p.max_health: _fail("PV %d > max %d" % [p.health, p.max_health])
		if p.gold < 0 or p.bombs < 0 or p.keys < 0: _fail("ressource négative")
		if not is_finite(p.global_position.x): _fail("position invalide")
		if w._world_load_problem() != "": _fail("salle perdue : " + w._world_load_problem())
		var open: bool = main._ui != null and is_instance_valid(main._ui)
		for l in ["_map_layer", "_inventory_layer", "_dlg_layer"]:
			var n = w.get(l)
			if n != null and is_instance_valid(n) and not n.is_queued_for_deletion(): open = true
		if w._shop_open: open = true
		if paused and not open: _fail("action %d : jeu figé sans écran ouvert" % i); paused = false
		if not paused and main._ui != null and is_instance_valid(main._ui) and not main._ui.is_queued_for_deletion(): _fail("action %d : menu ouvert, jeu non figé" % i)
	var menus: Array = main.get_children().filter(func(c): return c.has_meta("menu_screen") and not c.is_queued_for_deletion())
	if menus.size() > 1: _fail("action %d : %d écrans superposés" % [i, menus.size()])
	if Engine.time_scale <= 0.0: _fail("temps arrêté")
