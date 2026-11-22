extends SceneTree
## Vérifie que l'animation "attack" nouvellement ajoutée est bien découpée (8 frames carrées)
## pour chaque monstre. Lancer : godot --headless --script res://tools/test_anim.gd

func _initialize() -> void:
	var gd = load("res://autoload/GameData.gd").new()
	var fails := 0
	for set_name in ["goblin", "skeleton", "flying_eye", "mushroom", "sorcerer", "necromancer"]:
		var sf: SpriteFrames = gd.build_char_frames(set_name)
		if sf == null:
			print("FAIL %s : frames null" % set_name); fails += 1; continue
		var has_atk: bool = sf.has_animation("attack")
		var n: int = sf.get_frame_count("attack") if has_atk else 0
		var looped: bool = sf.get_animation_loop("attack") if has_atk else true
		var ok: bool = has_atk and n == 8 and not looped
		if not ok:
			fails += 1
		print("%s %-12s attack=%s frames=%d loop=%s" % ["OK  " if ok else "FAIL", set_name, str(has_atk), n, str(looped)])
	print("--- %d échec(s) ---" % fails)
	quit(fails)
