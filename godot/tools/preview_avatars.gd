extends SceneTree
## Montage des 7 avatars de preset (0 Ombre + 6 classes) tels qu'affichés dans le cadre, pour
## validation visuelle. Chaque vignette = fond sombre + l'avatar en STRETCH (cover pour l'ombre,
## centré pour les personnages). Sortie dans le dossier passé en argument.
func _initialize() -> void:
	await process_frame
	var GameData = get_root().get_node("GameData")
	var args := OS.get_cmdline_user_args()
	var outdir: String = args[0] if args.size() > 0 else "user://"
	var cell := 128
	var n: int = GameData.AVATAR_COUNT
	var montage := Image.create(cell * n, cell, false, Image.FORMAT_RGBA8)
	montage.fill(Color(0.1, 0.09, 0.13, 1.0))
	for id in n:
		var tex: Texture2D = GameData.avatar_preset_texture(id)
		if tex == null: continue
		var img := tex.get_image()
		if img.is_compressed(): img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		# Recadrage carré simulant le cadre : cover (ombre) remplit, centré (perso) contient.
		var cover: bool = not GameData.avatar_is_character(id)
		var inner := cell - 10
		var src_w := img.get_width(); var src_h := img.get_height()
		var scale: float
		if cover:
			scale = float(inner) / float(mini(src_w, src_h))
		else:
			scale = float(inner) / float(maxi(src_w, src_h))
		var dw := int(src_w * scale); var dh := int(src_h * scale)
		img.resize(maxi(1, dw), maxi(1, dh), Image.INTERPOLATE_LANCZOS)
		var ox := id * cell + int((cell - dw) / 2)
		var oy := int((cell - dh) / 2)
		# Blit avec clip dans la cellule (approx du clip_contents).
		for yy in dh:
			for xx in dw:
				var px := ox + xx; var py := oy + yy
				if px < id * cell + 5 or px >= id * cell + cell - 5 or py < 5 or py >= cell - 5:
					continue
				var c := img.get_pixelv(Vector2i(xx, yy))
				if c.a < 0.02: continue
				montage.set_pixelv(Vector2i(px, py), c)
	montage.save_png(outdir.path_join("avatar_presets_montage.png"))
	print("saved avatar_presets_montage.png  (", n, " presets)")
	quit()
