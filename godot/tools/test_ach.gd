extends SceneTree
## Test headless du système de succès (logique pure, SANS sauvegarde = n'écrase pas meta.cfg).
## Vérifie : chargement du catalogue, table de stats aplatie, évaluation des conditions,
## progression, drapeau caché, titres. Lancer : godot --headless --script res://tools/test_ach.gd

func _initialize() -> void:
	var gd = load("res://autoload/GameData.gd").new()
	gd.load_ach_catalog()
	var fails := 0

	# 1) catalogue chargé
	if gd.ach_order.size() < 40:
		print("FAIL catalogue trop petit: %d" % gd.ach_order.size()); fails += 1
	else:
		print("OK   catalogue: %d succès" % gd.ach_order.size())

	# 2) scénario de stats -> quels succès DEVRAIENT être remplis
	gd.meta_stats = {
		"total_kills": 1200, "total_elite_kills": 60, "bosses_beaten": 7, "no_hit_bosses": 1,
		"classes_played": 6, "max_world": 6, "chests_opened": 30, "gold_total": 600,
		"runs_completed": 10, "max_combo_ever": 35, "relics_collected": 25, "jackpots": 1,
		"rooms_total": 60, "curse_cycle_seen": 1,
	}
	gd.max_loop = 1
	gd.run_stats = {"kills": 50, "damage": 3500, "gold": 350, "max_combo": 35, "flawless_rooms": 2}
	var s = gd._eval_stats()
	# quelques stats aplaties clés
	for k in ["total_kills", "run_kills", "run_damage", "gold_total", "max_loop"]:
		if not s.has(k):
			print("FAIL _eval_stats manque %s" % k); fails += 1

	# attendus débloqués dans ce scénario
	var expect_unlocked = ["first_blood", "slayer_1000", "elite_hunter", "boss_all", "flawless_boss",
		"all_classes", "abyss_walker", "eternal", "tycoon", "glass_cannon", "gambler", "secret_curse"]
	var expect_locked = ["slayer_5000", "midas", "flawless_3", "relic_lord", "relentless"]  # seuils plus hauts
	for id in expect_unlocked:
		var e = gd.ach_catalog.get(id, {})
		var ok: bool = int(s.get(String(e.get("stat","")), 0)) >= int(e.get("need", 1))
		if not ok:
			print("FAIL devrait être débloqué: %s (stat=%s val=%d need=%d)" % [id, e.get("stat"), int(s.get(String(e.get("stat","")),0)), int(e.get("need",1))]); fails += 1
	for id in expect_locked:
		var e = gd.ach_catalog.get(id, {})
		var ok: bool = int(s.get(String(e.get("stat","")), 0)) >= int(e.get("need", 1))
		if ok:
			print("FAIL devrait être verrouillé: %s" % id); fails += 1
	print("OK   évaluation des conditions (%d attendus débloqués, %d verrouillés)" % [expect_unlocked.size(), expect_locked.size()])

	# 3) progression
	var pr = gd.ach_progress("slayer_5000")   # total_kills 1200 / 5000
	if int(pr[0]) != 1200 or int(pr[1]) != 5000:
		print("FAIL progression slayer_5000: %s" % str(pr)); fails += 1
	else:
		print("OK   progression slayer_5000 = %d/%d" % [pr[0], pr[1]])

	# 4) caché + titre
	if not gd.ach_is_hidden("secret_curse"):
		print("FAIL secret_curse devrait être caché"); fails += 1
	if gd.title_text("boss_all") == "":
		print("FAIL boss_all devrait avoir un titre"); fails += 1
	else:
		print("OK   titre boss_all = « %s »" % gd.title_text("boss_all"))

	# 5) comptage par catégorie
	var cats = {}
	for id in gd.ach_order:
		var c = gd.ach_category(id)
		cats[c] = int(cats.get(c, 0)) + 1
	print("OK   catégories: %s" % str(cats))

	print("--- %d échec(s) ---" % fails)
	quit(fails)
