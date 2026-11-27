extends SceneTree
## Test de la VRAIE PAUSE solo (Priorité 5) : à la pause, le MONDE se fige réellement
## (ennemis/boss/projectiles/joueur arrêtés), tandis que l'orchestrateur/menu (Main = ALWAYS)
## reste actif. Vérifie le process_mode et l'effet réel de paused.
var _main: Node
var _step := 0
var _frames := 0
var _log: Array = []

func _initialize() -> void:
	var ps := load("res://scenes/Main.tscn")
	_main = ps.instantiate()
	get_root().add_child(_main)

func _ok(c: bool, m: String) -> void:
	_log.append(("  [OK]  " if c else "  [FAIL] ") + m)

func _process(_d: float) -> bool:
	_frames += 1
	if _frames < 4:
		return false
	_frames = 0
	match _step:
		0: _main.call("_start_hub", 1)
		1: _main.call("_start_dungeon")
		2:
			var cur = _main.get("_current")
			_ok(cur != null and is_instance_valid(cur), "monde de jeu actif")
			_ok(cur != null and cur.process_mode == Node.PROCESS_MODE_PAUSABLE, "monde en PROCESS_MODE_PAUSABLE")
			# Avant pause : le monde traite.
			_ok(cur != null and cur.can_process(), "avant pause : le monde traite")
		3:
			# PAUSE solo.
			paused = true
			var cur = _main.get("_current")
			_ok(cur != null and not cur.can_process(), "PAUSE : le monde est FIGÉ (can_process=false)")
			_ok(_main.can_process(), "PAUSE : l'orchestrateur/menu reste actif (ALWAYS)")
			# Un ennemi éventuel du monde est aussi figé (hérite PAUSABLE).
			var en := _first_enemy(cur)
			if en != null:
				_ok(not en.can_process(), "PAUSE : un ennemi du monde est figé")
			else:
				_log.append("  [OK]  (aucun ennemi spawné à cet instant — gel du monde déjà vérifié)")
		4:
			# REPRISE.
			paused = false
			var cur = _main.get("_current")
			_ok(cur != null and cur.can_process(), "REPRISE : le monde retraite")
		5:
			_print_and_quit()
			return true
	_step += 1
	return false

func _first_enemy(n) -> Node:
	if n == null: return null
	for e in n.get_tree().get_nodes_in_group("enemies"):
		return e
	return null

func _print_and_quit() -> void:
	print("\n===== TEST PAUSE SOLO =====")
	for l in _log: print(l)
	var fails := 0
	for l in _log:
		if l.contains("[FAIL]"): fails += 1
	print("FAILS: %d" % fails)
	quit()
