extends SceneTree
## Intégrité d'une descente sur PLUSIEURS mondes : ce qui se gagne une fois n'est compté qu'une fois,
## ce qui s'achète reste acquis, ce qui se consomme reste consommé, et le défi du jour n'efface pas la
## partie normale. Régressions de l'audit du 2026-12-18. Fichiers dans le dossier temporaire du système.
var fails := 0
func ck(l: String, ok: bool) -> void:
	print("  [%s] %s" % ["OK" if ok else "KO", l])
	if not ok: fails += 1

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	var RS = load("res://scripts/RunSave.gd")
	gd.render_mode = gd.RenderMode.OG
	gd.meta_upgrades = gd.meta_upgrades.duplicate()
	gd.unlocks = {"revive": true}; gd.forge_extra_relics = 0
	gd.max_loop = 0; gd.start_tier = 0
	gd.selected_class = 0; gd.difficulty = 1
	gd.daily_mode = false
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	gd.start_new_run(); gd.run_omen = {}
	main._start_dungeon(); await process_frame
	var p = main._current._player
	var base_hp: int = p.max_health
	var bank0: int = gd.meta_gold

	# --- monde 1 : 100 or gagnés, +30 PV max achetés, amulette consommée
	p.gold = 100
	var shop = main._current
	shop._open_shop()
	var bought := false
	for b in _buttons(shop):
		if b.text.begins_with(gd.L("shop_maxhp")) and not bought:
			bought = true
			b.pressed.emit()
	shop._shop_open = false
	paused = false
	ck("PV max achetés (+30)", bought and p.max_health == base_hp + 30)
	p.gold = 100
	p._invincible_t = 0.0; p.armor = 0
	p.take_damage(99999, Vector2.ZERO)
	ck("amulette consommée une première fois", p.health > 0 and not p._revive_ready)
	main._current._entry_save = gd.last_run_saved.duplicate(); main._current._entry_save["at"] = main._current._grid
	main._current._entry_save["player_revive"] = true
	main._current._find_room(main._current._grid)["cleared"] = false     # en plein combat
	main._current._entry_save["player_hp_bonus"] = 30
	main._save_now()
	var mid: Dictionary = RS.sanitize(str_to_var(var_to_str(gd.last_run_saved)))
	main._on_completed()
	ck("monde 1 : 100 or versés", gd.meta_gold - bank0 == 100)
	main._start_hub(1); main._start_dungeon(); await process_frame
	p = main._current._player
	ck("monde 2 : PV max achetés conservés (%d)" % p.max_health, p.max_health == base_hp + 30)
	ck("monde 2 : amulette toujours consommée", not p._revive_ready)
	ck("monde 2 : or conservé", p.gold == 100)
	p.gold = 150
	main._on_completed()
	ck("monde 2 : seuls les 50 or NOUVEAUX sont versés (total %d)" % (gd.meta_gold - bank0), gd.meta_gold - bank0 == 150)
	main._start_hub(1); main._start_dungeon(); await process_frame
	main._current._player.gold = 40          # 110 dépensés
	main._on_died()
	ck("mort après dépense : rien de repris ni reversé", gd.meta_gold - bank0 == 150)

	# --- reprise en plein monde
	main._show_menu()
	main._resume_from(mid); await process_frame
	p = main._current._player
	ck("reprise : PV max achetés conservés", p.max_health == base_hp + 30)
	ck("reprise : quitter après l'amulette ne la recharge pas", not p._revive_ready)
	var snap: Dictionary = RS.sanitize({"loop": 1, "seed": 5, "class": 0, "player_hp": 50, "player_gold": 150,
		"gold_base": 100, "player_relics": [], "cleared": ["0,0"], "visited": ["0,0"]})
	main._resume_from(snap); await process_frame
	bank0 = gd.meta_gold
	main._bank_run()
	ck("reprise : l'or déjà versé ne l'est pas deux fois", gd.meta_gold - bank0 == 50)

	# --- nouvelle partie : rien ne traîne
	gd.start_new_run(); gd.run_omen = {}
	main._start_dungeon(); await process_frame
	p = main._current._player
	ck("nouvelle partie : PV de base et amulette prête", p.max_health == base_hp and p._revive_ready)

	# --- défi du jour et partie normale : deux emplacements
	ck("partie normale -> emplacement normal", gd.run_path() == gd.RUN_PATH)
	gd.daily_mode = true
	gd.start_new_run()
	ck("défi du jour -> son propre emplacement", gd.run_path() != gd.RUN_PATH)
	gd.daily_mode = false
	gd.start_new_run()
	ck("retour à l'emplacement normal", gd.run_path() == gd.RUN_PATH)

	# --- plafond de boucle : le monde suit son cours, la reprise lit la même valeur
	gd.loop_count = gd.MAX_LOOP
	gd.run_omen = {}
	main._on_completed()
	ck("au plafond : on avance d'un monde, sous la borne de la reprise (%d)" % gd.loop_count,
		gd.loop_count <= gd.MAX_LOOP and gd.current_world() == (gd.MAX_LOOP + 1) % gd.WORLD_COUNT)

	# --- fiches de classe : les chiffres affichés sont ceux du jeu
	gd.unlocks = {}
	for k in gd.meta_upgrades: gd.meta_upgrades[k] = 0
	for lang in 2:
		gd.language = lang
		for c in gd.CLASS_COUNT:
			gd.selected_class = c
			var q = load("res://scenes/Player.tscn").instantiate()
			get_root().add_child(q)
			var d: String = gd.class_desc(c)
			ck("fiche %s (%d PV, %d dégâts)" % [gd.class_display(c), q.max_health, int(q.damage)],
				d.contains(" %d ·" % q.max_health) and d.contains(" %d ·" % int(q.damage)) and d.contains(" %d" % int(q.speed)))
			q.queue_free()

	# --- Retour (Android) et Échap : un seul panneau à la fois, jamais le combat relancé dessous
	gd.daily_mode = false
	gd.selected_class = 0
	gd.start_new_run(); gd.run_omen = {}
	main._start_dungeon(); await process_frame
	var w = main._current
	for panel in ["inventaire", "carte", "boutique"]:
		match panel:
			"inventaire": w._toggle_inventory()
			"carte": w._toggle_map()
			"boutique": w._open_shop()
		await process_frame
		main.go_back()
		for i in 3: await process_frame
		ck("Retour ferme : %s (sans ouvrir la pause)" % panel, not paused and main._ui == null and not w._shop_open and not w.close_overlay())
	main.go_back()
	for i in 3: await process_frame
	ck("Retour sans panneau : pause", paused and main._ui != null)
	main._resume_from_pause()
	gd.start_new_run(); gd.run_omen = {}; gd.loop_count = 6
	main._start_nightmare()
	for i in 3: await process_frame
	w = main._current
	main.go_back()
	for i in 3: await process_frame
	ck("dialogue du Reflet : le combat reste figé", w._dlg_layer != null and paused and main._ui == null)
	w._dlg_lines = []; w._dlg_advance()
	ck("dialogue fini : le combat démarre", not paused)
	main._show_menu(); gd.loop_count = 0
	main._start_hub(1); await process_frame
	main._current._open_forge(); await process_frame
	main.go_back()
	for i in 3: await process_frame
	ck("Retour ferme la forge", not main._current._forge_open and not paused and main._ui == null)
	main._show_menu()
	await process_frame
	print("FAILS: %d" % fails)
	quit()

func _buttons(n: Node, out: Array = []) -> Array:
	if n is Button: out.append(n)
	for c in n.get_children(): _buttons(c, out)
	return out
