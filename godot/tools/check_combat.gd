extends SceneTree
## Combat : direction au clavier (jamais la souris), bouclier, butin d'équipement, inventaire, curseur.
var fails := 0
func ck(l: String, ok: bool) -> void:
	print("  [%s] %s" % ["OK" if ok else "KO", l])
	if not ok: fails += 1

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	gd.dev_run = true
	gd.loop_count = 0
	gd.max_loop = 0
	var ARS = load("res://scripts/Arsenal.gd")
	var room := Node2D.new()
	get_root().add_child(room)
	gd.selected_class = gd.PlayerClass.KNIGHT
	var p = load("res://scenes/Player.tscn").instantiate()
	p.position = Vector2(600, 400)
	room.add_child(p)
	await process_frame
	# --- direction
	for q in [["aim_up", Vector2.UP], ["aim_left", Vector2.LEFT], ["aim_down", Vector2.DOWN], ["aim_right", Vector2.RIGHT]]:
		Input.warp_mouse(Vector2(randf_range(0, 900), randf_range(0, 600)))
		p._attack_t = 0.0; p.is_attacking = false
		Input.action_press(q[0]); Input.action_press("attack")
		p._physics_process(0.016)
		Input.action_release(q[0]); Input.action_release("attack")
		ck("%s : le coup part bien par là" % q[0], p._attack_dir.is_equal_approx(q[1]) and (p.melee_rect.get_center() - p.global_position).normalized().dot(q[1]) > 0.99)
	p._attack_t = 0.0
	Input.action_press("aim_up"); Input.action_press("aim_right"); Input.action_press("attack"); p._physics_process(0.016)
	Input.action_release("aim_up"); Input.action_release("aim_right"); Input.action_release("attack")
	ck("diagonale", p._attack_dir.is_equal_approx(Vector2(1, -1).normalized()))
	p._attack_t = 0.0; p.is_attacking = false
	Input.action_press("attack"); p._physics_process(0.016); Input.action_release("attack")
	ck("aucune touche : garde la dernière direction", p._attack_dir.is_equal_approx(Vector2(1, -1).normalized()))
	ck("aucun conflit de touches déplacement / direction", gd.key_conflict("aim_up", KEY_Z) == "" or gd.key_conflict("aim_up", KEY_Z) == null)
	# --- bouclier
	ck("Guerrier : écu équipé d'office", p.shield_id == 1 and p.shields == [1] and p.guard >= 60.0)
	p._attack_t = 0.0; p.is_attacking = false
	p.aim_dir = Vector2.RIGHT
	Input.action_press("block"); p._physics_process(0.016)
	ck("garde levée", p.blocking)
	p._block_t = 1.0
	p._invincible_t = 0.0; p.armor = 0
	var h: int = p.health
	p.take_damage(40, Vector2.LEFT * 200.0)
	ck("coup de face : réduit, pas annulé (%d)" % (h - p.health), h - p.health > 0 and h - p.health < 20 and p.block_kind == 1)
	p._invincible_t = 0.0; h = p.health
	p.take_damage(40, Vector2.RIGHT * 200.0)
	ck("coup dans le dos : plein", h - p.health >= 35)
	p._invincible_t = 0.0; h = p.health
	p.take_damage(10, Vector2.ZERO)
	ck("zone au sol : non blocable", h - p.health >= 8)
	p._invincible_t = 0.0; p._block_t = 0.0; h = p.health
	p.take_damage(40, Vector2.LEFT * 200.0)
	ck("parade parfaite : zéro dégât + riposte", p.health == h and p._riposte_t > 0.0 and p.block_kind == 2)
	p.health = p.max_health
	var n := 0
	while p.blocking and n < 30:
		n += 1
		p._invincible_t = 0.0; p._block_t = 1.0
		p.take_damage(45, Vector2.LEFT * 200.0)
		p.health = p.max_health
	ck("garde brisée après %d coups" % n, p._guard_broken > 0.0 and n < 12)
	p._physics_process(0.016)
	ck("garde brisée : impossible de la relever", not p.blocking)
	Input.action_release("block")
	p._guard_broken = 0.0
	for i in 200: p._update_guard(0.05, false)
	ck("endurance de garde revenue", p.guard == p.guard_max())
	ck("bouclier non possédé refusé", not p.equip_shield(6))
	var a0: int = p.max_armor
	p.obtain_shield(4)
	ck("bonus d'armure du bouclier", p.max_armor == a0 + 4)
	p.equip_shield(0)
	ck("bonus retiré quand on le range", p.max_armor == a0 and not p.blocking)
	# --- sauvegarde
	var lo: Dictionary = gd.loadout_from_run({"player_relics": [], "player_shields": [1, 4, 99, "x"], "player_shield": 4, "player_weapons": [5, 42]})
	ck("sauvegarde : boucliers et armes bornés", lo.shields == [1, 4] and lo.shield == 4 and lo.weapons == [5])
	ck("ancienne sauvegarde : garde l'écu de départ", gd.loadout_from_run({"player_relics": []}).shield == -1)
	# --- butin
	var ids := func(ng: int, w: int) -> Array: return ARS.pool([], [], ng, w).filter(func(e): return e.kind == "weapon").map(func(e): return e.id)
	ck("1re boucle : aucune arme NG+", ids.call(0, 6) == [1, 2, 3, 4])
	ck("début de NG+1 : pas encore", not 5 in ids.call(1, 0))
	ck("NG+1 : faucheuse puis marteau", 5 in ids.call(1, 2) and 6 in ids.call(1, 4) and not 7 in ids.call(1, 6))
	ck("NG+3 : lame de la Malédiction", 9 in ids.call(3, 2))
	ck("tout possédé : réserve vide", ARS.pool(ARS.WEAPONS.keys(), ARS.SHIELDS.keys(), 9, 6).is_empty() and ARS.pick([]).is_empty())
	for w in [5, 6, 7, 8, 9]:
		p.set_weapon_type(w)
		p.equip_weapon(w)
		p._attack_t = 0.0; p._shoot_t = 0.0; p.is_attacking = false
		p.attack(p.global_position + Vector2(100, 0))
		if p.has_ranged:
			p.shoot(p.global_position + Vector2(100, 0))
		ck("arme %d : %s, %s" % [w, gd.weapon_name(w), gd.weapon_desc(w).left(20)], gd.weapon_name(w) != "" and gd.weapon_desc(w) != "" and p.swing_dmg > 0 and p.has_ranged == (w in [7, 8]))
	# --- inventaire
	for i in 30: p.relics.append(gd.RELICS[i % gd.RELICS.size()])
	var pan = gd.build_inventory_panel(p, func(): pass)
	get_root().add_child(pan)
	await process_frame
	await process_frame
	var inv = pan.get_meta("inventory")
	ck("inventaire : tout listé (%d cartes)" % inv.cards.size(), inv.cards.size() >= 6 + 2 + 9)
	inv.show_tab("relic")
	ck("doublons empilés", inv.cards.size() == 9 and inv.cards.reduce(func(s, c): return s + c.e.count, 0) == p.relics.size())
	for sz in [Vector2(640, 480), Vector2(1280, 720), Vector2(2560, 1080)]:
		inv.set_anchors_preset(Control.PRESET_TOP_LEFT)
		inv.size = sz
		await process_frame
		await process_frame
		var body: Rect2 = inv._scroll.get_global_rect()
		ck("%dx%d : grille visible (%d col.), fermeture dans l'écran" % [sz.x, sz.y, inv._grid.columns],
			body.size.y > 60 and body.end.x <= sz.x and body.end.y <= sz.y and inv.close_button.get_global_rect().end.x <= sz.x)
	inv.show_tab("shield")
	inv._use(inv.cards[0].e)
	ck("équiper un bouclier", p.shield_id == inv.cards[0].e.id)
	inv._use(inv.cards[0].e)
	ck("ranger un bouclier", p.shield_id == 0)
	ck("curseur réclamé par l'inventaire", pan.is_in_group("needs_cursor"))
	pan.free()
	print("FAILS: ", fails)
	quit()
