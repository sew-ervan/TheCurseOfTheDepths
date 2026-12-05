extends SceneTree
## Capture chaque boss de combat (forme animée visible) sur fond neutre, pour audit graphique.
## Arg 1 = dossier de sortie. Rendu fenêtré (pas headless).
func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var outdir: String = a[0] if a.size() > 0 else "user://"
	var gd = get_root().get_node_or_null("GameData")
	gd.hd_characters = true
	var root := get_root()
	root.size = Vector2i(640, 640)
	var boss_scene := load("res://scenes/enemies/Boss.tscn")
	for w in range(0, 7):
		# Fond neutre.
		var bg := ColorRect.new()
		bg.color = Color(0.16, 0.15, 0.18)
		bg.size = Vector2(640, 640)
		root.add_child(bg)
		var b = boss_scene.instantiate()
		b.world_idx = w
		b.active = true
		root.add_child(b)    # _ready -> _configure_type (sprite + anim)
		b.global_position = Vector2(320, 360)
		for i in 16: await process_frame
		var img := root.get_texture().get_image()
		img.save_png(outdir.path_join("boss_%d.png" % w))
		print("boss %d (%s) capturé" % [w, b.boss_name])
		b.queue_free()
		bg.queue_free()
		await process_frame
	quit()
