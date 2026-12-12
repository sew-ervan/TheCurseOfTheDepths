extends SceneTree
## Découpe de l'animation « attack » des monstres : 8 images distinctes, entières dans la planche,
## jouées une seule fois.
## Lancer : godot --headless --path . --script res://tools/test_anim.gd  -> « FAILS: 0 »

var fails := 0

func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL " + what)

func _initialize() -> void:
	await process_frame
	var gd = load("res://autoload/GameData.gd").new()
	for set_name in ["goblin", "skeleton", "flying_eye", "mushroom", "sorcerer", "necromancer"]:
		var sf: SpriteFrames = gd.build_char_frames(set_name)
		if sf == null or not sf.has_animation("attack"):
			_check(false, "%s : animation attack absente" % set_name)
			continue
		var n: int = sf.get_frame_count("attack")
		_check(n == 8, "%s : %d images au lieu de 8" % [set_name, n])
		_check(not sf.get_animation_loop("attack"), "%s : attack tourne en boucle" % set_name)
		_check(sf.get_animation_speed("attack") > 0.0, "%s : vitesse nulle" % set_name)
		var regions := {}
		for i in range(n):
			var at := sf.get_frame_texture("attack", i) as AtlasTexture
			if at == null or at.atlas == null:
				_check(false, "%s : image %d sans planche" % [set_name, i])
				continue
			regions[at.region] = true
			_check(at.region.has_area() and Rect2(Vector2.ZERO, at.atlas.get_size()).encloses(at.region),
				"%s : image %d hors de la planche (%s)" % [set_name, i, str(at.region)])
		_check(regions.size() == n, "%s : images répétées" % set_name)
		print("[%s] attack : %d images" % [set_name, n])
	gd.free()
	print("FAILS: %d" % fails)
	quit(fails)
