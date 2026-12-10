extends SceneTree
## PB9 — « monde vide au lancement » (headless, disque verrouillé par GameData.sandbox).
## Cause corrigée : le bloc des présages s'était glissé entre `if pending_run` et son `else` ->
## avec un présage (40 % des runs), la salle de départ n'était JAMAIS chargée.
## Vérifie : 12 lancements consécutifs (avec/sans présage, retour au menu entre chaque) -> salle
## instanciée, joueur placé, salle peuplée ; reprise de run -> salle SAUVEGARDÉE (pas 0,0) ;
## garde-fou : diagnostic vide quand tout va bien, et carte vide détectée + régénérée.
var _fails := 0
func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	var ok := 0
	for i in 12:
		gd.start_new_run()
		gd.selected_class = i % 4
		if i % 2 == 0:
			gd.run_omen = gd.OMENS[i % gd.OMENS.size()]
			gd.omen_relic_given = false
		else:
			gd.run_omen = {}
		main._start_dungeon()
		for f in 4:
			await process_frame
		var w = main._current
		var good: bool = w != null and w._room != null and is_instance_valid(w._room) and w._room.is_inside_tree() \
			and w._room.get_child_count() > 0 and w._player.is_inside_tree() and w._world_load_problem() == ""
		if good:
			ok += 1
		else:
			print("    lancement %d (présage=%s) : %s" % [i, str(not gd.run_omen.is_empty()), w._world_load_problem() if w else "pas de monde"])
		main._show_menu()
		await process_frame
	_check("12 lancements (6 avec présage) : monde chargé à chaque fois (%d/12)" % ok, ok == 12)
	# Reprise de run avec présage déjà annoncé : on reprend la salle SAUVEGARDÉE.
	gd.start_new_run()
	gd.run_omen = {}
	main._start_dungeon()
	for f in 3:
		await process_frame
	var target := Vector2i.ZERO
	for r in main._current._world:
		if Vector2i(r.gx, r.gy) != Vector2i.ZERO:
			target = Vector2i(r.gx, r.gy)
			break
	var seed: int = gd.run_seed
	main._show_menu()
	await process_frame
	gd.run_omen = gd.OMENS[0]
	gd.omen_relic_given = true
	main._resume_from({"seed": seed, "grid_x": target.x, "grid_y": target.y, "class": 0, "loop": 0,
		"difficulty": gd.difficulty, "visited": ["0,0"], "cleared": ["0,0"]})
	for f in 4:
		await process_frame
	_check("reprise de run (présage actif) -> salle sauvegardée %s (obtenu %s)" % [str(target), str(main._current._grid)],
		main._current._grid == target and target != Vector2i.ZERO)
	# Garde-fou : carte vidée -> détectée et régénérée (jamais de partie dans le vide).
	var w2 = main._current
	w2._world = []
	if w2._room:
		w2._room.free()
		w2._room = null
	_check("carte vide détectée (« %s »)" % w2._world_load_problem(), w2._world_load_problem() != "")
	w2._ensure_world_loaded()
	await process_frame
	_check("garde-fou : monde régénéré et salle rechargée", w2._world_load_problem() == "")
	main._show_menu()
	print("FAILS: %d" % _fails)
	quit()

func _check(label: String, ok: bool) -> void:
	print(("  OK   " if ok else "  FAIL ") + label)
	if not ok:
		_fails += 1
