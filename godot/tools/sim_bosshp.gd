extends SceneTree
## SIM équilibrage boss : durée de combat simulée avec les VRAIES valeurs du jeu (PV du boss, plafond
## par coup, trempe, transitions, ouvertures) et le débit réel des classes (dégâts effectifs, critiques,
## cadence). 60 % du temps passé à frapper. ESTIMATION chiffrée, PAS un combat joué.
## Profils : nu / équipé (palier normal du monde) / max (forge au plafond + 6 reliques offensives).
func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	gd.dev_run = true
	gd.difficulty = 1
	gd.loop_count = 0
	load("res://tools/sim_profile.gd").apply(gd, 0)      # sans la progression réelle de la machine
	var names: Array = gd.CLASS_NAMES_FR
	var scene = load("res://scenes/enemies/Boss.tscn")
	for prof in ["nu", "equipe", "max"]:
		print("\n=== durée (s) — profil %s — normal, solo ===" % prof)
		var head := "%-22s %6s" % ["Boss", "PV"]
		for n in names: head += " %9s" % n
		print(head)
		for wi in 7:
			var b = scene.instantiate()
			b.world_idx = wi
			get_root().add_child(b)
			b.set_physics_process(false)
			var line := "%-22s %6d" % [b.boss_name, b.max_health]
			for c in 6:
				gd.selected_class = c
				var p = load("res://scenes/Player.tscn").instantiate()
				get_root().add_child(p)
				p._apply_class_stats()
				var base: float = p._class_damage
				var crit: float = float(p.crit_chance)
				var dmg := base
				var mult := 1.0
				match prof:
					"equipe":
						dmg += 3.0 * mini(8, int(wi * 1.2)) + 8.0 * int((wi + 1) / 3)
						crit += 10.0 * float(wi >= 2) + 15.0 * float(wi >= 4)
						mult = 1.0 + 0.06 * wi
					"max":
						dmg += 24.0 + 24.0
						crit = 60.0
						mult = 1.52
				crit = minf(crit, gd.MAX_CRIT_PCT)
				var hit: float = gd.soft_damage(base, dmg) * mult
				var cd: float = [0.4, 0.2, 0.5, 0.4, 0.35, 0.4][c] * (0.75 if prof == "max" else 1.0)
				var volley: float = 1.5 if c == 4 else 1.0
				var ms: float = (1.0 + 2.0 * 0.45 * 2.0) if prof == "max" and c in [2, 4] else 1.0
				line += " %8.0fs" % _fight(b, hit * volley * ms, crit, cd)
				p.free()
			print(line)
			b.free()
	print("\nNB : estimation (60 % du temps à frapper), PV = PV PAR FORME ; durée = toutes les formes (2 aux mondes 4-5, 3 aux mondes 6-7).")
	quit()

func _fight(b, hit: float, crit: float, cd: float) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var hp: float = b.max_health
	# Formes comme en jeu (Boss.form_count : 2 aux mondes 4-5, 3 aux mondes 6-7 et au Reflet), vie
	# pleine à chaque forme ; les trois phases par seuils ne concernent que les boss à une forme.
	var nforms: int = b.form_count()
	var forms := nforms
	var t := 0.0
	var ph := 1
	b._burst = 0.0
	while t < 900.0:
		t += cd
		b._burst = maxf(0.0, b._burst - b.max_health * b._free_rate() * cd)
		if rng.randf() > 0.6:
			continue
		var d := hit * (1.8 if rng.randf() * 100.0 < crit else 1.0)
		if fposmod(t, 8.0) < 2.0:
			d *= 1.25
		if b._has_guard() and ph >= 2 and fposmod(t, 3.6) < 1.4:
			d *= 0.4
		hp -= b._tempered(int(d))
		if nforms == 1 and ph < 3 and hp < b.max_health * (3 - ph) / 3.0:
			ph += 1
			t += 1.6
		if hp <= 0.0:
			forms -= 1
			if forms <= 0:
				return t
			hp = b.max_health
			ph = nforms - forms + 1         # la forme suivante joue comme une phase plus avancée
			t += 3.0                          # transformation (Boss._form_t)
	return t
