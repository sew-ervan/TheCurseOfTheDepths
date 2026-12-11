extends SceneTree
## Lancement des mondes + dialogues de boss : (1) 60 cartes générées valides ; (2) un drapeau résiduel
## (Reflet) n'empoisonne plus la partie suivante ; (3) monde vérifié jusqu'au bout (ready_ok) ;
## (4) salle perdue -> rechargée ; (5) mort du boss = plus aucun dialogue.
var fails := 0
func ck(n: String, ok: bool) -> void:
	print(("  ok " if ok else "  KO ") + n)
	if not ok: fails += 1
func _wait(s: float) -> void:
	await create_timer(s).timeout
func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	gd.dev_run = true
	var bd = get_root().get_node("BossDialogue")
	var gen = load("res://scripts/WorldGenerator.gd").new()
	var bad := 0
	for s in 60:
		var why: String = gen.problem(gen.generate_world(s % 7, s % 3, 1000 + s))
		if why != "":
			bad += 1
			print("   seed ", s, " : ", why)
	ck("60 cartes generees valides", bad == 0)
	# Boss : jamais à moins de 3 salles du départ, au moins 70 % de la profondeur de la carte.
	var near := 99
	var weak := 0
	var spots := {}
	for s in 1200:
		var m: Array = gen.generate_world(s % 7, s % 3, 5000 + s)
		var bd2: int = gen.boss_depth(m)
		var deep := 0
		for v in gen.depths(m).values():
			deep = maxi(deep, int(v))
		near = mini(near, bd2)
		if bd2 < int(deep * 0.6) or gen.problem(m) != "":
			weak += 1
		for r in m:
			if int(r.type) == 2:
				spots[Vector2i(r.gx, r.gy)] = true
	ck("1200 cartes : boss a %d salles au minimum, %d mal placees, %d emplacements" % [near, weak, spots.size()], near >= 3 and weak == 0 and spots.size() > 40)
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await _wait(0.6)
	gd.nightmare_mode = true          # reste d'un combat contre le Reflet quitte au menu
	gd.start_new_run()
	gd.nightmare_mode = true
	paused = true
	main._start_dungeon()
	await _wait(0.4)
	var w = main._current
	ck("drapeau residuel neutralise, vrai donjon", w != null and w._world.size() > 5 and not gd.nightmare_mode)
	ck("monde verifie (ready_ok) et non fige", w.ready_ok and not paused)
	w._room.free()
	w._watch_t = 0.0
	await _wait(1.3)
	ck("salle perdue -> rechargee", is_instance_valid(w._room) and w._room.is_inside_tree())
	# --- boss
	for r in w._world:
		if int(r.type) == 2:
			w._load_room(Vector2i(r.gx, r.gy), Vector2(900, 800))
	await _wait(0.2)
	w._room.activate_boss()
	var b = w._room.get_active_boss()
	b.died.connect(w._on_boss_killed)
	b.boss_say.connect(w._boss_say)
	b._in_intro = false
	w._boss_say("X", "ligne 1")
	w._boss_say("X", "ligne 2")
	await _wait(0.4)
	ck("dialogue affiche avant la mort", w._bdlg != null and w._bdlg.visible)
	b.phase = 3
	b.health = 1
	b._shift_t = 0.0
	b.take_damage(50, Vector2.ZERO)
	ck("banniere coupee a la mort (meme image)", not w._bdlg.visible and w._bdlg_queue.is_empty())
	w._boss_say("X", "ligne apres la mort")
	await _wait(1.2)
	ck("aucune ligne apres la mort", not w._bdlg.visible and w._bdlg_queue.is_empty())
	print("FAILS: ", fails)
	quit()
