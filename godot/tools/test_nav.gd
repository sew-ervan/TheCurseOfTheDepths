extends SceneTree
## Test de la NAVIGATION à historique (gestionnaire central) : le bouton Retour revient à
## l'écran RÉELLEMENT précédent, « Jouer » ne mène jamais à la Progression, et la chaîne de
## lancement reste intacte. Clics sur les VRAIS boutons de l'UI.
var _main: Node
var _gd: Node
var _fails := 0

func _initialize() -> void:
	await process_frame
	_main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(_main)
	await _f()
	_gd = get_root().get_node("GameData")
	print("=== TEST NAVIGATION (historique / Retour) ===")

	# --- 1. « Jouer » mène au sous-panneau JOUER, PAS à la Progression -------------------
	_press("play")
	_check("Jouer -> panneau Jouer (Nouvelle partie présente)", _has("new_game"))
	_check("Jouer -> PAS la Progression (ni Codex ni Classement)", not _has("codex") and not _has("leaderboard"))
	_check("historique: 1 niveau empilé", _stack() == 1)
	# Retour -> menu principal.
	_press("back")
	_check("Retour -> menu principal (Jouer + Progression)", _has("play") and _has("cat_progress"))
	_check("historique vidé à la racine", _stack() == 0)
	# Pas de doublon : rouvrir Jouer puis Retour garde la pile saine.
	_press("play"); _press("back")
	_check("pas de doublon après aller-retour", _stack() == 0 and _has("play"))

	# --- 2. Historique profond : Options -> Réglages -> Retour -> Options -> Retour -> Menu
	_press("cat_options")
	_check("Options -> Réglages présent", _has("settings"))
	_press("settings")
	_check("Réglages ouverts (2 niveaux empilés)", _stack() == 2)
	_back_any()                      # ferme Réglages
	_check("Retour depuis Réglages -> Options (pas le menu principal)", _has("settings") and _has("credits"))
	_check("historique: 1 niveau", _stack() == 1)
	_press("back")
	_check("Retour depuis Options -> menu principal", _has("play") and _stack() == 0)

	# --- 3. Progression -> Codex -> Retour -> Progression -> Retour -> Menu --------------
	_press("cat_progress")
	_check("Progression -> Codex présent", _has("codex"))
	_press("codex")
	_check("Codex ouvert (2 niveaux)", _stack() == 2)
	_back_any()
	_check("Retour depuis Codex -> Progression", _has("codex") and _has("leaderboard"))
	_press("back")
	_check("Retour depuis Progression -> menu principal", _has("play") and _stack() == 0)

	# --- 4. Multijoueur : Jouer -> Multijoueur -> Retour -> Jouer ------------------------
	_press("play"); _press("multiplayer")
	_check("Multijoueur ouvert (Héberger/Rejoindre)", _has("host") or _has("join"))
	_press("back")
	_check("Retour depuis Multijoueur -> Jouer (pas menu principal)", _has("new_game"))
	_press("back")
	_check("Retour -> menu principal", _has("play") and _stack() == 0)

	# --- 5. Échap = Retour dans les menus ----------------------------------------------
	_press("cat_options")
	_esc()
	_check("Échap depuis Options -> menu principal", _has("play") and _stack() == 0)

	# --- 6. Chaîne de lancement SOLO intacte -------------------------------------------
	_press("play"); _press("new_game")
	_check("Nouvelle partie -> écran Difficulté (state=DIFFICULTY)", _state() == 1)
	_press("normal")
	_check("Difficulté Normal -> HUB (state=HUB, pas Progression)", _state() == 2)
	_check("joueur présent dans le HUB", _world_alive())

	# --- 7. En jeu : Pause -> Réglages -> Retour revient à la PAUSE (return_cb), pas au menu --
	var hub = _main.get("_current")
	if hub != null and hub.has_signal("enter_dungeon"):
		hub.emit_signal("enter_dungeon")
	await _f()
	_check("en donjon (state=PLAYING)", _state() == 3)
	_main.call("_toggle_pause")
	await _f()
	_check("pause ouverte (Reprendre présent)", _has("resume"))
	_press("settings")
	await _f()
	_check("Réglages ouverts depuis la pause", _has("close") or _has("back"))
	_back_any()
	await _f()
	_check("Retour depuis Réglages -> menu PAUSE (pas menu principal)", _has("resume"))
	_check("toujours en jeu (state=PLAYING)", _state() == 3)

	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	_main.queue_free()
	quit()

# -- helpers --------------------------------------------------------------------------------
func _f() -> void:
	await process_frame
	await process_frame

func _ui() -> Node:
	var u = _main.get("_ui")
	return u if (u != null and is_instance_valid(u)) else null

func _stack() -> int:
	var s = _main.get("_nav_stack")
	return s.size() if s != null else -1

func _state() -> int:
	return _main.get("_state")

func _find(n: Node, txt: String) -> Button:
	if n == null: return null
	for c in n.get_children():
		if c is Button and (c as Button).text == txt:
			return c
		var r := _find(c, txt)
		if r != null: return r
	return null

func _has(key: String) -> bool:
	return _find(_ui(), _gd.L(key)) != null

func _press(key: String) -> void:
	var b := _find(_ui(), _gd.L(key))
	if b == null:
		print("  [FAIL] bouton introuvable: %s (%s)" % [key, _gd.L(key)]); _fails += 1; return
	b.emit_signal("pressed")

## Retour via le bouton Retour OU le bouton Fermer des panneaux (texte variable).
func _back_any() -> void:
	var b := _find(_ui(), _gd.L("back"))
	if b == null: b = _find(_ui(), _gd.L("close"))
	if b == null:
		print("  [FAIL] bouton Retour/Fermer introuvable"); _fails += 1; return
	b.emit_signal("pressed")

## Simule Échap (ui_cancel) en invoquant directement le handler de Main (routage headless
## de l'input non garanti) : teste exactement la logique de _unhandled_input.
func _esc() -> void:
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	_main.call("_unhandled_input", ev)

func _world_alive() -> bool:
	var cur = _main.get("_current")
	if cur == null or not is_instance_valid(cur): return false
	return _find_player(cur, 0)

func _find_player(n: Node, d: int) -> bool:
	if d > 4: return false
	for c in n.get_children():
		if c.is_in_group("players") or String(c.name).begins_with("Player"): return true
		if _find_player(c, d + 1): return true
	return false

func _check(label: String, ok: bool) -> void:
	print(("  [OK]  " if ok else "  [FAIL] ") + label)
	if not ok: _fails += 1
