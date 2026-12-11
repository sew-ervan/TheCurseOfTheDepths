extends SceneTree
## Parcours de menus avec de VRAIS événements (souris, clavier, manette) : lancement et Retour.
var main
var fails := 0
func ck(n: String, ok: bool) -> void:
	print(("  ok " if ok else "  KO ") + n)
	if not ok: fails += 1
func wait(n := 12) -> void:
	for i in n: await process_frame
func title() -> String:
	if main._ui == null or not is_instance_valid(main._ui): return "<aucun écran> etat=%d" % main._state
	var big := ""; var sz := 0
	for l in main._ui.find_children("*", "Label", true, false):
		if l.get_theme_font_size("font_size") > sz:
			sz = l.get_theme_font_size("font_size"); big = l.text
	return big
func buttons() -> Array:
	var out := []
	if main._ui == null or not is_instance_valid(main._ui): return out
	for b in main._ui.find_children("*", "Button", true, false):
		if b.text != "": out.append(b.text)
	return out
func btn(t: String) -> Button:
	for b in main._ui.find_children("*", "Button", true, false):
		if b.text == t: return b
	return null
func click(t: String) -> void:
	var b := btn(t)
	if b == null:
		print("   bouton absent : ", t, " dans ", buttons()); fails += 1; return
	var p := (b.get_viewport().get_screen_transform() * b.get_global_transform_with_canvas()) * (b.size * 0.5)
	var m := InputEventMouseMotion.new(); m.position = p; m.global_position = p
	Input.parse_input_event(m); await wait(3)
	for down in [true, false]:
		var e := InputEventMouseButton.new(); e.button_index = 1; e.pressed = down; e.position = p; e.global_position = p
		Input.parse_input_event(e); await wait(2)
	await wait()
func key(k: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = down
		Input.parse_input_event(e); await wait(2)
	await wait()
func pad(k: int) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new(); e.button_index = k; e.pressed = down
		Input.parse_input_event(e); await wait(2)
	await wait()
func focus() -> String:
	var f = get_root().gui_get_focus_owner()
	return f.text if f is Button else str(f)
## Écrans de menu encore dans l'arbre sous Main (un de trop = il réapparaît sur la partie).
func ghosts() -> Array:
	var out := []
	for c in main.get_children():
		if c is CanvasLayer and not c.is_queued_for_deletion() and c != main._ui:
			var bs: Array = c.find_children("*", "Button", true, false).filter(func(b): return b.text != "")
			if not bs.is_empty() and c.layer < 40 and c.get_script() == null: out.append(bs[0].text)
	return out
func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	gd.dev_run = true
	gd.tutorial_seen = true
	gd.language = 0
	main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await wait(20)
	print("-- Succès visités avant de jouer (cause du bug)")
	for t in ["Progression", "Succès", "Retour", "Retour", "Jouer", "Nouvelle partie", "Normal"]:
		await click(t)
	ck("campement lancé (état HUB)", main._state == 2)
	ck("aucun menu fantôme sur la partie %s" % str(ghosts()), ghosts().is_empty())
	if not main.get("_nav"):
		quit(); return
	main._current.enter_dungeon.emit(); await wait(20)
	ck("donjon lancé (état PLAYING)", main._state == 3 and main._ui == null)
	print("-- Pause -> Réglages -> Commandes -> Retour x3")
	await key(KEY_ESCAPE)
	ck("pause ouverte", btn("Reprendre") != null)
	main._settings_tab = 2
	await click("Réglages")
	main._nav_goto(main._show_controls); await wait()
	await key(KEY_ESCAPE)
	ck("Échap : commandes -> réglages", main._nav.cur == Callable(main, "_show_settings"))
	await click("Retour")
	ck("Retour : réglages -> pause", btn("Reprendre") != null)
	await click("Succès"); await key(KEY_ESCAPE)
	ck("Succès -> pause, sans fantôme", btn("Reprendre") != null and ghosts().is_empty())
	await click("Menu principal"); await key(KEY_ESCAPE)
	ck("confirmation fermée avant la pause", btn("Reprendre") != null)
	await key(KEY_ESCAPE)
	ck("Échap : partie reprise, pas quittée", main._state == 3 and main._ui == null and not paused)
	main._show_menu(); await wait()
	print("-- écran Amis quitté par Échap")
	for t in ["Progression", "Classement"]: await click(t)
	main._nav_goto(main._show_friends); await wait()
	await key(KEY_ESCAPE)
	ck("Amis -> classement", main._nav.cur == Callable(main, "_show_leaderboard"))
	get_root().get_node("FriendsClient").request_failed.emit("net"); await wait()
	ck("le service ne rouvre plus Amis", main._nav.cur == Callable(main, "_show_leaderboard"))
	main._show_menu(); await wait()
	print("-- lancement en NEXT, défi, coop")
	gd.render_mode = 1
	for t in ["Jouer", "Nouvelle partie", "Facile"]: await click(t)
	ck("NEXT : campement", main._state == 2 and ghosts().is_empty())
	await key(KEY_ESCAPE)
	ck("pause au campement", btn("Reprendre") != null)
	main._show_menu(); await wait()
	gd.render_mode = 0
	for t in ["Jouer", "Run quotidienne", "Classement"]: await click(t)
	await key(KEY_ESCAPE)
	ck("classement -> défi du jour", main._nav.cur == Callable(main, "_start_daily") and gd.daily_mode)
	await key(KEY_ESCAPE)
	ck("défi -> Jouer (mode quotidien annulé)", btn("Nouvelle partie") != null and not gd.daily_mode)
	await click("Multijoueur"); await click("Héberger (LAN)")
	ck("salon ouvert", main._state == 6)
	await key(KEY_ESCAPE)
	ck("salon -> Multijoueur", btn("Rejoindre (IP)") != null and main._state == 0)
	await key(KEY_ESCAPE); await key(KEY_ESCAPE)
	ck("menu principal", btn("Progression") != null)
	await key(KEY_ESCAPE)
	ck("Échap à la racine : rien", btn("Progression") != null)
	print("FAILS: ", fails)
	quit()
