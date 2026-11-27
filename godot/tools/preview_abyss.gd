extends SceneTree
## Aperçu : la forme d'ombre du boss du 7e monde, sur fond donjon sombre.
func _initialize() -> void:
	await process_frame
	var GameData = get_root().get_node("GameData")
	var tex: Texture2D = GameData.abyss_boss_texture()
	print("abyss tex: ", tex, " size=", tex.get_size() if tex else "null")
	var src := tex.get_image(); src.convert(Image.FORMAT_RGBA8)
	var w := src.get_width(); var h := src.get_height()
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.07, 0.06, 0.10))
	for y in h:
		for x in w:
			var p := src.get_pixel(x, y)
			if p.a <= 0.02:
				continue
			var bg := out.get_pixel(x, y)
			out.set_pixel(x, y, Color(
				p.r * p.a + bg.r * (1.0 - p.a),
				p.g * p.a + bg.g * (1.0 - p.a),
				p.b * p.a + bg.b * (1.0 - p.a), 1.0))
	out.save_png("user://prev_abyss.png")
	print("done")
	quit()
