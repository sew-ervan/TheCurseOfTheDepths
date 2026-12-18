extends RefCounted
## BOUTIQUE du marchand, commune au solo (World) et aux deux modes coop (CoopMerchant) : mêmes articles,
## mêmes prix. Elle n'agit que sur `player`, le joueur de CE poste, et avec son or.
## `without` : articles retirés ("bombs", "blink") là où ils ne serviraient à rien ou casseraient une énigme.

static func open(parent: Node, player: Node, toast: Callable, on_close: Callable, without: Array = []) -> Dictionary:
	var items := [
		{"label": GameData.L("shop_full_heal"), "cost": 30, "tip": GameData.L("shop_full_heal"), "cb": func(): player.heal(9999)},
		{"label": GameData.L("shop_maxhp"), "cost": 55, "tip": GameData.L("shop_maxhp"), "cb": func(): player.add_max_health(30); player.heal(30)},
		{"label": GameData.L("shop_weapon") + GameData.L("wpn_shotgun"), "cost": 60, "wpn": Player.Weapon.SHOTGUN, "tip": GameData.weapon_desc(Player.Weapon.SHOTGUN), "cb": func(): player.set_weapon_type(Player.Weapon.SHOTGUN)},
		{"label": GameData.L("shop_weapon") + GameData.L("wpn_laser"), "cost": 60, "wpn": Player.Weapon.LASER, "tip": GameData.weapon_desc(Player.Weapon.LASER), "cb": func(): player.set_weapon_type(Player.Weapon.LASER)},
		{"label": GameData.L("shop_weapon") + GameData.L("wpn_boomerang"), "cost": 55, "wpn": Player.Weapon.BOOMERANG, "tip": GameData.weapon_desc(Player.Weapon.BOOMERANG), "cb": func(): player.set_weapon_type(Player.Weapon.BOOMERANG)},
		{"label": GameData.L("shop_item") + GameData.L("item_medkit"), "cost": 40, "tip": GameData.item_desc(Player.ActiveItem.MEDKIT), "cb": func(): player.set_active_item(Player.ActiveItem.MEDKIT)},
		{"label": GameData.L("shop_item") + GameData.L("item_shield"), "cost": 45, "tip": GameData.item_desc(Player.ActiveItem.SHIELD), "cb": func(): player.set_active_item(Player.ActiveItem.SHIELD)},
		{"label": GameData.L("shop_item") + GameData.L("item_overdrive"), "cost": 65, "tip": GameData.item_desc(Player.ActiveItem.OVERDRIVE), "cb": func(): player.set_active_item(Player.ActiveItem.OVERDRIVE)},
		{"label": GameData.L("shop_weapon") + GameData.L("wpn_piercer"), "cost": 70, "wpn": Player.Weapon.PIERCER, "tip": GameData.weapon_desc(Player.Weapon.PIERCER), "cb": func(): player.set_weapon_type(Player.Weapon.PIERCER)},
		{"id": "blink", "label": GameData.L("shop_item") + GameData.L("item_blink"), "cost": 50, "tip": GameData.item_desc(Player.ActiveItem.BLINK), "cb": func(): player.set_active_item(Player.ActiveItem.BLINK)},
		{"id": "bombs", "label": GameData.L("shop_bombs"), "cost": 25, "tip": GameData.L("shop_bombs"), "cb": func(): player.bombs += 3},
	]
	items = items.filter(func(it): return not str(it.get("id", "")) in without)
	# Équipement de la boucle : le marchand propose jusqu'à trois pièces que l'on n'a pas encore.
	var extra: Array = Player.ARS.pool(player.weapons, player.shields, GameData.ngplus_tier(), GameData.current_world()) \
		.filter(func(e): return e.kind == "shield" or int(e.id) > 4)
	extra.shuffle()
	for e in extra.slice(0, 3):
		var gid: int = int(e.id)
		var rar: int = Player.ARS.rarity(gid, e.kind == "shield")
		if e.kind == "shield":
			items.append({"label": "%s%s (%s)" % [GameData.L("shop_shield"), GameData.shield_name(gid), GameData.rarity_name(rar)], "cost": 55 + 35 * rar,
				"shd": gid, "tip": GameData.shield_desc(gid), "cb": func(): player.obtain_shield(gid)})
		else:
			items.append({"label": "%s%s (%s)" % [GameData.L("shop_weapon"), GameData.weapon_name(gid), GameData.rarity_name(rar)], "cost": 60 + 45 * rar,
				"wpn": gid, "tip": GameData.weapon_desc(gid), "cb": func(): player.set_weapon_type(gid)})
	# Modificateur NG+ « Cupidité » : prix majorés.
	if GameData.has_ng_mod("greed"):
		for it in items:
			it.cost = int(it.cost * 1.25)
	var panel := GameData.build_menu_panel(parent, "", items.size(), 560.0)
	var layer: CanvasLayer = panel.layer
	var title: Label = panel.title
	title.text = "%s  —  %s : %d" % [GameData.L("merchant"), GameData.L("gold"), player.gold]
	var first_btn: Button = null
	for it in items:
		var b := Button.new()
		b.text = "%s  (%d %s)" % [it.label, it.cost, GameData.L("gold")]
		if int(it.get("wpn", 0)) in player.weapons:
			b.text = "%s  (%s)" % [it.label, GameData.L("weapon_owned")]
		b.tooltip_text = it.get("tip", "")
		if GameData.touch_controls_enabled() and b.tooltip_text not in ["", it.label]:
			b.text += "\n" + b.tooltip_text            # au doigt, pas d'infobulle : la description se lit ici
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(0, GameData.fs(48))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", GameData.fs(16 if GameData.touch_controls_enabled() else 20))
		b.focus_mode = Control.FOCUS_ALL
		b.focus_entered.connect(func(): b.modulate = Color(1.2, 1.2, 1.05); GameData.play_ui())
		b.focus_exited.connect(func(): b.modulate = Color.WHITE)
		b.mouse_entered.connect(b.grab_focus)
		b.pressed.connect(func():
			if int(it.get("wpn", 0)) in player.weapons:
				player.equip_weapon(int(it.wpn))          # déjà possédée : équipée, jamais repayée
				toast.call(it.label)
			elif int(it.get("shd", 0)) in player.shields:
				player.equip_shield(int(it.shd))
				toast.call(it.label)
			elif player.gold >= it.cost:
				player.add_gold(-it.cost)
				it.cb.call()
				if it.has("wpn") or it.has("shd"):
					b.text = "%s  (%s)" % [it.label, GameData.L("weapon_owned")]
				title.text = "%s  —  %s : %d" % [GameData.L("merchant"), GameData.L("gold"), player.gold]
				toast.call(GameData.L("bought") + it.label)
			else:
				toast.call(GameData.L("not_enough")))
		panel.grid.add_child(b)
		if first_btn == null:
			first_btn = b
	# (PB5-A) Échap / Start / B ferment la BOUTIQUE (et seulement elle). Sans ce raccourci, la
	# touche remontait jusqu'à Main._unhandled_input -> le menu pause s'ouvrait par-dessus.
	var evs: Array = []
	for act in ["pause", "ui_cancel"]:
		var ev := InputEventAction.new(); ev.action = act
		evs.append(ev)
	var sc := Shortcut.new()
	sc.events = evs
	panel.close.shortcut = sc
	panel.close.shortcut_in_tooltip = false
	panel.close.pressed.connect(func():
		layer.queue_free()
		on_close.call())
	if first_btn:
		first_btn.grab_focus()
	return panel
