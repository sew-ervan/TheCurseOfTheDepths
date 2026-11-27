extends SceneTree
## Contrôle P3 : compile Room.gd, génère la herse + le seuil et les enregistre en PNG.
func _initialize() -> void:
	await process_frame
	var GameData = get_root().get_node("GameData")

	# Parse de Room.gd (échoue ici si le script ne compile pas).
	var room_script := load("res://scripts/Room.gd")
	print("Room.gd compilé: ", room_script != null)

	# Herse verticale (porte nord/sud) et horizontale (est/ouest), biome 0 (cavernes).
	_save_bars(GameData.gate_bars_texture(true, 0), "user://prev_gate_v.png")
	_save_bars(GameData.gate_bars_texture(false, 2), "user://prev_gate_h.png")   # biome enfer
	# Seuil franchissable (halo vert dégradé).
	_save_glow(GameData.threshold_glow_texture(true, 0), "user://prev_thresh.png")
	print("done")
	quit()

func _save_bars(tex: Texture2D, path: String) -> void:
	var src := tex.get_image(); src.convert(Image.FORMAT_RGBA8)
	var w := src.get_width(); var h := src.get_height()
	var sc := 3; var pad := 6
	var out := Image.create(w * sc + pad * 2, h * sc + pad * 2, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.12, 0.11, 0.13))   # mur sombre
	for y in h:
		for x in w:
			var p := src.get_pixel(x, y)
			if p.a <= 0.01:
				continue
			for sy in sc:
				for sx in sc:
					out.set_pixel(pad + x * sc + sx, pad + y * sc + sy, Color(p.r, p.g, p.b, 1.0))
	out.save_png(path)

func _save_glow(tex: Texture2D, path: String) -> void:
	var src := tex.get_image(); src.convert(Image.FORMAT_RGBA8)
	var w := src.get_width(); var h := src.get_height()
	var sc := 3; var pad := 6
	var out := Image.create(w * sc + pad * 2, h * sc + pad * 2, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.10, 0.10, 0.12))   # sol sombre
	for y in h:
		for x in w:
			var p := src.get_pixel(x, y)
			var col := Color(p.r * p.a, p.g * p.a, p.b * p.a, 1.0)
			for sy in sc:
				for sx in sc:
					var dx := pad + x * sc + sx; var dy := pad + y * sc + sy
					var bg := out.get_pixel(dx, dy)
					out.set_pixel(dx, dy, Color(minf(bg.r + col.r, 1), minf(bg.g + col.g, 1), minf(bg.b + col.b, 1), 1))
	out.save_png(path)
