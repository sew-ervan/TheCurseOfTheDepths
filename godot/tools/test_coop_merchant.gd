extends SceneTree
## Marchand en coop, hôte SEUL (deux postes réels : check_next_coop, check_next_puzzle) :
##  - donjon partagé : salle de la boutique et « Marchand errant », jamais ailleurs, ni pilier ni coffre dessus ;
##  - boutique : or du joueur, refus sans or, pièce possédée jamais repayée, articles inutiles retirés ;
##  - partie NON figée : joueur immobile, panneau refermé par Échap, un coup reçu, l'éloignement, la mise à terre
##    ou un changement de salle ;
##  - énigmes : un marchand par salle, atteignable et hors du sceau ; PV max achetés gardés au monde suivant.
var _fails := 0
var RT: Dictionary

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	var nm = get_root().get_node("NetManager")
	gd.dev_run = true
	RT = load("res://scripts/WorldGenerator.gd").RoomType
	gd.loop_count = 0
	gd.render_mode = 0
	gd.run_omen = {}
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	_check("serveur ouvert (seul)", nm.host_game() == "")
	nm.set_coop_mode(0)
	await create_timer(0.3).timeout
	nm.start_game()
	var w = await _world()
	if w == null:
		_check("donjon partagé lancé", false)
		return _end()
	w.set_physics_process(false)           # les salles sont pilotées à la main
	var p = get_nodes_in_group("players")[0]
	var m = w._merchant
	var mid: Vector2 = gd.ROOM_SIZE * 0.5
	var shops: int = w._world.filter(func(r): return int(r.type) == RT.SHOP).size()
	_check("une boutique sur la carte du monde (%d)" % shops, shops == 1)

	# --- placement ---
	var room: Dictionary = w._room_at(Vector2i.ZERO)
	for t in [RT.NORMAL, RT.TREASURE, RT.CHALLENGE, RT.CURSED, RT.DEVIL_DEAL]:
		_enter(w, room, t, "")
		_silent(not m.list.is_empty(), "marchand dans une salle de type %d" % t)
	var bad := 0
	var seen := 0
	for k in 60:
		w._seed = k
		_enter(w, room, RT.NORMAL, "merchant")
		seen += 1 if m.list.size() == 1 else 0
		for pl in w._pillars:
			bad += 1 if pl.position.distance_to(mid) < 200.0 else 0
		for c in w._chests.list:
			bad += 1 if c.pos.distance_to(mid) < 200.0 else 0
		await process_frame
	_check("« Marchand errant » : présent à chaque fois (%d/60)" % seen, seen == 60)
	_check("ni pilier ni coffre sur l'étal", bad == 0)
	_enter(w, room, RT.SHOP, "")
	await process_frame
	_check("boutique : un marchand, des portes ouvertes", m.list.size() == 1 and w._doors_open)
	_enter(w, room, RT.SHOP, "", true)
	await process_frame
	_check("boutique revisitée : il est toujours là, en un seul exemplaire", m.list.size() == 1 and _count(m, "StaticBody2D") == 1)

	var top := -99
	for c in m.get_children():
		if c is Sprite2D:
			top = maxi(top, m.z_index + c.z_index)
	_check("étal dessiné sous le héros (z %d < %d)" % [top, p.z_index], top < p.z_index)
	# --- solide, atteignable ---
	p.global_position = mid + Vector2(0, 260)
	for i in 60:
		p.velocity = Vector2(0, -400)
		p.move_and_slide()
		await physics_frame
	_check("étal solide (arrêt à %.0f px)" % (p.global_position.y - mid.y), p.global_position.y > mid.y + 60.0)
	var stop: Vector2 = p.global_position
	p.global_position = mid + Vector2(0, 300)
	_check("trop loin : rien", not m.try_open(p) and not w.shop_open())
	p.global_position = stop

	# --- achats ---
	p.gold = 0
	p.weapons = []
	p.shields = []
	await _press("interact")
	_check("touche « interagir » : boutique ouverte, partie non figée", w.shop_open() and not paused)
	if not w.shop_open():
		return _end()
	_check("bombes retirées (impossibles à poser en coop)", _btn(m, gd.L("shop_bombs")) == null and _btn(m, gd.L("item_blink")) != null)
	var hp0: int = p.max_health
	_btn(m, gd.L("shop_maxhp")).pressed.emit()
	_check("sans or : refusé et annoncé", p.max_health == hp0 and p.gold == 0 and w._toast_label.text == gd.L("not_enough"))
	p.gold = 200
	_btn(m, gd.L("shop_maxhp")).pressed.emit()
	_check("+30 PV max : 55 or", p.max_health == hp0 + 30 and p.hp_bonus == 30 and p.gold == 145)
	_btn(m, gd.L("wpn_shotgun")).pressed.emit()
	_btn(m, gd.L("wpn_shotgun")).pressed.emit()
	_check("arme achetée une fois, rééquipée sans repayer (%d or)" % p.gold, p.gold == 85 and p.weapon_type == 1 and p.weapons == [1])
	# Joueur immobile tant que le panneau est ouvert ; le clic qui achète ne frappe pas.
	var at: Vector2 = p.global_position
	var atk: int = p.attack_id
	Input.action_press("move_down")
	Input.action_press("attack")
	Input.action_press("dash")
	for i in 15:
		await physics_frame
	_check("panneau ouvert : ni déplacement, ni coup, ni esquive", p.global_position.distance_to(at) < 1.0 and p.attack_id == atk and not p.is_dashing)
	for a in ["move_down", "attack", "dash"]:
		Input.action_release(a)
	await _press("inventory")
	_check("inventaire ignoré par-dessus la boutique", w._inventory_layer == null or not is_instance_valid(w._inventory_layer))

	# --- fermetures ---
	var k := InputEventKey.new()
	k.keycode = KEY_ESCAPE
	k.physical_keycode = KEY_ESCAPE
	k.pressed = true
	Input.parse_input_event(k)
	await process_frame
	await process_frame
	k = k.duplicate()
	k.pressed = false
	Input.parse_input_event(k)
	await process_frame
	_check("Échap : boutique fermée, pas de menu pause derrière", not w.shop_open() and (main._ui == null or not is_instance_valid(main._ui)))
	_check("joueur de nouveau libre", not p.ui_busy)
	m.try_open(p)
	_check("Retour (Android) : fermée", w.close_overlay() and not w.shop_open() and not p.ui_busy)
	m.try_open(p)
	p.health -= 5
	await process_frame
	await process_frame
	_check("un coup reçu : fermée", not w.shop_open())
	m.try_open(p)
	p.global_position = mid + Vector2(0, 400)
	await process_frame
	await process_frame
	_check("joueur déplacé : fermée", not w.shop_open())
	p.global_position = stop
	m.try_open(p)
	p.is_downed = true
	await process_frame
	await process_frame
	_check("mis à terre : fermée", not w.shop_open())
	p.is_downed = false
	m.try_open(p)
	_enter(w, room, RT.TREASURE, "")
	await process_frame
	await process_frame
	_check("changement de salle : fermée, marchand parti, joueur libre", not w.shop_open() and m.list.is_empty() and not p.ui_busy and _count(m, "StaticBody2D") == 0)

	# --- équipement gardé au monde suivant ---
	var l: Dictionary = p.loadout()
	_check("PV max achetés dans l'équipement conservé", int(l.hp_bonus) == 30)
	_economy(w, RT)
	nm.leave()
	main.queue_free()
	await create_timer(0.5).timeout
	await process_frame
	main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	_check("serveur rouvert (énigmes)", nm.host_game() == "")
	nm.set_coop_mode(1)
	await create_timer(0.3).timeout
	gd.coop_loadout = {}
	nm.start_game()
	w = await _world()
	if w == null or w.get("_levers") == null:
		_check("énigmes lancées", false)
		return _end()
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	p = get_nodes_in_group("players")[0]
	var base: int = p.max_health - p.hp_bonus
	m = w._merchant
	_check("énigmes : un marchand par salle", m.list.size() == w._n)
	var spot: Vector2 = m.list[0]
	var stall := Rect2(spot + Vector2(-100, 0), Vector2(200, 80))
	_check("derrière la deuxième herse, hors du sceau, de la clé et du coffre", stall.position.x > w._gates[0][1].visual.position.x + 90.0 \
		and not stall.grow(40).intersects(w._goals[0]) and not stall.grow(40).has_point(w._keys[0].node.position) and not stall.grow(40).has_point(w._chests.list[0].pos))
	p.global_position = spot + Vector2(0, 105)
	p.gold = 100
	await _press("interact")
	_check("énigmes : boutique ouverte, sans bombes ni Clignotement", w.shop_open() and _btn(m, gd.L("shop_bombs")) == null and _btn(m, gd.L("item_blink")) == null)
	if w.shop_open():
		_btn(m, gd.L("item_medkit")).pressed.emit()
		_check("objet acheté, annoncé (%s)" % w._hud._alert_text, p.active_item == 1 and p.gold == 60 and w._hud._alert_text != "")
	_check("énigmes : Échap / Retour ferment la boutique d'abord", w.close_overlay() and not w.shop_open() and not w.close_overlay())
	# Monde suivant : un joueur neuf reprend cet équipement.
	gd.coop_loadout = {"relics": [], "weapons": [], "gold": 12, "hp_bonus": 30}
	var q = load("res://scenes/Player.tscn").instantiate()
	q.name = p.name
	p.name = "ancien"
	p.get_parent().add_child(q)
	await process_frame
	_check("monde suivant : +30 PV max gardés (%d -> %d), or aussi" % [base, q.max_health], q.hp_bonus == 30 and q.gold == 12 and q.max_health >= 30 + 20 and q.health == q.max_health)
	_end()

## Or moyen reçu par un joueur et par monde en donjon partagé : toutes les salles faites, cartes réelles.
func _economy(_w, _rt) -> void:
	var gen = load("res://scripts/WorldGenerator.gd").new()
	var chest := 20.0 + 0.25 * 15.0
	var ev := {"gilded": 32.5, "cache": 20.0, "merchant": 16.0, "glass": 24.0}
	var out := []
	for wi in 7:
		var tot := 0.0
		for k in 200:
			for r in gen.generate_world(wi, 1, 1000 + k):
				match int(r.type):
					RT.NORMAL: tot += 0.25 * chest + float(ev.get(r.get("event", ""), 0.0))
					RT.TREASURE: tot += 1.5 * 20.0 + 1.5 * 0.25 * 15.0
					RT.CHALLENGE: tot += 20.0
					RT.CURSED: tot += 40.0
		out.append(roundi(tot / 200.0))
	print("  or moyen par monde et par joueur (calcul) : ", out)

func _enter(w, room: Dictionary, type: int, event: String, cleared := false) -> void:
	room["type"] = type
	room["event"] = event
	room["cleared"] = cleared
	w.net_setup_room(0, 0)
	w._host_populate_room(-1)
	for e in get_nodes_in_group("enemies"):
		e.free()

func _press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await process_frame
	await process_frame
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	await process_frame

func _btn(m, text: String):
	for b in m.find_children("*", "Button", true, false):
		if not b.is_queued_for_deletion() and text in b.text:
			return b
	return null

func _count(m, cls: String) -> int:
	return m.get_children().filter(func(c): return c.is_class(cls) and not c.is_queued_for_deletion()).size()

func _world():
	for i in 400:
		await process_frame
		var w = get_first_node_in_group("coop_world")
		if w and get_nodes_in_group("players").size() > 0:
			await process_frame
			return w
	return null

func _end() -> void:
	get_root().get_node("NetManager").leave()
	print("FAILS: %d" % _fails)
	quit()

func _silent(bad: bool, label: String) -> void:
	if bad:
		_check(label, false)

func _check(label: String, ok: bool) -> void:
	print(("  [OK]  " if ok else "  [FAIL] ") + label)
	if not ok:
		_fails += 1
