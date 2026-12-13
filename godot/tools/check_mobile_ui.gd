extends SceneTree
## Android — UI adaptée au toucher (headless, téléphone SIMULÉ : encoche à gauche 60 px, barre
## gestuelle en bas 30 px, 420 dpi). Vérifie RÉELLEMENT :
##  - menu principal : toute couche d'interface ramenée dans la zone sûre (chaque bouton y tient) ;
##  - couches d'effet plein écran (filtre daltonien, fondu de salle) : NON réduites ;
##  - HUD en jeu ramené dans la zone sûre ; fondu de salle plein écran ;
##  - boutons ≥ 48 dp de haut ; 30 i/s au menu et en pause, limite réglée en action.
## Aucune écriture disque (GameData.sandbox) ; réglages restaurés.
var _fails := 0
var _hits: Array = []
func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	var old_cb: int = gd.colorblind
	gd.safe_area_test = Rect2(60, 0, 1220, 690)
	gd.dpi_test = 420.0
	gd.setup_mobile_ui()
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	for i in 6:
		await process_frame
	var safe: Rect2 = gd.ui_safe_rect()
	var full: Rect2 = get_root().get_visible_rect()
	_check("zone sûre simulée prise en compte (%s)" % str(safe), safe == Rect2(60, 0, 1220, 690))
	# Menu : chaque bouton visible tient dans la zone sûre (coordonnées ÉCRAN, couche comprise).
	var btns := _visible_buttons(get_root())
	var out := 0
	var small := 0
	var t: float = gd.touch_target_px()
	for b in btns:
		var r: Rect2 = b.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, b.size)
		if not safe.grow(1.0).encloses(r):
			out += 1
		if b.get_parent() is Container and b.size.y + 0.5 < t:
			small += 1
	_check("menu : %d boutons, tous dans la zone sûre (hors : %d)" % [btns.size(), out], btns.size() > 0 and out == 0)
	_check("menu : boutons ≥ 48 dp (%.0f px canvas ; trop petits : %d)" % [t, small], small == 0)
	# Menu LONG (14 entrées) : boutons à 48 dp + liste qui DÉFILE ; la dernière entrée est atteignable.
	var opts := []
	for i in 14:
		var idx := i
		opts.append({"text": "Option %d" % i, "cb": func(): _hits.append(idx)})
	var ml = main._make_screen("Test", opts)
	for i in 4:
		await process_frame
	var scs: Array = ml.find_children("*", "ScrollContainer", true, false)
	var lb: Array = ml.find_children("*", "Button", true, false)
	var tall := true
	for b in lb:
		if b.size.y + 0.5 < t:
			tall = false
	_check("menu long : boutons ≥ 48 dp ET liste défilante", tall and scs.size() == 1)
	if scs.size() == 1:
		var sc_r: Rect2 = scs[0].get_global_transform_with_canvas() * Rect2(Vector2.ZERO, scs[0].size)
		_check("menu long : zone de défilement dans la zone sûre", safe.grow(1.0).encloses(sc_r))
		lb[lb.size() - 1].grab_focus()
		for i in 4:
			await process_frame
		var last: Rect2 = lb[lb.size() - 1].get_global_transform_with_canvas() * Rect2(Vector2.ZERO, lb[lb.size() - 1].size)
		# (vertical seulement : le bouton focalisé « pop » légèrement en largeur, effet voulu du style)
		_check("menu long : dernière entrée amenée à l'écran (focus manette)", last.position.y >= sc_r.position.y - 1.0 and last.end.y <= sc_r.end.y + 1.0)
	# GLISSER AU DOIGT depuis un bouton, JEU EN PAUSE (cas inventaire/forge) : la liste défile et le
	# bouton touché ne se déclenche pas ; un TAP simple déclenche bien son bouton.
	if scs.size() == 1:
		var sc: ScrollContainer = scs[0]
		get_root().get_tree().paused = true
		sc.scroll_vertical = 0
		for i in 2:
			await process_frame
		var b0: Button = lb[1]
		var p0: Vector2 = (b0.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, b0.size)).get_center()
		_hits.clear()
		_mouse(p0, true)
		for s in 8:
			_motion(p0 - Vector2(0, 20.0 * (s + 1)))
			await process_frame
		_mouse(p0 - Vector2(0, 160), false)
		for i in 3:
			await process_frame
		_check("doigt glissé depuis un bouton (en pause) : la liste défile (%d px)" % sc.scroll_vertical, sc.scroll_vertical > 60)
		_check("… et le bouton touché ne se déclenche pas (%s)" % str(_hits), _hits.is_empty() and not b0.disabled)
		# Première entrée entièrement visible après défilement (la liste peut être sur deux colonnes).
		var at := 0
		var view := sc.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, sc.size)
		while at < lb.size() - 1 and not view.encloses(lb[at].get_global_transform_with_canvas() * Rect2(Vector2(6, 0), lb[at].size - Vector2(12, 0))):
			at += 1
		var b1: Button = lb[at]
		var p1: Vector2 = (b1.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, b1.size)).get_center()
		_mouse(p1, true)
		await process_frame
		_mouse(p1, false)
		for i in 2:
			await process_frame
		_check("tap simple : le bouton se déclenche (%s)" % str(_hits), _hits == [at])
		get_root().get_tree().paused = false
	main._show_menu()
	for i in 3:
		await process_frame
	# Filtre daltonien : effet plein écran -> jamais réduit.
	gd.colorblind = 1
	gd.apply_colorblind()
	for i in 3:
		await process_frame
	var cb = gd.get("_cb_layer")
	_check("filtre daltonien : plein écran (non réduit)", cb != null and cb.scale == Vector2.ONE and cb.offset == Vector2.ZERO)
	gd.colorblind = old_cb
	gd.apply_colorblind()
	# Énergie : menu -> 30 i/s.
	await create_timer(0.7).timeout
	_check("menu : 30 i/s (%d)" % Engine.max_fps, Engine.max_fps == 30)
	# En jeu : HUD dans la zone sûre, fondu plein écran, limite réglée.
	main._dev_cfg["world"] = 0
	main._dev_launch(false, false)
	for i in 20:
		await process_frame
	var w = main._current
	var hud_ok := false
	var fade_full := false
	for c in w.get_children():
		if c is CanvasLayer and c.layer == 5:
			hud_ok = c.is_in_group("safe_ui") and c.scale.x < 1.0 and safe.grow(1.0).encloses(Rect2(c.offset, full.size * c.scale.x))
		if c is CanvasLayer and c.get_child_count() > 0 and c.get_child(0) == w._fade:
			fade_full = c.scale == Vector2.ONE and c.offset == Vector2.ZERO
	_check("en jeu : HUD ramené dans la zone sûre", hud_ok)
	_check("en jeu : fondu de salle plein écran", fade_full)
	# Lignes du HUD : objectif sur 2 lignes (défi quotidien) + texte 120 % -> AUCUN chevauchement.
	w._obj_label.text += "\n★ ligne de défi"
	for lab in [w._room_label, w._hp_label, w._obj_label, w._item_label]:
		lab.add_theme_font_size_override("font_size", int(lab.get_theme_font_size("font_size") * 1.2))
	for i in 3:
		await process_frame
	var labs := [w._room_label, w._hp_label, w._obj_label, w._item_label].filter(func(l): return l.visible and l.text != "")
	var overl := 0
	for a in labs.size():
		for b in range(a + 1, labs.size()):
			if labs[a].get_global_rect().grow(-1.0).intersects(labs[b].get_global_rect().grow(-1.0)):
				overl += 1
	# (PB8) PV/ressources/objet sont DESSINÉS par GameHud : seul l'objectif reste en texte ; il doit
	# commencer SOUS le panneau PV (même calque, coordonnées locales).
	var below: bool = w._obj_label.get_global_rect().position.y >= w._hud.get_global_rect().position.y + w._hud.panel_height() - 1.0
	_check("HUD : %d ligne(s) texte, aucun chevauchement, objectif sous le panneau PV (objectif sur 2 lignes, texte 120 %%)" % labs.size(), labs.size() >= 1 and overl == 0 and below)
	await create_timer(0.7).timeout
	var lim: int = gd.FPS_VALUES[clampi(gd.fps_limit_idx, 0, 3)]
	_check("en action : limite réglée (%d attendu, %d)" % [lim, Engine.max_fps], Engine.max_fps == lim)
	get_root().get_tree().paused = true
	await create_timer(0.7, true).timeout
	_check("en pause : 30 i/s (%d)" % Engine.max_fps, Engine.max_fps == 30)
	get_root().get_tree().paused = false
	gd.safe_area_test = Rect2()
	gd.dpi_test = 0.0
	gd.apply_fps()
	print("FAILS: %d" % _fails)
	quit()

func _visible_buttons(n: Node) -> Array:
	var out := []
	for c in n.find_children("*", "BaseButton", true, false):
		if c.is_visible_in_tree() and c.size.x > 0.0:
			out.append(c)
	return out

func _check(label: String, ok: bool) -> void:
	print(("  OK   " if ok else "  FAIL ") + label)
	if not ok:
		_fails += 1

func _mouse(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p
	e.global_position = p
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	get_root().push_input(e, true)

func _motion(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_root().push_input(e, true)
