extends SceneTree

func _initialize() -> void:
	var gd := root.get_node_or_null("/root/GameData")
	if gd == null:
		# autoloads pas montés en --script ; on charge directement.
		gd = load("res://autoload/GameData.gd").new()
	gd.dynamic_lights = true

	print("=== NORMAL MAPS ===")
	for p in ["res://assets/textures/player_knight.png", "res://assets/textures/chaser.png"]:
		var t = gd.normal_mapped_texture(p)
		var kind := "CanvasTexture(diffus+normale)" if t is CanvasTexture else "diffus seul"
		print("  ", p.get_file(), " -> ", kind)

	print("=== ANIMATIONS (pack dessiné) ===")
	for s in ["soldier", "orc"]:
		var sf = gd.build_char_frames(s)
		if sf == null:
			print("  ", s, " : ABSENT"); continue
		var line := "  %s :" % s
		for a in sf.get_animation_names():
			line += " %s(%d)" % [a, sf.get_frame_count(a)]
		print(line)
	print("--- validate ok ---")
	quit(0)
