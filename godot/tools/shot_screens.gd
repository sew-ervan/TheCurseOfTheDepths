extends SceneTree
## Captures des écrans de menu (sans --headless) : -- <dossier> <écran> [largeur hauteur] [mobile]
## Écrans : reglages boucle menu pause tactile… (méthode Main._show_<…> sinon).
func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var gd = get_root().get_node("GameData")
	gd.dev_run = true
	if "mobile" in a:
		gd.touch_mode = 1
		gd.text_scale = 1.2
		if gd.get("_mobile_ui_on") != null:
			gd._mobile_ui_on = true
	var sz := Vector2i(int(a[2]), int(a[3])) if a.size() > 3 else Vector2i(1280, 720)
	get_root().mode = Window.MODE_WINDOWED
	get_root().size = sz
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	for i in 5:
		await process_frame
	match a[1]:
		"menu": pass
		"reglages": main._nav_goto(main._show_settings)
		"boucle":
			gd.max_loop = 23
			main._nav_goto(main._show_loop_choice)
		_: main._nav_goto(Callable(main, "_show_" + a[1]))
	for i in 40:
		await process_frame
	var im := get_root().get_texture().get_image()
	im.save_png("%s/ui_%s_%d.png" % [a[0], a[1], sz.x])
	quit()
