extends SceneTree
## Captures des écrans (sans --headless) : -- <dossier> <écran> [largeur hauteur] [mobile]
## Écrans : menu, reglages, boucle, pause, jeu, boss, carte, inventaire, boutique, editeur, forge, mort,
## sinon le nom d'une méthode de Main sans son « _show_ » (ex. cat_play, lobby, codex).
## « mobile » simule un téléphone : encoche à gauche, barre de gestes, 420 points par pouce, tactile.
func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var gd = get_root().get_node("GameData")
	gd.dev_run = true
	gd.max_loop = 23
	gd.tutorial_seen = true
	var sz := Vector2i(int(a[2]), int(a[3])) if a.size() > 3 else Vector2i(1280, 720)
	get_root().mode = Window.MODE_WINDOWED
	get_root().size = sz
	await process_frame
	if "mobile" in a:
		gd.touch_mode = 1
		gd.text_scale = 1.2
		gd.apply_og_profile(1)
		gd.render_mode = 0
		gd.dpi_test = 420.0 * sz.y / 1080.0
		var full: Rect2 = get_root().get_visible_rect()
		gd.safe_area_test = Rect2(full.size.x * 0.035, 0, full.size.x * 0.965, full.size.y * 0.97)
		gd.setup_mobile_ui()
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await _wait(5)
	var what := a[1]
	if what in ["pause", "jeu", "boss", "carte", "inventaire", "boutique", "editeur_jeu"]:
		main._dev_cfg["world"] = 2
		main._dev_launch(what == "boss", false)
		await _wait(40)
		var w = main._current
		w._player.shield_id = 1
		w._player.bombs = 3
		w._player.active_item = 1
		w._player.has_ranged = true
		for r in w._world.slice(0, 5):
			r["visited"] = true
		match what:
			"pause": main._toggle_pause()
			"carte": w._toggle_map()
			"inventaire": w._toggle_inventory()
			"boutique": w._open_shop()
			"editeur_jeu":
				main._toggle_pause()
				main._open_touch_editor()
			"boss":
				for b in get_nodes_in_group("bosses"):
					b.set("active", true)
	else:
		match what:
			"menu": pass
			"editeur": main._open_touch_editor()
			"reglages": main._nav_goto(main._show_settings)
			"boucle": main._nav_goto(main._show_loop_choice)
			"hub", "forge":
				main._begin_new_run_at_camp()
				await _wait(30)
				if what == "forge":
					main._current._open_forge()
			"mort":
				gd.loop_count = 2
				main._on_died()
			_: main._nav_goto(Callable(main, "_show_" + what))
	await _wait(45)
	var im := get_root().get_texture().get_image()
	if get_root().use_hdr_2d:
		im.convert(Image.FORMAT_RGBAF)
		for y in im.get_height():
			for x in im.get_width():
				im.set_pixel(x, y, im.get_pixel(x, y).linear_to_srgb())
	im.save_png("%s/ui_%s_%d.png" % [a[0], what, sz.x])
	quit()

func _wait(n: int) -> void:
	for i in n:
		await process_frame
