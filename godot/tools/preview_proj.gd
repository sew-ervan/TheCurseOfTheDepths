extends SceneTree
## Aperçu : compose les textures de projectiles sur fond sombre (x6) pour contrôle visuel.
func _initialize() -> void:
	await process_frame
	var GameData = get_root().get_node("GameData")
	var mote: Texture2D = GameData.magic_mote_texture()
	var bolt: Texture2D = GameData.enemy_bolt_texture()
	var arrow: Texture2D = GameData.arrow_texture()
	_save(mote, Color(0.6, 0.78, 1.0), "user://prev_mote.png")        # orbe arcanique (bleu)
	_save(mote, Color(1.0, 0.72, 0.28), "user://prev_mote_crit.png")  # orbe critique (doré)
	_save(bolt, Color(1.0, 0.42, 0.34), "user://prev_bolt.png")       # mote ennemie (rouge)
	_save(arrow, Color.WHITE, "user://prev_arrow.png")                # flèche
	print("done")
	quit()

func _save(tex: Texture2D, tint: Color, path: String) -> void:
	var src := tex.get_image()
	src.convert(Image.FORMAT_RGBA8)
	var w := src.get_width()
	var h := src.get_height()
	var scale := 6
	var pad := 8
	var out := Image.create(w * scale + pad * 2, h * scale + pad * 2, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.08, 0.08, 0.11))   # fond donjon sombre
	for y in h:
		for x in w:
			var p := src.get_pixel(x, y)
			# Blend additif (comme en jeu) : couleur teintée * alpha ajoutée au fond.
			var col := Color(tint.r * p.a, tint.g * p.a, tint.b * p.a, 1.0)
			for sy in scale:
				for sx in scale:
					var dx := pad + x * scale + sx
					var dy := pad + y * scale + sy
					var bg := out.get_pixel(dx, dy)
					out.set_pixel(dx, dy, Color(
						minf(bg.r + col.r, 1.0), minf(bg.g + col.g, 1.0), minf(bg.b + col.b, 1.0), 1.0))
	out.save_png(path)
