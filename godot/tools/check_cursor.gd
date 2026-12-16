extends SceneTree
## Curseur et visée à la souris (OG puis NEXT), dans le VRAI jeu (non headless).
## Prend la vraie souris une quinzaine de secondes : à lancer quand la machine n'est pas utilisée.
var fails := 0
func ck(l: String, ok: bool) -> void:
	print("  [%s] %s" % ["OK" if ok else "KO", l])
	if not ok: fails += 1
func key(k: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)
## Position du héros à l'écran (hauteur de poitrine en NEXT, comme la visée).
func screen_of(p) -> Vector2:
	var st = get_first_node_in_group("next_stage")
	if get_root().get_node("GameData").next_active and st != null and st._cam != null:
		return st._cam.unproject_position(Vector3(p.global_position.x / 64.0, st.AIM_HEIGHT, p.global_position.y / 64.0)) * (st._container.size / Vector2(st._vp.size))
	return p.get_global_transform_with_canvas().origin

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	gd.dev_run = true
	gd.selected_class = 0
	var m = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(m)
	await create_timer(1.0).timeout
	# Seul outil qui a besoin de la vraie souris : sa fenêtre doit être à l'écran et active. Le bac à sable
	# (GameData.apply_display_mode) met toute fenêtre de script hors écran et sans focus ; sans ce retour,
	# warp_mouse visait hors de l'écran, Windows ramenait le curseur au bord et la visée ne changeait jamais.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, false)
	var scr := DisplayServer.screen_get_position() + (DisplayServer.screen_get_size() - DisplayServer.window_get_size()) / 2
	DisplayServer.window_set_position(scr)
	DisplayServer.window_move_to_foreground()
	await create_timer(0.3).timeout
	get_root().grab_focus()
	ck("menu : curseur visible", Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	gd.start_new_run()
	m._start_dungeon()
	await create_timer(1.5).timeout
	var w = m._current
	ck("combat : curseur caché et confiné (focus %s)" % get_root().has_focus(), Input.mouse_mode == Input.MOUSE_MODE_CONFINED_HIDDEN)
	var p = w._player
	for mode in [gd.RenderMode.OG, gd.RenderMode.NEXT]:
		gd.render_mode = mode
		await create_timer(1.2).timeout
		var hits := []
		for d in [Vector2.UP, Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT]:
			get_root().warp_mouse(screen_of(p) + d * 160.0)
			p._attack_t = 0.0
			await create_timer(0.12).timeout
			key(KEY_J, true)
			await create_timer(0.1).timeout
			hits.append(p._attack_dir.dot(d) > 0.97)
			key(KEY_J, false)
			await create_timer(0.15).timeout
		ck("vraie souris, %s (3D active %s) : 4 directions %s" % [["OG", "NEXT"][mode], gd.next_active, str(hits)], hits == [true, true, true, true])
	await create_timer(1.0).timeout      # fin du dernier coup (plus long en NEXT) : la garde attend
	key(KEY_SHIFT, true)
	await create_timer(0.15).timeout
	ck("Maj : garde levée", p.blocking)
	key(KEY_SHIFT, false)
	w._toggle_inventory()
	await create_timer(0.3).timeout
	ck("inventaire : curseur visible", Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	w._toggle_inventory()
	await create_timer(0.3).timeout
	ck("inventaire fermé : caché", Input.mouse_mode == Input.MOUSE_MODE_CONFINED_HIDDEN)
	key(KEY_ESCAPE, true)
	await create_timer(0.3).timeout
	key(KEY_ESCAPE, false)
	ck("pause : curseur visible", paused and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	paused = false
	m._show_menu()
	await create_timer(0.5).timeout
	ck("retour menu : curseur visible", Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	print("FAILS: ", fails)
	quit()
