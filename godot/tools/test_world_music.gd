extends SceneTree
## Vérifie que CHAQUE monde (0..6) a une piste d'ambiance DISTINCTE, existante et chargeable,
## et que play_music la charge réellement (pas de repli sur music_world pour 3..6).
var _fails := 0

func _initialize() -> void:
	await process_frame
	var GameData = get_root().get_node("GameData")
	print("=== TEST musiques par monde ===")
	var seen := {}
	var fallback := "res://assets/sounds/music_world.ogg"
	for w in GameData.WORLD_COUNT:
		var p: String = GameData.biome_music(w)
		var distinct: bool = p != fallback
		var exists: bool = ResourceLoader.exists(p)
		_check("monde %d : piste dédiée (pas de repli)" % w, distinct)
		_check("monde %d : fichier existe (%s)" % [w, p.get_file()], exists)
		if seen.has(p):
			_check("monde %d : piste UNIQUE (pas partagée avec monde %d)" % [w, seen[p]], false)
		seen[p] = w
		# Chargement réel + application via play_music.
		if exists:
			GameData.play_music(p, fallback, true)
			_check("monde %d : play_music a chargé la piste" % w, GameData._current_music == p)

	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()

func _check(label: String, ok: bool) -> void:
	print(("  [OK]  " if ok else "  [FAIL] ") + label)
	if not ok: _fails += 1
