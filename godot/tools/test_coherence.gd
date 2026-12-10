extends SceneTree
## Cohérence de run (passe 2026-12-10) :
##  (1) reliques sans effet au plafond P3 (vitesse 360 / crit 75 %) écartées du tirage ;
##  (2) nouvelle run = monde 1 (régression de portage : le C++ d'origine remettait m_loopCount = 0)
##      via « Jouer », mort -> campement, « Recommencer la run » (avec confirmation), run quotidienne ;
##      la victoire de monde, elle, fait toujours progresser ;
##  (3) corruption #11 conservée à la reprise d'un monde (et remise à 0 au monde suivant).
## Écritures disque bloquées (dev_run) ; méta rechargée à la fin ; fichiers vérifiés intacts.
var _fails := 0

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	print("=== TEST cohérence de run ===")
	_check("bac à sable disque actif (script outil : aucune écriture de sauvegarde)", gd.sandbox)
	var files := ["user://meta.cfg", "user://run.cfg"]
	var before := {}
	for f in files:
		before[f] = _digest(f)
	gd.dev_run = true
	gd.run_omen = {}
	gd.omen_relic_given = true

	# --- (1) Reliques plafonnées ---
	var ok_cap := true
	for i in 300:
		var r: String = gd.random_relic([], ["speed", "crit"])
		if r == "speed" or r == "crit":
			ok_cap = false
	_check("tirage : vitesse/crit plafonnées jamais tirées (300 tirages)", ok_cap)
	var all_seen := {}
	for i in 600:
		all_seen[gd.random_relic([], [])] = true
	_check("sans plafond : toutes les reliques restent possibles", all_seen.size() == gd.RELICS.size())
	_check("tout exclu : repli sur le pool complet (jamais vide)",
		gd.random_relic(["lifesteal", "regen", "greed"], ["speed", "health", "damage", "crit", "armor", "multishot"]) != "")
	var p = load("res://scenes/Player.tscn").instantiate()
	get_root().add_child(p)
	await process_frame
	p.speed = 200.0; p.crit_chance = 10
	_check("joueur sous les plafonds : rien d'exclu", p.capped_relics().is_empty())
	p.speed = gd.MAX_PLAYER_SPEED; p.crit_chance = gd.MAX_CRIT_PCT
	_check("joueur aux plafonds : vitesse + crit exclues", p.capped_relics() == ["speed", "crit"])
	p.free()

	# --- (2) Nouvelle run = monde 1 ---
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	gd.loop_count = 4; gd.carried_loadout = {"relics": ["damage"]}
	main._show_difficulty()
	_check("« Jouer » : monde 1, stuff vidé", gd.loop_count == 0 and gd.carried_loadout.is_empty())

	gd.loop_count = 4; gd.carried_loadout = {"relics": ["damage"]}
	main._current = null
	main._on_died()
	_check("écran de mort : monde atteint encore affiché/scoré (pas de reset prématuré)", gd.loop_count == 4)
	main._begin_new_run_at_camp()
	await process_frame
	_check("mort -> campement : monde 1, stuff vidé", gd.loop_count == 0 and gd.carried_loadout.is_empty())

	gd.loop_count = 3
	main._confirm_restart_run()
	_check("« Recommencer » : confirmation demandée (rien de perdu avant)", gd.loop_count == 3 and main._ui != null)
	main._open_pause_menu()
	_check("« Recommencer » annulé : progression intacte", gd.loop_count == 3)
	main._begin_new_run_at_camp()
	await process_frame
	_check("« Recommencer » confirmé : monde 1", gd.loop_count == 0)

	gd.loop_count = 5
	main._begin_daily({"class": 0, "difficulty": 1, "mods": []})
	await process_frame
	_check("run quotidienne : toujours monde 1 (même défi pour tous)", gd.loop_count == 0 and gd.current_world() == 0)
	gd.daily_mode = false

	# Victoire de monde : progression conservée (+1), stuff capturé.
	main._current = null
	gd.loop_count = 2
	main._on_completed()
	_check("victoire de monde : progression +1 (pas de reset)", gd.loop_count == 3)

	# --- (3) Corruption conservée à la reprise ---
	gd.loop_count = 2 * gd.WORLD_COUNT
	main._resume_from({"loop": 2 * gd.WORLD_COUNT, "difficulty": 1, "class": 0, "seed": 42,
		"grid_x": 0, "grid_y": 0, "cleared": [], "visited": [], "player_hp": 100,
		"curse_taint": 30, "player_relics": [], "player_bombs": 0})
	await process_frame
	# Entrée de salle à la reprise = +2 (corruption qui monte en traversant) : >= la valeur sauvée.
	_check("reprise : corruption restaurée (%d >= 30)" % gd.curse_taint, gd.curse_taint >= 30)
	main._resume_from({"loop": 2 * gd.WORLD_COUNT, "seed": 1, "curse_taint": 999999})
	await process_frame
	_check("reprise : corruption bornée à FULL (%d / %d)" % [gd.curse_taint, int(gd.CURSE_TAINT_FULL)], gd.curse_taint == int(gd.CURSE_TAINT_FULL))
	gd.reset_run_stats()
	_check("nouveau monde : corruption remise à 0", gd.curse_taint == 0)

	main.queue_free()
	await process_frame
	gd.dev_run = false
	gd.load_meta()
	for f in files:
		_check("%s inchangé" % f, _digest(f) == before[f])
	print("FAILS: %d" % _fails)
	quit(1 if _fails > 0 else 0)

func _digest(path: String) -> String:
	return FileAccess.get_md5(path) if FileAccess.file_exists(path) else "<absent>"

func _check(label: String, ok: bool) -> void:
	if ok:
		print("  OK   ", label)
	else:
		_fails += 1
		print("  FAIL ", label)
