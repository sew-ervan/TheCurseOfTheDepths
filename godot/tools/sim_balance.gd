extends SceneTree
## SIMULATION d'équilibrage EN MOTEUR : mesure le DPS réel de chaque classe en appelant les
## VRAIS chemins de code (Player.attack -> swing_dmg, Player.shoot -> projectiles réels), passifs
## et crit inclus. Contrairement à l'outil Go (analytique, passifs estimés), ce sont des valeurs
## MESURÉES sur le moteur. La survie (EHP) reste une ESTIMATION (PV + armure), clairement notée.
## Objectif : confronter les tendances de l'outil Go aux formules réelles et repérer les écarts.
const N_MELEE := 3000
const N_SHOTS := 400
const STD_ENEMY_HP := 60.0     # ennemi de référence (milieu de partie)
const STD_BOSS_HP := 600.0     # boss de référence (Roi Liche, monde 2)

func _initialize() -> void:
	var gd = get_root().get_node_or_null("GameData")
	await _tick()
	var names := ["Guerrier", "Assassin", "Mage", "Berserker", "Rôdeur", "Paladin"]
	var classes := [gd.PlayerClass.KNIGHT, gd.PlayerClass.ASSASSIN, gd.PlayerClass.MAGE,
		gd.PlayerClass.BERSERKER, gd.PlayerClass.RANGER, gd.PlayerClass.PALADIN]
	print("=== SIMULATION d'équilibrage (valeurs MESURÉES en moteur) ===")
	for level in 3:
		load("res://tools/sim_profile.gd").apply(gd, level)
		seed(7)
		print("\n--- profil %s" % load("res://tools/sim_profile.gd").NAMES[level])
		print("%-10s %7s %7s %7s %7s %8s" % ["Classe", "DPS", "DPS-bas", "EHP~", "TTK- en", "TTK-boss"])
		var dps_list := []
		var rows := []
		for i in classes.size():
			var r := await _measure(classes[i])
			dps_list.append(r.dps)
			rows.append(r)
			print("%-10s %7.0f %7.0f %7.0f %7.1f %8.1f" % [names[i], r.dps, r.dps_low, r.ehp,
				STD_ENEMY_HP / maxf(1.0, r.dps), STD_BOSS_HP / maxf(1.0, r.dps)])
		# Médiane de DPS mesuré + écarts.
		var sorted := dps_list.duplicate(); sorted.sort()
		var med: float = sorted[sorted.size() / 2]
		print("\nMédiane DPS mesuré : %.0f" % med)
		for i in names.size():
			var dev: float = (float(dps_list[i]) / med - 1.0) * 100.0
			var tag := "OK"
			if dev > 35: tag = "⚠ DPS très élevé"
			elif dev < -35: tag = "⚠ DPS très faible"
			print("  %-10s écart DPS %+6.0f%%  %s" % [names[i], dev, tag])
	print("\nNB : DPS = MESURÉ (attack/shoot réels, crit+passifs). EHP~ = ESTIMÉ (PV + armure*5),")
	print("    hors régén/garde/esquive. Aucune de ces valeurs n'est un test JOUÉ réel.")
	quit()

func _measure(cls: int) -> Dictionary:
	var gd = get_root().get_node_or_null("GameData")
	gd.selected_class = cls            # _apply_class_stats() lit GameData.selected_class
	var p = load("res://scenes/Player.tscn").instantiate()
	get_root().add_child(p)
	p._apply_class_stats()
	await _tick()
	var dps := 0.0
	var dps_low := 0.0
	if p.has_ranged:
		dps = await _measure_ranged(p)
		dps_low = dps                      # (pas de passif à bas PV pour les classes à distance ici)
	else:
		dps = _measure_melee(p, p.max_health)                 # PV pleins
		dps_low = _measure_melee(p, int(p.max_health * 0.3))  # bas PV (capte la Rage)
	var ehp: float = p.max_health + p.max_armor * 5.0
	p.queue_free()
	return {"dps": dps, "dps_low": dps_low, "ehp": ehp}

## DPS de mêlée MESURÉ : moyenne de swing_dmg (crit + passifs réels) / période d'attaque.
func _measure_melee(p, hp: int) -> float:
	p.health = hp
	var total := 0
	for i in N_MELEE:
		p._attack_t = 0.0; p.is_attacking = false
		p.attack(p.global_position + Vector2(100, 0))
		total += p.swing_dmg
	var period := 0.2 if p.player_class == 1 else 0.4   # Assassin plus rapide (cf. attack())
	return (float(total) / N_MELEE) / period

## DPS à distance MESURÉ : somme des dégâts des projectiles réellement spawnés / temps écoulé.
func _measure_ranged(p) -> float:
	var parent := Node2D.new()
	get_root().add_child(parent)
	p.projectile_parent = parent
	var total := 0.0
	var cd := 0.5
	for i in N_SHOTS:
		p._shoot_t = 0.0
		p.shoot(p.global_position + Vector2(200, 0))
		cd = p._shoot_t
		for c in parent.get_children():
			if c.has_method("on_hit"):
				total += c.damage
			parent.remove_child(c)
			c.free()               # libération IMMÉDIATE (sinon accumulation dans la même frame)
	parent.queue_free()
	return (total / N_SHOTS) / maxf(0.05, cd)

func _tick() -> void:
	await process_frame
