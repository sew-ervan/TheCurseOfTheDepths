extends SceneTree
## Armes : possession, choix, sauvegarde, rythme NEXT à dégâts par seconde égaux, un geste 3D par coup.
var fails := 0
func ck(n: String, ok: bool) -> void:
	print(("  ok " if ok else "  KO ") + n)
	if not ok: fails += 1
func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	gd.dev_run = true
	for cls in [0, 2]:
		gd.selected_class = cls
		var p = load("res://scenes/Player.tscn").instantiate()
		get_root().add_child(p)
		await process_frame
		p.relics.clear()
		var base: bool = p.has_ranged
		ck("classe %d : une seule arme au départ" % cls, p.weapon_list() == [0])
		p.cycle_weapon(1); ck("changer sans autre arme : sans effet", p.weapon_type == 0)
		ck("équiper une arme non trouvée : refusé", not p.equip_weapon(3) and p.weapon_type == 0)
		p.set_weapon_type(2); p.set_weapon_type(4)
		ck("armes trouvées conservées", p.weapon_list() == [0, 2, 4] and p.weapon_type == 4)
		p.cycle_weapon(1); ck("cycle : retour à l'arme de classe", p.weapon_type == 0 and p.has_ranged == base)
		p.cycle_weapon(-1); ck("cycle inverse", p.weapon_type == 4 and p.has_ranged)
		p.set_weapon_type(4); ck("pas de doublon", p.weapons.size() == 2)
		Input.action_press("weapon_2"); p._physics_process(0.016); Input.action_release("weapon_2")
		ck("touche 2 : deuxième arme (%d)" % p.weapon_type, p.weapon_type == 2)
		var pan = gd.build_inventory_panel(p, func(): pass)
		get_root().add_child(pan)
		var inv = pan.get_meta("inventory")
		inv.show_tab("weapon")
		ck("inventaire : une carte par arme", inv.cards.size() == 3)
		inv._sel_ms = -9999
		inv.cards[0].b.pressed.emit(); ck("inventaire : clic équipe", p.weapon_type == 0)
		pan.free()
		var st = load("res://scripts/ui/GameHud.gd").player_state(p)
		ck("HUD : liste des armes", st.weapons.size() == 3)
		# rythme NEXT : mêmes dégâts par seconde, coups plus longs
		p.crit_chance = -100      # annule aussi le bonus de critique de l'arme forgée (progression réelle)
		for melee in [true, false]:
			p.equip_weapon(0 if melee else 2)
			var dps := []; var lens := []
			for nx in [false, true]:
				gd.next_active = nx
				p._attack_t = 0.0; p._shoot_t = 0.0; p.is_attacking = false
				if melee:
					p.attack(p.global_position + Vector2(100, 0)); dps.append(p.swing_dmg / p._swing_len); lens.append(p._swing_len)
				else:
					var out := []
					p.projectile_requested.connect(func(a): out.append(a), CONNECT_ONE_SHOT) if p.has_signal("projectile_requested") else null
					p.shoot(p.global_position + Vector2(100, 0)); lens.append(p._shot_len)
			gd.next_active = false
			ck("NEXT plus posé (%s)" % [lens], lens[1] > lens[0] * 1.35)
			if melee: ck("DPS égal (%.1f / %.1f)" % dps, absf(dps[0] - dps[1]) / dps[0] < 0.05)
		# parade : même fenêtre absolue
		gd.next_active = true; p._attack_t = 0.0; p.attack(p.global_position + Vector2(100, 0))
		ck("parade : fenêtre inchangée", absf((p._attack_t - 0.2 - p._parry_pad) - (p._swing_len / p._pace(true) - 0.2)) < 0.001)
		gd.next_active = false
		p.free()
	# sauvegarde
	var lo: Dictionary = gd.loadout_from_run({"player_relics": [], "player_weapon": 3, "player_weapons": [3, 1, 1, 99, "x", -2, 2.0]})
	ck("sauvegarde relue et bornée %s" % [lo.weapons], lo.weapons == [3, 1, 2])
	ck("ancienne sauvegarde acceptée", gd.loadout_from_run({"player_relics": [], "player_weapon": 1}).weapons == [])
	# un geste par coup
	var A = load("res://scripts/next/NextActor.gd")
	for wp in 5:
		for cls in 6:
			var a = A.create({"kind": "player", "key": "x", "cls": cls, "weapon": wp})
			get_root().add_child(a)
			var e := {"pos": Vector2.ZERO, "hp": 1.0, "hpv": 10, "atk_n": 1, "atk_len": 0.6, "attacking": true}
			a.apply(e, 0.016)
			e.atk_n = 2
			var starts := 0; var prev := 0.0
			for f in 36:
				a.apply(e, 0.016)
				if a._act_t > 0.0 and prev <= 0.0: starts += 1
				prev = a._act_t
			if starts != 1: ck("un seul geste par coup (classe %d, arme %d : %d)" % [cls, wp, starts], false)
			for n in 3:
				for m in [a.HeroMoves.melee(a._style, n), a.HeroMoves.shot(a._style, wp)]:
					a.hero_act(m, 0.6)
					for f in 40: a.apply(e, 0.016)
			a.free()
	ck("gestes joués sans erreur", true)
	for w in 7:
		for k in ["t", "b"]:
			ck("mur sculpté %d%s" % [w, k], load("res://scripts/next/NextKit.gd")._sculpted("wall%d" % w).has("d:wall:%d:%s:0:h" % [w, k]))
	print("FAILS: ", fails)
	quit()
