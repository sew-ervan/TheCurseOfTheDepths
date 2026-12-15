extends SceneTree
## Système de succès : catalogue, seuils, déblocage réel, titres, progression.
## Passe par check_achievements() (la fonction du jeu) et non par une copie de sa condition.
## Aucune écriture disque : GameData.sandbox bloque save_meta() sous --script.
## Lancer : godot --headless --path . --script res://tools/test_ach.gd  -> « FAILS: 0 »

var fails := 0

func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL " + what)

## Remet la progression à zéro puis donne la valeur `v` à la statistique `stat`, par la source
## que lit _eval_stats() (run, boucle, améliorations ou compteur persistant).
func _set_stat(gd, stat: String, v: int) -> void:
	gd.achievements = {}
	gd.earned_titles = []
	gd.meta_stats = {}
	gd.run_stats = {}
	gd.unlocks = {}
	gd.max_loop = 0
	if stat == "max_loop":
		gd.max_loop = v
	elif stat == "perks_unlocked":
		for i in range(v):
			gd.unlocks["perk_%d" % i] = true
	elif stat == "familiars_unlocked":
		if v > 0:
			gd.unlocks["familiar"] = true
	elif stat.begins_with("run_"):
		gd.run_stats[stat.trim_prefix("run_")] = v
	else:
		gd.meta_stats[stat] = v

func _initialize() -> void:
	await process_frame
	var gd = load("res://autoload/GameData.gd").new()
	_check(gd.sandbox, "sandbox inactif : le test pourrait écrire la vraie sauvegarde")
	if not gd.sandbox:
		print("FAILS: %d" % fails)
		gd.free()
		quit(fails)
		return
	gd.load_ach_catalog()

	# 1) Catalogue : taille, identifiants uniques, textes dans les deux langues, seuil utile.
	_check(gd.ach_order.size() >= 40, "catalogue trop petit : %d" % gd.ach_order.size())
	_check(gd.ach_order.size() == gd.ach_catalog.size(), "identifiants en double dans le catalogue")
	for id in gd.ach_order:
		var e: Dictionary = gd.ach_catalog[id]
		for k in ["cat", "stat", "name_fr", "name_en", "desc_fr", "desc_en"]:
			_check(String(e.get(k, "")) != "", "%s : champ %s vide" % [id, k])
		_check(int(e.get("need", 0)) >= 1, "%s : seuil nul, toujours débloqué" % id)
		_check((String(e.get("title_fr", "")) == "") == (String(e.get("title_en", "")) == ""),
			"%s : titre traduit dans une seule langue" % id)
	print("[catalogue] %d succès" % gd.ach_order.size())

	# 2) Chaque succès : verrouillé à un point du seuil, débloqué au seuil, avec son titre.
	for id in gd.ach_order:
		var e: Dictionary = gd.ach_catalog[id]
		var stat := String(e.get("stat", ""))
		var need := int(e.get("need", 1))
		_set_stat(gd, stat, need - 1)
		gd.check_achievements()
		_check(not gd.achievements.get(id, false), "%s débloqué à %d/%d" % [id, need - 1, need])
		_set_stat(gd, stat, need)
		gd.check_achievements()
		_check(gd.achievements.get(id, false), "%s verrouillé à %d/%d (%s)" % [id, need, need, stat])
		_check(gd.earned_titles.has(id) == (String(e.get("title_fr", "")) != ""), "%s : titre mal accordé" % id)
		_check(gd.ach_progress(id)[0] == gd.ach_progress(id)[1], "%s : barre incomplète une fois débloqué" % id)
	print("[seuils] %d succès vérifiés juste sous et au seuil" % gd.ach_order.size())

	# 3) Déblocage annoncé une seule fois, même réévalué.
	var seen: Array = []
	gd.achievement_unlocked.connect(func(id): seen.append(id))
	_set_stat(gd, "total_kills", 1200)
	gd.check_achievements()
	gd.check_achievements()
	seen.sort()
	_check(seen == ["slayer_100", "slayer_1000"], "annonces pour 1200 éliminations : %s" % str(seen))
	print("[annonces] %s" % str(seen))

	# 4) Progression partielle, plafonnée à l'objectif.
	_check(gd.ach_progress("slayer_5000") == [1200, 5000], "progression : %s" % str(gd.ach_progress("slayer_5000")))
	_check(gd.ach_progress("slayer_100") == [100, 100], "progression non plafonnée : %s" % str(gd.ach_progress("slayer_100")))

	# 5) Succès caché et titre affiché.
	_check(gd.ach_is_hidden("secret_curse"), "secret_curse devrait être caché")
	_check(not gd.ach_is_hidden("boss_all"), "boss_all ne devrait pas être caché")

	# 6) Entrer dans le cycle maudit ne débloque que « La malédiction » ; « Esquive totale » attend une salle sans dégât.
	_set_stat(gd, "curse_cycle_seen", 1)
	gd.check_achievements()
	_check(gd.achievements.get("secret_curse", false), "secret_curse non débloqué à l'entrée du cycle maudit")
	_check(not gd.achievements.get("pacifist_room", false), "pacifist_room débloqué par la seule entrée dans le cycle maudit")
	gd.meta_mark("curse_flawless_room")
	_check(gd.achievements.get("pacifist_room", false), "pacifist_room verrouillé après une salle maudite sans dégât")
	print("[esquive totale] condition propre")
	_check(gd.title_text("boss_all") != "", "boss_all devrait avoir un titre")

	gd.free()
	print("FAILS: %d" % fails)
	quit(fails)
