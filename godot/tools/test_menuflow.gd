extends SceneTree
## Test d'intégration headless du LANCEMENT via les VRAIS boutons de l'UI.
## Contrairement à test_launch.gd (qui appelle _start_hub/_start_dungeon directement),
## ce test ÉMET les signaux `pressed` des boutons réels du menu, pour détecter un
## câblage de bouton cassé, un écran qui ne change pas d'état, ou une porte qui ne mène
## nulle part. Reproduit « le jeu reste bloqué dans le menu ».

var _main: Node
var _step := 0
var _frames := 0
var _log: Array = []

func _initialize() -> void:
	var ps := load("res://scenes/Main.tscn")
	_main = ps.instantiate()
	get_root().add_child(_main)

func _ok(cond: bool, msg: String) -> void:
	_log.append(("  [OK]  " if cond else "  [FAIL] ") + msg)

## Trouve récursivement le premier Button dont le texte == `txt` dans le noeud `n`.
func _find_button(n: Node, txt: String) -> Button:
	for c in n.get_children():
		if c is Button and (c as Button).text == txt:
			return c
		var r := _find_button(c, txt)
		if r != null:
			return r
	return null

func _press(txt: String) -> bool:
	var ui = _main.get("_ui")
	if ui == null or not is_instance_valid(ui):
		return false
	var b := _find_button(ui, txt)
	if b == null:
		return false
	b.emit_signal("pressed")       # déclenche le vrai callback connecté (opt.cb)
	return true

func _state() -> int:
	return _main.get("_state")

func _world_alive() -> bool:
	var cur = _main.get("_current")
	if cur == null or not is_instance_valid(cur):
		return false
	return _find_player(cur, 0)

func _find_player(n: Node, depth: int) -> bool:
	if depth > 4: return false
	for c in n.get_children():
		if c.is_in_group("players") or String(c.name).begins_with("Player"): return true
		if _find_player(c, depth + 1): return true
	return false

func _process(_d: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	_frames = 0
	var gd = get_root().get_node("GameData")
	match _step:
		0:
			_ok(_state() == 0, "État initial = MENU")
			_ok(_main.get("_ui") != null, "Écran de menu présent")
		1:
			_log.append("--- Clic sur « %s » (catégorie) ---" % gd.L("play"))
			_ok(_press(gd.L("play")), "Catégorie JOUER trouvée + pressée")
		2:
			_ok(_state() == 0, "Catégorie JOUER : reste au MENU (sous-panneau)")
			_log.append("--- Clic sur « %s » (sous-panneau) ---" % gd.L("new_game"))
			_ok(_press(gd.L("new_game")), "Bouton NOUVELLE PARTIE trouvé + pressé")
		3:
			_ok(_state() == 1, "Clic NOUVELLE PARTIE -> écran DIFFICULTÉ (state=DIFFICULTY)")
			_log.append("--- Clic sur « %s » (difficulté) ---" % gd.L("normal"))
			_ok(_press(gd.L("normal")), "Bouton NORMAL trouvé + pressé")
		4:
			_ok(_state() == 2, "Clic NORMAL -> HUB (state=HUB)")
			_ok(_world_alive(), "Joueur présent dans le HUB (contrôlable)")
		5:
			_log.append("--- Franchissement de la porte (signal enter_dungeon) ---")
			var hub = _main.get("_current")
			_ok(hub != null and hub.has_signal("enter_dungeon"), "HUB a le signal enter_dungeon")
			if hub != null and hub.has_signal("enter_dungeon"):
				hub.emit_signal("enter_dungeon")
		6:
			_ok(_state() == 3, "enter_dungeon -> PLAYING (state=PLAYING)")
			_ok(_world_alive(), "Monde de jeu jouable (joueur présent)")
		7:
			_log.append("--- Retour menu puis relance complète ---")
			_main.call("_show_menu")
		8:
			_ok(_press(gd.L("play")), "Relance : catégorie JOUER pressée")
		9:
			_ok(_press(gd.L("new_game")), "Relance : NOUVELLE PARTIE pressée")
		10:
			_ok(_press(gd.L("easy")), "Relance : FACILE pressé")
		11:
			var hub = _main.get("_current")
			if hub != null and hub.has_signal("enter_dungeon"):
				hub.emit_signal("enter_dungeon")
		12:
			_ok(_world_alive(), "Relance : monde jouable")
		13:
			# Navigation des autres catégories : Progression et Options s'ouvrent, Retour revient.
			_main.call("_show_menu")
		14:
			_ok(_press(gd.L("cat_progress")), "Catégorie PROGRESSION pressée")
			_ok(_find_button(_main.get("_ui"), gd.L("codex")) != null, "Panneau Progression contient Codex")
		15:
			_ok(_press(gd.L("back")), "Retour depuis Progression")
			_ok(_state() == 0, "Retour -> MENU")
		16:
			_ok(_press(gd.L("cat_options")), "Catégorie OPTIONS pressée")
			_ok(_find_button(_main.get("_ui"), gd.L("settings")) != null, "Panneau Options contient Réglages")
		17:
			_print_and_quit()
			return true
	_step += 1
	return false

func _print_and_quit() -> void:
	print("\n========== TEST FLUX MENU -> JEU (clics réels) ==========")
	for l in _log:
		print(l)
	var fails := 0
	for l in _log:
		if l.contains("[FAIL]"): fails += 1
	print("---------------------------------------------")
	print("FAILS: %d" % fails)
	print("=============================================")
	quit()
