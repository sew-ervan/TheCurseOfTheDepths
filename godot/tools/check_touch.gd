extends SceneTree
## Tactile (headless, téléphones et tablette simulés) : commandes par défaut sans chevauchement ni débordement
## sur plusieurs formats, appuis simultanés, éditeur (déplacer, taille, annuler, réinitialiser, enregistrer,
## relire), mini-carte permanente et cliquable, bouton Retour, écrans qui tiennent tous dans l'écran.
var fails := 0
var gd
var main
var tc
func ok(c: bool, n: String) -> void:
	print(("  OK  " if c else "  KO  ") + n)
	if not c:
		fails += 1
func wait(n := 3) -> void:
	for i in n:
		await process_frame
func finger(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i; e.position = p; e.pressed = down
	tc._input(e)
func slide(i: int, p: Vector2, rel := Vector2.ZERO) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i; e.position = p; e.relative = rel
	tc._input(e)
func screen(w: int, h: int, dpi: float) -> void:
	get_root().size = Vector2i(w, h)
	await wait(2)
	var f: Vector2 = get_root().get_visible_rect().size
	gd.dpi_test = dpi
	gd.safe_area_test = Rect2(f.x * 0.035, 0, f.x * 0.965, f.y * 0.97)
	gd.refit_safe_ui()
	await wait(3)

func _initialize() -> void:
	await process_frame
	gd = get_root().get_node("GameData")
	gd.dev_run = true
	gd.render_mode = 0
	gd.touch_mode = 1
	gd.touch_left_handed = false
	gd.text_scale = 1.2
	gd.touch_layout = {}; gd.touch_sizes = {}; gd.touch_scale = 1.0
	gd.tutorial_seen = true
	get_root().size = Vector2i(1560, 720)
	gd.setup_mobile_ui()
	main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await wait(5)
	tc = main._touch
	# --- écrans de menu : tout ce qui se touche est atteignable, Retour fixe présent
	var back = null
	for c in main.get_children():
		if c.has_method("action_key"):
			back = c
	await screen(1560, 720, 280.0)
	main._show_menu(); await wait()
	ok(not back.visible, "menu principal : pas de bouton Retour")
	for dims in [[2400, 1080, 420.0, "téléphone 20:9"], [1280, 720, 300.0, "petit 16:9"], [2048, 1536, 264.0, "tablette 4:3"]]:
		await screen(dims[0], dims[1], dims[2])
		for page in ["_show_cat_play", "_show_difficulty", "_show_loop_choice", "_show_settings", "_show_achievements", "_show_codex", "_show_credits", "_show_controls", "_show_tutorial", "_show_friends", "_show_leaderboard", "_show_join", "_show_lobby", "_show_transfer"]:
			main._show_menu()
			main._nav_goto(Callable(main, page))
			await wait(4)
			var out := outside(main._ui)
			ok(out.is_empty() and back.visible, "%s %s : rien hors écran %s" % [dims[3], page.substr(6), str(out)])
		main._show_menu()
	# --- historique : Réglages depuis Options -> Retour -> Options -> Retour -> menu
	main._state = main.State.MENU
	main._show_menu()
	main._nav_goto(main._show_cat_options)
	main._nav_goto(main._show_settings)
	await wait()
	back._btn.pressed.emit()
	ok(main._nav.cur == Callable(main, "_show_cat_options"), "Retour : page précédente")
	back._btn.pressed.emit()
	ok(main._nav.cur == Callable(main, "_show_menu"), "Retour : menu principal")
	main.go_back()
	ok(main._nav.cur == Callable(main, "_confirm_quit"), "Retour au menu principal : confirmation de sortie")
	main._nav_back()
	# --- en jeu
	main._dev_launch(false, false)
	await wait(20)
	var w = main._current
	var p = w._player
	p.shield_id = 1; p.bombs = 2; p.active_item = 1
	p.has_ranged = true
	for dims in [[2400, 1080, 420.0, "téléphone 20:9"], [1280, 720, 300.0, "petit 16:9"], [2048, 1536, 264.0, "tablette 4:3"]]:
		await screen(dims[0], dims[1], dims[2])
		for left in [false, true]:
			gd.touch_left_handed = left
			ok(tc.clashes().is_empty(), "%s%s : aucune commande superposée %s" % [dims[3], " gaucher" if left else "", str(tc.clashes().keys())])
		gd.touch_left_handed = false
		var mm = w._minimap
		var seen: Rect2 = mm.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, mm.size)
		var want: Rect2 = tc.control_rect("minimap")
		ok(mm.visible and seen.position.distance_to(want.position) < 2.0 and seen.size.distance_to(want.size) < 2.0, "%s : mini-carte affichée à sa place" % dims[3])
		var bar: Rect2 = w._hud.get_global_transform_with_canvas() * w._hud.boss_bar_rect()
		ok(not bar.intersects(want) and not bar.intersects(tc.control_rect("interact")), "%s : barre de boss dégagée (%s carte %s action %s)" % [dims[3], bar, want, tc.control_rect("interact")])
	gd.show_minimap = false
	await wait()
	ok(w._minimap.visible, "mini-carte : toujours là en tactile")
	gd.show_minimap = true
	await screen(1560, 720, 280.0)
	# --- appuis simultanés : pouce gauche (déplacement), attaque visée, bouclier
	var st := Vector2(250, 520)
	finger(0, st, true); slide(0, st + Vector2(80, 0))
	finger(1, tc._pos("attack"), true); slide(1, tc._pos("attack") + Vector2(0, -60))
	finger(2, tc._pos("block"), true)
	await wait(2)
	ok(Input.is_action_pressed("move_right") and gd.touch_attack and gd.touch_aim.y < -0.5 and Input.is_action_pressed("block"), "déplacement + attaque visée + bouclier en même temps")
	finger(1, Vector2.ZERO, false)
	await wait(2)
	ok(Input.is_action_pressed("move_right") and not gd.touch_attack and Input.is_action_pressed("block"), "lâcher l'attaque ne lâche pas le reste")
	finger(0, st, false); finger(2, Vector2.ZERO, false)
	await wait(2)
	ok(not Input.is_action_pressed("move_right") and not Input.is_action_pressed("block"), "tout relâché")
	# --- mini-carte : toucher -> carte détaillée, jeu en pause ; puis fermeture
	finger(0, tc.control_rect("minimap").get_center(), true); finger(0, Vector2.ZERO, false)
	await wait(4)
	ok(w._map_layer != null and is_instance_valid(w._map_layer) and paused, "toucher la mini-carte ouvre la carte")
	if w._map_layer:
		w._map_layer.get_meta("close_button").pressed.emit()
	await wait()
	ok(not paused and w._map_layer == null, "carte refermée")
	# --- Retour en jeu : pause, puis reprise ; jamais de sortie de partie
	main.go_back(); await wait(4)
	ok(paused and main._ui != null and back.visible and back._btn.text == gd.L("resume"), "Retour en jeu : pause, bouton « Reprendre »")
	# --- éditeur ouvert depuis la pause
	main._open_touch_editor(); await wait(3)
	ok(tc.editing and tc._edit_bar.visible and not back.visible, "éditeur ouvert")
	var a0: Vector2 = tc._pos("attack")
	finger(0, a0, true); slide(0, Vector2(700, 600)); finger(0, Vector2.ZERO, false)
	ok(tc._pos("attack").distance_to(Vector2(700, 600)) < 2.0 and tc._edit_sel == "attack", "commande déplacée et choisie")
	var r0: float = tc._radius("attack")
	tc._edit_resize(0.3)
	ok(is_equal_approx(tc._radius("attack") / r0, 1.3) and is_equal_approx(float(gd.touch_sizes.attack), 1.3), "taille de cette seule commande")
	finger(0, tc._pos("dash"), true); slide(0, tc._pos("attack")); finger(0, Vector2.ZERO, false)
	ok(tc.clashes().has("dash"), "chevauchement signalé")
	finger(0, tc._pos("dash"), true); slide(0, Vector2(99999, 99999)); finger(0, Vector2.ZERO, false)
	ok(get_root().get_visible_rect().encloses(tc.control_rect("dash")), "impossible de sortir une commande de l'écran")
	main.go_back(); await wait(4)
	ok(not tc.editing and main._ui != null and paused, "Retour ferme l'éditeur seulement, la partie reste en pause")
	ok(gd.touch_layout.has("attack"), "disposition gardée")
	var cf := ConfigFile.new()
	cf.set_value("touch", "sizes", gd.touch_sizes)
	ok(is_equal_approx(float(gd._sanitize_touch_sizes(cf.get_value("touch", "sizes")).attack), 1.3) \
		and gd._sanitize_touch_sizes({"x": 99.0, "y": "a", "z": NAN}) == {"x": 1.8}, "tailles relues et bornées")
	main._open_touch_editor(); await wait(2)
	var btns: Array = tc._edit_bar.find_children("*", "Button", true, false)
	btns[5].pressed.emit()
	ok(gd.touch_layout.is_empty() and gd.touch_sizes.is_empty(), "tout réinitialiser")
	btns[6].pressed.emit(); await wait(3)
	ok(gd.touch_layout.has("attack") and not tc.editing, "annuler rend la disposition d'avant")
	main._resume_from_pause(); await wait(2)
	ok(not paused and main._state == main.State.PLAYING, "partie reprise intacte")
	print("FAILS: %d" % fails)
	quit()

## Boutons visibles (hors zone défilante) et zones défilantes qui dépassent de l'écran.
func outside(ui: Node) -> Array:
	var full: Rect2 = get_root().get_visible_rect().grow(2.0)
	var out := []
	for c in ui.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or c.size.x <= 0.0 or not (c is BaseButton or c is ScrollContainer or c is Label):
			continue
		var n: Node = c.get_parent()
		while n != null and n != ui and not (n is ScrollContainer):
			n = n.get_parent()
		if n is ScrollContainer:
			continue
		var r: Rect2 = c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
		if not full.encloses(r):
			out.append("%s « %s »" % [c.get_class(), str(c.get("text")).left(20)])
	return out
