extends SceneTree
## Coffres partagés en coop, hôte SEUL (le réseau réel à deux postes : check_next_coop, check_next_puzzle) :
##  - donjon partagé : où l'hôte les pose (trésor, défi, maudite, une salle normale sur quatre) ;
##  - ouverture refusée : trop loin, à terre, déjà ouvert, index ou salle périmés ; butin versé UNE fois ;
##  - une salle déjà nettoyée ne redonne rien ; plus aucun tirage d'arme « invisible » ;
##  - tirage commun au solo (ChestLoot) : jamais une arme déjà possédée, une relique si tout est possédé ;
##  - énigmes : un coffre par salle, derrière les deux herses.
var _fails := 0
var RT: Dictionary                     # types de salle, chargés après les autoloads

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	var nm = get_root().get_node("NetManager")
	gd.dev_run = true
	RT = load("res://scripts/WorldGenerator.gd").RoomType
	gd.loop_count = 0
	gd.render_mode = 0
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
	w.set_physics_process(false)           # on pilote les salles à la main
	w.set_process(false)
	var p = get_nodes_in_group("players")[0]
	_check("salle de départ : aucun coffre", w._chests.list.is_empty())

	# --- placement, par type de salle ---
	var room: Dictionary = w._room_at(Vector2i.ZERO)
	_enter(w, room, RT.TREASURE)
	var n: int = w._chests.list.size()
	_check("trésor : un ou deux coffres (%d)" % n, n in [1, 2])
	_enter(w, room, RT.TREASURE, true)
	_check("trésor revisité : aucun coffre", w._chests.list.is_empty())
	_enter(w, room, RT.DEVIL_DEAL)
	_check("pacte : aucun coffre (comme en solo)", w._chests.list.is_empty())
	for c in [[RT.CHALLENGE, 1], [RT.CURSED, 2]]:
		_enter(w, room, c[0])
		_check("défi/maudite : rien avant la victoire", w._chests.list.is_empty())
		w._finish_room(true)
		_check("défi/maudite nettoyée : %d coffre(s)" % c[1], w._chests.list.size() == c[1])
	var with := 0
	var bad := 0
	for k in 200:
		_enter(w, room, RT.NORMAL)
		with += 1 if w._chests.list.size() == 1 else 0
		for c in w._chests.list:
			for pl in w._pillars:
				bad += 1 if pl.position.distance_to(c.pos) < 100.0 else 0
		for e in get_nodes_in_group("enemies"):
			e.free()
	_check("salle normale : coffre environ une fois sur quatre (%d/200)" % with, with > 25 and with < 80)
	_check("jamais sur un pilier", bad == 0)

	# --- ouverture validée ---
	w.net_setup_room(0, 0)
	w._chests.net_add(Vector2(800, 600), true)
	var ch: Dictionary = w._chests.list[0]
	var gen: int = w._chests._gen
	p.relics.clear()
	gd.run_omen = {}
	p.gold = 0
	p.global_position = Vector2(300, 300)
	_check("touche loin du coffre : rien", not w._chests.try_open(p))
	w._chests.request_open(gen, 0)
	_check("demande forgée à distance : refusée", not ch.opened and p.gold == 0)
	p.global_position = Vector2(850, 600)
	w._chests.request_open(gen, 5)
	w._chests.request_open(gen, -1)
	w._chests.request_open(gen - 1, 0)
	_check("index hors limites, salle précédente : refusés", not ch.opened)
	p.is_downed = true
	w._chests.request_open(gen, 0)
	_check("joueur à terre : refusé", not ch.opened)
	p.is_downed = false
	w._toast_label.visible = false
	_check("à côté : s'ouvre", w._chests.try_open(p) and ch.opened and ch.node.frame == 1)
	_check("coffre doré : 20 à 50 or (%d)" % p.gold, p.gold >= 20)
	_check("butin annoncé (%s)" % w._toast_label.text, w._toast_label.visible and w._toast_label.text != "")
	var g1: int = p.gold
	var r1: int = p.relics.size()
	w._chests.request_open(gen, 0)
	w._chests.net_open(gen, 0)
	_check("butin versé une seule fois", p.gold == g1 and p.relics.size() == r1 and not w._chests.try_open(p))

	# --- tirage commun ---
	var loot = load("res://scripts/ChestLoot.gd")
	var kinds := {}
	var dup := false
	for k in 400:
		p.weapons = []
		p.shields = []
		var g: Dictionary = loot.give(p, false)
		kinds[g.kind] = int(kinds.get(g.kind, 0)) + 1
		_silent(loot.text(g) == "", "texte vide : %s" % str(g))
	_check("contenu : reliques, équipement, objets, soins (%s)" % str(kinds), kinds.size() >= 4 and kinds.get("relic", 0) > 120 and kinds.get("weapon", 0) + kinds.get("shield", 0) > 60)
	p.weapons = []
	p.shields = []
	for k in 60:
		var before: Array = p.weapons + p.shields.map(func(s): return 100 + s)
		var g: Dictionary = loot.gear(p)
		if not g.is_empty():
			dup = dup or (int(g.id) + (100 if g.kind == "shield" else 0)) in before
	_check("jamais une pièce déjà possédée", not dup and not p.weapons.is_empty())
	_check("tout possédé : plus de pièce à tirer", loot.gear(p).is_empty())
	var gear_left := false
	for k in 100:
		gear_left = gear_left or loot.give(p, false).kind in ["weapon", "shield"]
	_check("tout possédé : une relique à la place", not gear_left)
	_check("l'ancien tirage sans coffre a disparu", not p.has_method("net_find_gear"))

	# --- énigmes ---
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
	nm.start_game()
	w = await _world()
	if w == null or w.get("_levers") == null:
		_check("énigmes lancées", false)
		return _end()
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	p = get_nodes_in_group("players")[0]
	_check("énigmes : un coffre par salle", w._chests.list.size() == w._n)
	ch = w._chests.list[0]
	_check("derrière la deuxième herse, hors du sceau", ch.pos.x > w._gates[0][1].visual.position.x + 90.0 and not w._goals[0].has_point(ch.pos))
	p.global_position = ch.pos + Vector2(0, 50)
	p.gold = 0
	await process_frame
	Input.action_press("interact")
	await process_frame
	await process_frame
	Input.action_release("interact")
	_check("touche « interagir » : ouvert, or reçu (%d)" % p.gold, ch.opened and p.gold >= 10)
	_check("butin annoncé (%s)" % w._hud._alert_text, w._hud._alert_text != "")
	_end()

func _enter(w, room: Dictionary, type: int, cleared := false) -> void:
	room["type"] = type
	room["event"] = ""
	room["cleared"] = cleared
	w.net_setup_room(0, 0)
	w._host_populate_room(-1)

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
