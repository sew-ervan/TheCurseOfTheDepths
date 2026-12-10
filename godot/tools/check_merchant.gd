extends SceneTree
## PB5 — marchand. A : fermer la boutique (Échap / Start / B) ne doit PAS ouvrir le menu pause.
## B : le marchand est solide (on ne le traverse plus) mais on lui parle toujours par devant.
## Headless, disque verrouillé (GameData.sandbox).
var _fails := 0
func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	gd.start_new_run()
	gd.run_omen = {}
	main._start_dungeon()
	for f in 4:
		await process_frame
	var w = main._current
	var shop_t: int = load("res://scripts/WorldGenerator.gd").RoomType.SHOP
	var g := Vector2i(999, 999)
	for r in w._world:
		if int(r.type) == shop_t:
			g = Vector2i(r.gx, r.gy)
	_check("boutique présente", g != Vector2i(999, 999))
	var s: Vector2 = gd.ROOM_SIZE
	var c := s * 0.5
	w._load_room(g, Vector2(c.x, c.y + 260))
	await physics_frame
	await physics_frame
	# B : on marche vers le haut, droit sur le marchand -> bloqué devant le comptoir.
	var p = w._player
	for i in 90:
		p.velocity = Vector2(0, -400)
		p.move_and_slide()
		await physics_frame
	_check("marchand solide : joueur arrêté devant le comptoir (y=%.0f > centre+60)" % (p.global_position.y - c.y), p.global_position.y > c.y + 60.0)
	_check("interaction marchand possible depuis l'arrêt", str(w._room.interact(p.global_position).get("type", "")) == "merchant")
	# A : ouvre la boutique puis Échap (pause) / B (ui_cancel).
	for kind in ["Échap", "Start", "B"]:
		w._open_shop()
		await process_frame
		for down in [true, false]:
			var ev: InputEvent
			if kind == "Échap":
				var k := InputEventKey.new(); k.keycode = KEY_ESCAPE; k.physical_keycode = KEY_ESCAPE; k.pressed = down; ev = k
			else:
				var j := InputEventJoypadButton.new(); j.button_index = JOY_BUTTON_START if kind == "Start" else JOY_BUTTON_B; j.pressed = down; ev = j
			Input.parse_input_event(ev)
			await process_frame
			await process_frame
		var pause_open: bool = main._ui != null and is_instance_valid(main._ui)
		_check("%s ferme la boutique" % kind, not w._shop_open)
		_check("%s : pas de menu pause derrière" % kind, not pause_open)
		_check("%s : jeu repris (arbre non figé)" % kind, not paused)
		if pause_open:
			main._resume_from_pause()
	# Hub : forgeron solide, interaction toujours possible.
	main._start_hub(int(gd.difficulty))
	for f in 4:
		await process_frame
	var hub = main._current
	var hp = hub._player
	var fpos := Vector2(240, gd.ROOM_SIZE.y * 0.5)
	hp.global_position = fpos + Vector2(0, 200)
	await physics_frame
	for i in 90:
		hp.velocity = Vector2(0, -400)
		hp.move_and_slide()
		await physics_frame
	_check("hub : forgeron solide (arrêté sous le socle, dy=%.0f)" % (hp.global_position.y - fpos.y), hp.global_position.y > fpos.y + 84.0)
	_check("hub : zone du forgeron atteignable depuis l'arrêt", hub._blacksmith_rect.has_point(hp.global_position))
	hp.global_position = fpos + Vector2(0, -20)
	await physics_frame
	_check("hub : zone du forgeron atteignable par-dessus aussi", hub._blacksmith_rect.has_point(hp.global_position))
	main._show_menu()
	await process_frame
	print("FAILS: %d" % _fails)
	quit()

func _check(label: String, cond: bool) -> void:
	print(("  OK   " if cond else "  FAIL ") + label)
	if not cond:
		_fails += 1
