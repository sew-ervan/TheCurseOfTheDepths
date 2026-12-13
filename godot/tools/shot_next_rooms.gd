extends SceneTree
## Captures du NEXT Mode en jeu (non headless). Aucune écriture disque hors PNG (bac à sable dev).
##   Godot --path . --resolution 1280x720 --script tools/shot_next_rooms.gd -- <dossier> <monde 0-6> <boss|salle|depart|hub> [arme 1-4]
func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var gd = get_root().get_node("GameData")
	gd.dev_run = true
	gd.render_mode = 1
	get_root().mode = Window.MODE_WINDOWED
	get_root().size = Vector2i(1280, 720)
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	var mode: String = a[2]
	if mode == "hub":
		main._start_hub(1)
	else:
		main._dev_cfg["world"] = int(a[1])
		main._dev_cfg["class"] = int(a[1]) % 6
		main._dev_launch(mode == "boss", false)
	for i in 20:
		await process_frame
	var w = main._current
	if mode == "salle":
		for r in w._world:
			if int(r.type) == 0 and not r.get("cleared", false):
				w._load_room(Vector2i(r.gx, r.gy), gd.ROOM_SIZE * 0.5)
				break
	var t0 := Time.get_ticks_msec()
	var n := 0
	while Time.get_ticks_msec() - t0 < (6500 if mode == "boss" else 2500):
		await process_frame
		n += 1
	if a.size() > 3:          # arme trouvée (1-4) : tirs en vol + sélecteur d'armes
		var p = w._player
		for q in [1, 2, 3, 4]:
			p.set_weapon_type(q)
		p.equip_weapon(int(a[3]))
		var e0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - e0 < 1500:
			p._invincible_t = 1.0
			p.shoot(p.global_position + Vector2(300, -60))
			await process_frame
	var stage = null
	for c in main.get_children():
		if c.get_script() != null and str(c.get_script().resource_path).ends_with("NextStage.gd"):
			stage = c
	print("3D active : %s | %d images | appels de dessin %d" % [stage._active, n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	var im := get_root().get_texture().get_image()
	im.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	im.save_png("%s/nx_%s_%s.png" % [a[0], mode, a[1]])
	quit()

func _to_srgb(im: Image) -> void:
	for y in im.get_height():
		for x in im.get_width():
			im.set_pixel(x, y, im.get_pixel(x, y).linear_to_srgb())
