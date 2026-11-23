extends SceneTree
## Test d'intégration headless du LANCEMENT des parties.
## Instancie la vraie scène Main et déclenche chaque point d'entrée de lancement,
## puis vérifie qu'un monde jouable (avec joueur) est bien actif.

var _main: Node
var _nm: Node
var _step := 0
var _frames := 0
var _log: Array = []

func _initialize() -> void:
	var ps := load("res://scenes/Main.tscn")
	_main = ps.instantiate()
	get_root().add_child(_main)
	_log.append("Main instancié: %s" % _main)

func _ok(cond: bool, msg: String) -> void:
	_log.append(("  [OK]  " if cond else "  [FAIL] ") + msg)

func _world_alive() -> bool:
	var cur = _main.get("_current")
	if cur == null or not is_instance_valid(cur):
		return false
	# un monde jouable contient un joueur
	for c in cur.get_children():
		if c.is_in_group("player") or c.name.begins_with("Player") or c.get_class() == "CharacterBody2D":
			return true
	# descente récursive légère
	return _find_player(cur, 0)

func _find_player(n: Node, depth: int) -> bool:
	if depth > 3: return false
	for c in n.get_children():
		if c.is_in_group("player"): return true
		if _find_player(c, depth + 1): return true
	return false

func _process(_d: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	_frames = 0
	match _step:
		0:
			_log.append("--- SOLO: _start_hub(MEDIUM) ---")
			_main.call("_start_hub", 1)
		1:
			_ok(_main.get("_current") != null and is_instance_valid(_main.get("_current")), "Hub chargé")
			var hub = _main.get("_current")
			_ok(hub != null and hub.has_signal("enter_dungeon"), "Hub a signal enter_dungeon")
		2:
			_log.append("--- SOLO: _start_dungeon (porte) ---")
			_main.call("_start_dungeon")
		3:
			_ok(_world_alive(), "Monde SOLO jouable (joueur présent)")
		4:
			_log.append("--- DAILY: _start_daily -> _start_dungeon ---")
			_main.call("_start_daily")
		5:
			_main.call("_start_dungeon")
		6:
			_ok(_world_alive(), "Monde DAILY jouable")
		7:
			_log.append("--- RETOUR LOBBY puis relance: _show_menu -> _start_hub -> _start_dungeon ---")
			_main.call("_show_menu")
		8:
			_main.call("_start_hub", 2)
		9:
			_main.call("_start_dungeon")
		10:
			_ok(_world_alive(), "Relance SOLO apres retour menu jouable")
		11:
			_log.append("--- COOP: host + ready + start_game -> _start_coop ---")
			_nm = get_root().get_node_or_null("NetManager")
			_ok(_nm != null, "NetManager autoload present")
			if _nm != null:
				_nm.host_game()
		12:
			if _nm != null:
				_nm.set_class(0)
				_nm.set_ready(true)
				_ok(_nm.all_ready(), "Tous prets (solo host)")
		13:
			_main.call("_start_coop")
		14:
			_ok(_world_alive(), "Monde COOP jouable")
			if _nm != null:
				_nm.leave()
		15:
			_print_and_quit()
			return true
	_step += 1
	return false

func _print_and_quit() -> void:
	print("\n========== RESULTAT TEST LANCEMENT ==========")
	for l in _log:
		print(l)
	var fails := 0
	for l in _log:
		if l.contains("[FAIL]"): fails += 1
	print("---------------------------------------------")
	print("FAILS: %d" % fails)
	print("=============================================")
	quit()
