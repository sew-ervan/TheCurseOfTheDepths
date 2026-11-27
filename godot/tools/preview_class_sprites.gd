extends SceneTree
## Preuve visuelle : pour chaque classe, 3 frames (idle[0], walk[milieu], attack[milieu]) de son
## pack dessiné dédié, recadrées. Montre que les 6 classes sont DISTINCTES et ANIMÉES (déjà en
## place, pas de fallback). Sortie = argument 1.
func _initialize() -> void:
	await process_frame
	var GameData = get_root().get_node("GameData")
	var args := OS.get_cmdline_user_args()
	var outdir: String = args[0] if args.size() > 0 else "user://"
	var classes := [0, 1, 2, 3, 4, 5]   # Guerrier, Assassin, Mage, Berserker, Rôdeur, Paladin
	var anims := ["idle", "walk", "attack"]
	var cell := 140
	var W := cell * anims.size()
	var H := cell * classes.size()
	var out := Image.create(W, H, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.12, 0.11, 0.15, 1.0))
	for ci in classes.size():
		var cls: int = classes[ci]
		var set_name: String = GameData.class_char_set(cls)
		var sf: SpriteFrames = GameData.build_char_frames(set_name)
		if sf == null: continue
		for ai in anims.size():
			var an: String = anims[ai]
			if not sf.has_animation(an): continue
			var fc := sf.get_frame_count(an)
			if fc <= 0: continue
			var fi: int = 0 if an == "idle" else int(fc / 2)
			var tex := sf.get_frame_texture(an, fi)
			if tex == null: continue
			var im := tex.get_image()
			if im.is_compressed(): im.decompress()
			im.convert(Image.FORMAT_RGBA8)
			im = GameData._avatar_crop_content(im)
			var inner := cell - 16
			var sc: float = float(inner) / float(maxi(im.get_width(), im.get_height()))
			var dw := maxi(1, int(im.get_width() * sc)); var dh := maxi(1, int(im.get_height() * sc))
			im.resize(dw, dh, Image.INTERPOLATE_LANCZOS)
			var ox := ai * cell + int((cell - dw) / 2)
			var oy := ci * cell + int((cell - dh) / 2)
			out.blit_rect(im, Rect2i(0, 0, dw, dh), Vector2i(ox, oy))
		print("classe %d -> pack '%s'" % [cls, set_name])
	out.save_png(outdir.path_join("class_sprites_montage.png"))
	print("écrit class_sprites_montage.png")
	quit()
