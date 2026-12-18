extends SceneTree
## SIM P4 — DPS par TYPE D'ARME, mesuré via le vrai chemin Player.shoot() (projectiles réellement
## spawnés × dégâts / cadence). Classe neutre (Mage) pour isoler l'arme. Compte TOUS les projectiles
## -> DPS « colle-ennemi » (point-blank) : c'est le cas max, celui où une arme domine.
## NB : estimation (hors portée/étalement réels, esquive). Sert à repérer les armes hors normes.
const NAMES := ["BASIC", "SHOTGUN", "LASER", "BOOMERANG", "PIERCER"]

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	load("res://tools/sim_profile.gd").apply(gd, 0)      # sans la progression réelle de la machine
	seed(7)
	gd.selected_class = gd.PlayerClass.MAGE
	var scene := load("res://scenes/Player.tscn")
	print("=== SIM DPS par arme (Mage, point-blank, valeurs mesurées) ===")
	print("%-10s %7s %8s %9s" % ["Arme", "DPS", "vs BASIC", "proj/salve×dmg/cd"])
	var base_dps := 0.0
	var rows := []
	for wt in range(NAMES.size()):
		var r := await _measure(scene, gd, wt)
		rows.append(r)
		if wt == 0: base_dps = r.dps
	for wt in range(NAMES.size()):
		var r = rows[wt]
		print("%-10s %7.1f %7.2fx   %.1f×%d / %.2fs" % [NAMES[wt], r.dps, r.dps / maxf(1.0, base_dps), r.n, r.dmg, r.cd])
	print("\nNB : estimation point-blank (tous projectiles comptes). Au loin, l'etalement reduit shotgun.")
	quit()

func _measure(scene, gd, wt: int) -> Dictionary:
	var p = scene.instantiate()
	get_root().add_child(p)
	p._apply_class_stats()
	p.set_weapon_type(wt)
	await process_frame
	var total := 0.0
	var sum_n := 0
	var dmg_last := 0
	var cd := 0.5
	var shots := 120
	for i in shots:
		# Parent NEUF par tir, libéré et attendu : chaque salve est isolée (pas de projectiles
		# résiduels des tirs/armes précédents -> mesure déterministe).
		var par := Node2D.new()
		get_root().add_child(par)
		p.projectile_parent = par
		p._shoot_t = 0.0
		p.shoot(p.global_position + Vector2(200, 0))
		cd = p._shoot_t
		for c in par.get_children():
			if c.has_method("on_hit"):
				total += c.damage
				sum_n += 1
				dmg_last = c.damage
		par.free()                 # libération IMMÉDIATE et synchrone de toute la salve
	p.queue_free()
	await process_frame
	return {"dps": (total / shots) / maxf(0.05, cd), "n": float(sum_n) / shots, "dmg": dmg_last, "cd": cd}
