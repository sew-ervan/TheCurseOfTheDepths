extends SceneTree
## Test P3 — encadrement des stats. Vérifie que les plafonds bornent bien les stats sans
## les supprimer : forge (niveau max par stat), crit (jamais > MAX_CRIT_PCT), vitesse joueur.
var _fails := 0

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	gd.dev_run = true          # aucun écrit disque
	gd.loop_count = 0
	gd.difficulty = gd.Difficulty.MEDIUM
	print("=== TEST plafonds de stats (P3) ===")

	# 1) Forge : meta_bonus écrêté au niveau max, même si la sauvegarde contient plus.
	gd.max_loop = 0
	for k in ["health", "damage", "armor", "speed", "guard"]:
		var mx := 10
		var per := int(gd.UPGRADE_DEFS[k]["per"])
		_check("plafond 10 en première boucle", gd.upgrade_cap() == 10)
		gd.meta_upgrades[k] = mx + 50          # au-delà du plafond
		_check("forge %s : bonus écrêté à max×per (=%d)" % [k, mx * per], gd.meta_bonus(k) == mx * per)
		_check("forge %s : upgrade_at_max vrai" % k, gd.upgrade_at_max(k))
		_check("forge %s : achat refusé au plafond" % k, gd.buy_upgrade(k) == false)
	# Boucles NG+ : 20, 30, 40… ; le bonus monte toujours, mais de moins en moins.
	for tier in [1, 2, 3, 4]:
		gd.max_loop = 7 * tier
		_check("NG+%d : plafond %d" % [tier, 10 * (tier + 1)], gd.upgrade_cap() == 10 * (tier + 1))
	gd.max_loop = 7
	gd.meta_upgrades["damage"] = 999
	_check("NG+1 : dégâts au plafond = 30 + 18", gd.meta_bonus("damage") == 48)
	gd.meta_upgrades["damage"] = 10
	gd.meta_gold = 100000; gd.meta_shards = 1
	_check("au-delà de 10 : éclats exigés", not gd.buy_upgrade("damage"))
	gd.meta_shards = 2
	_check("au-delà de 10 : achat possible avec éclats", gd.buy_upgrade("damage") and gd.meta_shards == 0)
	gd.max_loop = 0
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
