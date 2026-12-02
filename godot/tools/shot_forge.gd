extends SceneTree
## Capture d'écran du menu forgeron (rendu fenêtré, pas headless). Arg 1 = dossier de sortie.
func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var outdir: String = a[0] if a.size() > 0 else "user://"
	var root := get_root()
	root.size = Vector2i(1280, 720)
	var gd = root.get_node_or_null("GameData")
	gd.meta_gold = 820; gd.meta_shards = 12; gd.forge_tier = 1
	for wt in gd.WEAPON_IDS:
		gd.weapon_mastery[wt] = 0; gd.weapon_rune[wt] = ""
	gd.weapon_mastery[0] = 2; gd.weapon_rune[0] = "keen"
	gd.weapon_mastery[2] = 1
	var hub = load("res://scenes/Hub.tscn").instantiate()
	root.add_child(hub)
	for i in 6: await process_frame
	hub.call("_open_forge")
	for cat in [0, 1, 5]:
		hub.call("_forge_select_cat", cat)
		for i in 12: await process_frame
		await process_frame
		var img := root.get_texture().get_image()
		img.save_png(outdir.path_join("forge_%d.png" % cat))
		print("capturé cat ", cat)
	paused = false
	quit()
