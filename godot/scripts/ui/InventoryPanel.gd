extends Control
## INVENTAIRE : grille défilante par catégories + fiche de l'objet choisi. Plein écran quelle que
## soit la résolution (la fiche passe sous la grille sur un écran étroit). Souris, clavier, manette
## (croix / stick pour se déplacer, gâchettes hautes ou Page Haut/Bas pour changer d'onglet) et tactile.

const ItemIcon := preload("res://scripts/ui/ItemIcon.gd")
const ARS := preload("res://scripts/Arsenal.gd")
const TABS := ["all", "weapon", "shield", "relic", "item"]
const GOLD := Color(0.95, 0.86, 0.55)

var player: Node
var on_close: Callable
var close_button: Button
var tab := "all"
var cards: Array = []            # [{b: Button, e: Dictionary}]
var sel := {}
var _sel_ms := 0
var _tabs := {}
var _body: BoxContainer
var _scroll: ScrollContainer
var _grid: GridContainer
var _detail: VBoxContainer
var _detail_box: PanelContainer
var _stats: HFlowContainer
var _empty: Label

static func create(p: Node, cb: Callable) -> Control:
	var i = load("res://scripts/ui/InventoryPanel.gd").new()
	i.player = p
	i.on_close = cb
	i._build()
	return i

func _t(fr: String, en: String) -> String:
	return en if GameData.language == GameData.Language.EN else fr

func _label(txt: String, size_px: int, col: Color, wrap := false) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", GameData.fs(size_px))
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _build() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, GameData.fs(22))
	add_child(m)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.09, 0.14, 0.98)
	sb.border_color = Color(0.82, 0.66, 0.32)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(GameData.fs(16))
	panel.add_theme_stylebox_override("panel", sb)
	m.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", GameData.fs(8))
	panel.add_child(v)
	# --- en-tête : titre, classe, fermer
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", GameData.fs(14))
	v.add_child(head)
	head.add_child(_label(GameData.L("inventory_title"), 30, GOLD))
	var ranged: bool = bool(player.get("has_ranged"))
	var cl := _label("%s  ·  %s" % [GameData.class_display(player.player_class), GameData.L("inv_ranged") if ranged else GameData.L("inv_melee")], 18, Color(0.75, 0.8, 0.95))
	cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cl.clip_text = true
	head.add_child(cl)
	close_button = Button.new()
	close_button.text = GameData.L("close")
	close_button.custom_minimum_size = Vector2(GameData.fs(150), GameData.fs(40))
	close_button.add_theme_font_size_override("font_size", GameData.fs(18))
	UI.style_button(close_button)
	close_button.pressed.connect(on_close)
	var sc := Shortcut.new()
	var e1 := InputEventAction.new()
	e1.action = "inventory"
	var e2 := InputEventAction.new()
	e2.action = "pause"
	sc.events = [e1, e2]
	close_button.shortcut = sc
	close_button.shortcut_in_tooltip = false
	head.add_child(close_button)
	# --- statistiques (passent à la ligne si l'écran est étroit)
	_stats = HFlowContainer.new()
	_stats.add_theme_constant_override("h_separation", GameData.fs(20))
	v.add_child(_stats)
	# --- onglets
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", GameData.fs(6))
	v.add_child(tabs)
	var grp := ButtonGroup.new()
	for id in TABS:
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = grp
		b.add_theme_font_size_override("font_size", GameData.fs(17))
		UI.style_button(b)
		b.pressed.connect(show_tab.bind(id))
		tabs.add_child(b)
		_tabs[id] = b
	# --- corps : grille défilante + fiche
	_body = BoxContainer.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", GameData.fs(12))
	v.add_child(_body)
	_scroll = ScrollContainer.new()
	_scroll.follow_focus = true                      # la sélection reste toujours visible
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_stretch_ratio = 1.7
	_body.add_child(_scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(inner)
	_grid = GridContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", GameData.fs(8))
	_grid.add_theme_constant_override("v_separation", GameData.fs(8))
	inner.add_child(_grid)
	_empty = _label(_t("Rien dans cette catégorie pour l'instant.", "Nothing in this category yet."), 18, Color(0.65, 0.65, 0.72), true)
	inner.add_child(_empty)
	_detail_box = PanelContainer.new()
	var db := StyleBoxFlat.new()
	db.bg_color = Color(0.06, 0.06, 0.1, 0.95)
	db.border_color = Color(0.35, 0.32, 0.4)
	db.set_border_width_all(1)
	db.set_corner_radius_all(8)
	db.set_content_margin_all(GameData.fs(12))
	_detail_box.add_theme_stylebox_override("panel", db)
	_detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(_detail_box)
	var ds := ScrollContainer.new()
	ds.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ds.follow_focus = true
	_detail_box.add_child(ds)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", GameData.fs(8))
	ds.add_child(_detail)
	var hint := _label(_t("Flèches / stick : choisir   ·   Entrée / A : équiper   ·   LB / RB ou Page : catégorie", "Arrows / stick: select   ·   Enter / A: equip   ·   LB / RB or Page: category"), 14, Color(0.6, 0.6, 0.7))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.clip_text = true
	hint.visible = not GameData.touch_controls_enabled()
	v.add_child(hint)
	resized.connect(_layout)
	show_tab("all")

func _ready() -> void:
	_layout()
	_focus_first.call_deferred()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)

func _layout() -> void:
	var narrow := size.x < GameData.fs(880)
	_body.vertical = narrow
	var w := size.x - GameData.fs(80)
	if not narrow:
		w *= 1.7 / 2.7
	_grid.columns = maxi(1, int(w / (GameData.fs(224) + GameData.fs(8))))

func _input(ev: InputEvent) -> void:
	var step := 0
	if ev is InputEventJoypadButton and ev.pressed:
		if ev.button_index == JOY_BUTTON_LEFT_SHOULDER: step = -1
		elif ev.button_index == JOY_BUTTON_RIGHT_SHOULDER: step = 1
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_PAGEUP: step = -1
		elif ev.keycode == KEY_PAGEDOWN: step = 1
	if step != 0:
		show_tab(TABS[posmod(TABS.find(tab) + step, TABS.size())])
		GameData.play_ui()
		get_viewport().set_input_as_handled()

## Tout ce que porte le joueur : [{kind, id, name, desc, rar, count, equipped, can}].
func entries() -> Array:
	var out := []
	for w in player.weapon_list():
		var wn: String = GameData.weapon_label(w)
		out.append({"kind": "weapon", "id": w, "name": wn, "desc": GameData.weapon_desc(w), "rar": ARS.rarity(w), "count": 1,
			"equipped": w == player.weapon_type, "can": true})
	for s in player.shields:
		out.append({"kind": "shield", "id": s, "name": GameData.shield_name(s), "desc": GameData.shield_desc(s), "rar": ARS.rarity(s, true), "count": 1,
			"equipped": s == player.shield_id, "can": true})
	var seen := {}
	for r in player.relics:
		if not seen.has(r):
			seen[r] = {"kind": "relic", "id": r, "name": GameData.relic_name(r), "desc": _t("Relique passive, toujours active. Les doublons s'additionnent (dans la limite des plafonds).",
				"Passive relic, always active. Duplicates add up (within the caps)."), "rar": 2, "count": 0, "equipped": false, "can": false}
			out.append(seen[r])
		seen[r].count += 1
	if int(player.active_item) != 0:
		var ready: bool = player.active_item_ready()
		out.append({"kind": "item", "id": player.active_item, "name": GameData.item_name(player.active_item), "rar": 1, "count": 1, "equipped": true, "can": false,
			"desc": "%s\n%s" % [GameData.item_desc(player.active_item), GameData.L("inv_ready") if ready else "%s : %d s" % [GameData.L("inv_cooldown"), player.active_item_cooldown()]]})
	for q in [["bombs", "bombs_short", int(player.bombs), _t("Brise les caisses et les murs fissurés.", "Breaks crates and cracked walls.")],
			["keys", "keys_short", int(player.keys), _t("Ouvre les coffres verrouillés.", "Opens locked chests.")]]:
		if q[2] > 0:
			out.append({"kind": q[0], "id": 0, "name": GameData.L(q[1]), "desc": q[3], "rar": 0, "count": q[2], "equipped": false, "can": false})
	return out

func _in_tab(e: Dictionary, t: String) -> bool:
	return t == "all" or e.kind == t or (t == "item" and e.kind in ["bombs", "keys"])

func show_tab(t: String) -> void:
	tab = t
	var all := entries()
	var names := {"all": _t("Tout", "All"), "weapon": _t("Armes", "Weapons"), "shield": _t("Boucliers", "Shields"), "relic": GameData.L("inv_relics"), "item": _t("Objets", "Items")}
	for id in TABS:
		_tabs[id].text = "%s (%d)" % [names[id], all.filter(func(e): return _in_tab(e, id)).size()]
		_tabs[id].set_pressed_no_signal(id == t)
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	cards.clear()
	for e in all:
		if _in_tab(e, t):
			_add_card(e)
	_empty.visible = cards.is_empty()
	_scroll.scroll_vertical = 0
	_fill_stats()
	if cards.is_empty():
		_select({})
		if is_inside_tree():
			_tabs[t].grab_focus()
		return
	_select(cards[0].e)
	if is_inside_tree():
		_focus_first.call_deferred()

## Après la mise en page : première carte choisie, liste tout en haut.
func _focus_first() -> void:
	await get_tree().process_frame
	if cards.is_empty() or not is_inside_tree():
		return
	cards[0].b.grab_focus()
	await get_tree().process_frame
	if is_inside_tree():
		_scroll.scroll_vertical = 0

func first_focus() -> Button:
	return cards[0].b if not cards.is_empty() else close_button

func _add_card(e: Dictionary) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(GameData.fs(224), GameData.fs(64))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rc := GameData.rarity_color(e.rar)
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		var on: bool = st != "normal"
		sb.bg_color = Color(0.2, 0.17, 0.13) if on else (Color(0.13, 0.16, 0.14) if e.equipped else Color(0.12, 0.12, 0.17))
		sb.border_color = GOLD if on else Color(rc.r, rc.g, rc.b, 0.75)
		sb.set_border_width_all(3 if on else 2)
		sb.set_corner_radius_all(7)
		b.add_theme_stylebox_override(st, sb)
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 6
	h.offset_right = -8
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", GameData.fs(8))
	b.add_child(h)
	h.add_child(_icon(e, 50))
	var tx := VBoxContainer.new()
	tx.alignment = BoxContainer.ALIGNMENT_CENTER
	tx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tx)
	var nm := _label(e.name, 16, rc.lightened(0.3))
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tx.add_child(nm)
	var sub := ""
	if e.kind in ["weapon", "shield"]:
		sub = GameData.rarity_name(e.rar)
	if e.equipped:
		sub = ("✓ " + _t("Équipé", "Equipped")) + ("" if sub == "" else "  ·  " + sub)
	if sub != "":
		var sl := _label(sub, 13, Color(0.55, 0.95, 0.6) if e.equipped else Color(0.65, 0.65, 0.72))
		sl.clip_text = true
		tx.add_child(sl)
	if e.count > 1:
		h.add_child(_label("×%d" % e.count, 18, GOLD))
	b.focus_entered.connect(func():
		_sel_ms = Time.get_ticks_msec()
		_select(e))
	b.pressed.connect(func():
		if Time.get_ticks_msec() - _sel_ms > 300:      # 1er clic = choisir, 2e (ou Entrée) = équiper
			_use(e))
	_grid.add_child(b)
	cards.append({"b": b, "e": e})

func _icon(e: Dictionary, px: int) -> Control:
	var ic = ItemIcon.new()
	ic.kind = e.kind
	ic.id = e.id
	ic.p = {"class": int(player.player_class)}
	ic.custom_minimum_size = Vector2(GameData.fs(px), GameData.fs(px))
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return ic

func _select(e: Dictionary) -> void:
	sel = e
	for c in _detail.get_children():
		_detail.remove_child(c)
		c.queue_free()
	if e.is_empty():
		return
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", GameData.fs(12))
	_detail.add_child(top)
	top.add_child(_icon(e, 84))
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tv)
	tv.add_child(_label(e.name, 22, GameData.rarity_color(e.rar).lightened(0.25), true))
	if e.kind in ["weapon", "shield"]:
		tv.add_child(_label(GameData.rarity_name(e.rar), 15, GameData.rarity_color(e.rar)))
	if e.count > 1:
		tv.add_child(_label("×%d" % e.count, 17, GOLD))
	if str(e.desc) != "":
		_detail.add_child(_label(e.desc, 17, Color(0.82, 0.84, 0.8), true))
	if e.kind == "weapon":
		_detail.add_child(_label("%s %d  ·  %s" % [_t("Maîtrise", "Mastery"), int(GameData.weapon_mastery.get(e.id, 0)),
			GameData.L("inv_melee") if ARS.is_melee(e.id) or (e.id == 0 and not player._class_ranged) else GameData.L("inv_ranged")], 15, Color(0.7, 0.75, 0.9), true))
	if e.can:
		var b := Button.new()
		b.add_theme_font_size_override("font_size", GameData.fs(19))
		b.custom_minimum_size = Vector2(0, GameData.fs(44))
		UI.style_button(b)
		if e.equipped:
			b.text = _t("Ranger le bouclier", "Put the shield away") if e.kind == "shield" else "✓ " + _t("Équipé", "Equipped")
			b.disabled = e.kind != "shield"
		else:
			b.text = _t("Équiper", "Equip")
		b.pressed.connect(_use.bind(e))
		_detail.add_child(b)

func _use(e: Dictionary) -> void:
	if not e.can:
		return
	var ok := false
	if e.kind == "weapon" and not e.equipped:
		ok = player.equip_weapon(e.id)
	elif e.kind == "shield":
		ok = player.equip_shield(0 if e.equipped else e.id)
	if not ok:
		return
	GameData.play_ui()
	var keep: int = _scroll.scroll_vertical
	show_tab(tab)
	for c in cards:
		if c.e.kind == e.kind and c.e.id == e.id:
			_select(c.e)
			c.b.grab_focus.call_deferred()
	_scroll.set_deferred("scroll_vertical", keep)

func _fill_stats() -> void:
	for c in _stats.get_children():
		_stats.remove_child(c)
		c.queue_free()
	for q in [[GameData.L("hp_short"), "%d / %d" % [player.health, player.max_health]], [GameData.L("gold"), str(player.gold)],
			[GameData.L("inv_damage"), str(int(round(player.eff_damage())))], [GameData.L("inv_speed"), str(int(round(player.speed)))],
			[GameData.L("inv_armor"), str(player.armor)], [GameData.L("inv_crit"), "%d %%" % player.crit_chance]] \
			+ ([[_t("Garde", "Guard"), str(int(player.guard_max()))]] if player.shield_id != 0 else []):
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", GameData.fs(6))
		h.add_child(_label(q[0], 16, Color(0.68, 0.68, 0.76)))
		h.add_child(_label(q[1], 17, Color(0.95, 0.92, 0.85)))
		_stats.add_child(h)
