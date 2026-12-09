extends SceneTree
## Test P3 — encadrement des stats. Vérifie que les plafonds bornent bien les stats sans
## les supprimer : forge (niveau max par stat), crit (jamais > MAX_CRIT_PCT), vitesse joueur.
var _fails := 0

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	gd.loop_count = 0
	gd.difficulty = gd.Difficulty.MEDIUM
	print("=== TEST plafonds de stats (P3) ===")

	# 1) Forge : meta_bonus écrêté au niveau max, même si la sauvegarde contient plus.
	for k in ["health", "damage", "armor", "speed"]:
		var mx := int(gd.UPGRADE_DEFS[k]["max"])
		var per := int(gd.UPGRADE_DEFS[k]["per"])
		gd.meta_upgrades[k] = mx + 50          # au-delà du plafond
		_check("forge %s : bonus écrêté à max×per (=%d)" % [k, mx * per], gd.meta_bonus(k) == mx * per)
		_check("forge %s : upgrade_at_max vrai" % k, gd.upgrade_at_max(k))
		_check("forge %s : achat refusé au plafond" % k, gd.buy_upgrade(k) == false)
	# remet à zéro pour ne pas polluer la suite d'un éventuel autoload partagé
	for k in ["health", "damage", "armor", "speed"]:
		gd.meta_upgrades[k] = 0

	# 2) Joueur : crit et vitesse bornés après application des stats + reliques.
	var scene := load("res://scenes/Player.tscn")
	gd.selected_class = gd.PlayerClass.ASSASSIN     # crit de base le plus haut
	var p = scene.instantiate()
	get_root().add_child(p)
	p._apply_class_stats()
	await process_frame
	# Empile des reliques crit (+15) et vitesse (+40) bien au-delà des plafonds.
	for i in 12:
		p.grant_relic("crit")
		p.grant_relic("speed")
	_check("crit_chance <= %d après empilement" % gd.MAX_CRIT_PCT, p.crit_chance <= gd.MAX_CRIT_PCT)
	_check("speed <= %.0f après empilement" % gd.MAX_PLAYER_SPEED, p.speed <= gd.MAX_PLAYER_SPEED + 0.01)
	# roll_crit ne doit jamais se comporter comme > MAX_CRIT_PCT même avec crit_chance gonflé.
	p.crit_chance = 300
	var hits := 0
	for i in 4000:
		if p.roll_crit(): hits += 1
	var pct := 100.0 * hits / 4000.0
	_check("roll_crit plafonné (~%d%%, mesuré %.0f%%)" % [gd.MAX_CRIT_PCT, pct], pct <= gd.MAX_CRIT_PCT + 4.0)
	p.queue_free()

	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()

func _check(label: String, ok: bool) -> void:
	if ok:
		print("  [OK]  %s" % label)
	else:
		print("  [FAIL] %s" % label)
		_fails += 1
