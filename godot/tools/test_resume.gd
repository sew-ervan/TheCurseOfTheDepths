extends SceneTree
## Reprise de partie et choix de la boucle NG+. Les fichiers vont dans le dossier TEMPORAIRE du
## système, jamais dans user:// (verrou `sandbox` intact).
var fails := 0
func ck(l: String, ok: bool) -> void:
	print("  [%s] %s" % ["OK" if ok else "KO", l])
	if not ok: fails += 1

func put(path: String, txt: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(txt)
	f.close()

func buttons(n: Node, out: Array = []) -> Array:
	if n is Button:
		out.append(n)
	for c in n.get_children():
		buttons(c, out)
	return out

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	var nm = get_root().get_node("NetManager")
	gd.render_mode = gd.RenderMode.OG
	gd.meta_upgrades = gd.meta_upgrades.duplicate()
	gd.unlocks = {}; gd.forge_extra_relics = 0
	gd.max_loop = 0; gd.start_tier = 0; gd.coop_max_loop = 0
	var RS = load("res://scripts/RunSave.gd")
	var path := OS.get_cache_dir().path_join("curse_test_run.cfg")
	RS.clear(path)
	# --- fichier
	var a := {"loop": 9, "difficulty": 2, "class": 3, "seed": 1234, "player_hp": 50, "player_gold": 10, "cleared": ["0,0"], "visited": ["0,0"], "player_pos": Vector2(300, 200)}
	ck("écriture puis relecture identique", RS.write(path, a) and RS.read(path).loop == 9 and RS.read(path).player_pos == Vector2(300, 200) and RS.read(path).v == RS.VERSION)
	var b := a.duplicate(); b.loop = 10
	RS.write(path, b)
	ck("la version précédente est gardée en copie", RS.read(path).loop == 10 and RS._load(path + ".bak").loop == 9)
	var full := FileAccess.get_file_as_string(path)
	put(path, full.substr(0, int(full.length() * 0.6)))
	ck("fichier tronqué (coupure) : la copie prend le relais", RS.read(path).get("loop", -1) == 9)
	RS.write(path, b)
	ck("écrire par-dessus un fichier abîmé ne perd pas la bonne copie", RS.read(path).loop == 10 and RS._load(path + ".bak").loop == 9)
	DirAccess.remove_absolute(path)
	ck("coupure entre les deux renommages : encore reprenable", RS.read(path).loop == 9)
	put(path, full.replace("player_gold=10", "player_gold=99999"))
	DirAccess.remove_absolute(path + ".bak")
	ck("contenu incohérent refusé", RS.read(path).is_empty() and RS.exists(path))
	RS.quarantine(path)
	ck("illisible : mis de côté, plus proposé", not RS.exists(path) and FileAccess.file_exists(path + ".bad"))
	DirAccess.remove_absolute(path + ".bad")
	put(path, "[run]\n\nloop=2\ndifficulty=1\nclass=0\nseed=77\ngen=2\ngrid_x=0\ngrid_y=0\ncleared=[\"0,0\"]\nvisited=[\"0,0\"]\nplayer_hp=80\nplayer_gold=5\n")
	var old: Dictionary = RS.read(path)
	ck("ancienne sauvegarde 0.9.0 migrée", old.get("loop", -1) == 2 and old.get("stage", "") == "world" and old.player_hp == 80)
	put(path, "[run]\n\nv=99\nloop=2\nseed=77\n")
	ck("format d'une version future : non repris, non détruit", RS.read(path).is_empty() and RS.exists(path))
	put(path, "[run]\n\nloop=2\nseed=77\nplayer_hp=0\n")
	ck("héros mort : non reprenable", RS.read(path).is_empty())
	RS.clear(path)

	# --- partie réelle
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	gd.selected_class = 2
	gd.difficulty = 1
	gd.start_new_run()
	gd.run_omen = gd.OMENS[0]; gd.omen_relic_given = false
	main._start_dungeon()
	await process_frame
	var w = main._current
	var p = w._player
	ck("début : partie enregistrée, étape donjon", gd.last_run_saved.get("stage", "") == "world" and gd.last_run_saved.omen.bane == gd.OMENS[0].bane)
	p.grant_relic("damage"); p.grant_relic("armor"); p.obtain_shield(2); p.set_weapon_type(1)
	p.gold = 123; p.bombs = 5; p.keys = 2; p.armor = 3; p._revive_ready = false
	p.health = 61; p.position = Vector2(400, 300)
	gd.stat_add("kills", 17)
	gd.run_stats["start_ms"] = Time.get_ticks_msec() - 65000
	w._find_room(w._grid)["cleared"] = true
	main._save_now()
	var snap: Dictionary = RS.sanitize(str_to_var(var_to_str(gd.last_run_saved)))
	var relics: Array = p.relics.duplicate()
	var grid: Vector2i = w._grid
	main._show_menu()
	gd.selected_class = 0; gd.loop_count = 5; gd.run_omen = {}
	main._resume_from(snap)
	await process_frame
	p = main._current._player
	ck("reprise : classe, boucle, salle", gd.selected_class == 2 and gd.loop_count == 0 and main._current._grid == grid)
	ck("reprise : reliques, armes, bouclier", p.relics == relics and p.weapon_type == 1 and 2 in p.shields and p.shield_id == 2)
	ck("reprise : PV %d, armure %d, or, clés, bombes" % [p.health, p.armor], p.health == 61 and p.armor == 3 and p.gold == 123 and p.keys == 2 and p.bombs == 5)
	ck("reprise : position", p.position.distance_to(Vector2(400, 300)) < 4.0)
	ck("reprise : présage et bilan (victimes, temps)", gd.run_omen.get("bane", "") == gd.OMENS[0].bane and gd.run_stats.kills == 17 and absi(gd.run_elapsed_sec() - 65) <= 2)
	# salle de combat quittée en plein milieu
	w = main._current
	w._find_room(w._grid)["cleared"] = false
	w._entering = true; w._save_run(); w._entering = false
	p.gold = 999; p.health = 20
	main._save_now()
	ck("salle non nettoyée : butin de l'entrée, PV actuels", gd.last_run_saved.player_gold == 123 and gd.last_run_saved.player_hp == 20)
	gd.last_run_saved = {}
	p.is_dead = true; main._save_now()
	ck("héros mort : rien n'est enregistré", gd.last_run_saved.is_empty())
	p.is_dead = false

	# --- entre deux mondes
	gd.loop_count = 1
	main._on_completed()
	ck("monde vaincu : étape campement", gd.last_run_saved.stage == "camp" and gd.last_run_saved.loop == 2)
	snap = RS.sanitize(gd.last_run_saved)
	main._show_menu(); gd.loop_count = 0; gd.clear_loadout()
	main._resume_from(snap)
	await process_frame
	ck("reprise au campement avec l'équipement", main._state == main.State.HUB and gd.loop_count == 2 and gd.carried_loadout.relics == relics)
	main._start_dungeon(); await process_frame
	gd.loop_count = 6; gd.max_loop = 6
	main._on_completed()
	ck("septième monde : NG+1 débloquée aussitôt, reprise au Reflet", gd.unlocked_tier() == 1 and gd.last_run_saved.stage == "reflet")
	main._resume_from(RS.sanitize(gd.last_run_saved))
	await process_frame
	ck("reprise devant le Reflet", gd.nightmare_mode and main._current != null and main._current.get("ready_ok") == true)

	# --- choix de la boucle après la mort
	main._on_died()
	ck("mort : choix de la boucle proposé", buttons(main._ui).any(func(x): return x.text == gd.L("loop_pick")))
	main._nav_goto(main._show_loop_choice)
	var bs := buttons(main._ui)
	var tiers := bs.filter(func(x): return x.toggle_mode)
	ck("boucles affichées : première, NG+1, et NG+2 verrouillée", tiers.size() == 3 and not tiers[1].disabled and tiers[2].disabled and tiers[2].text == "NG+2")
	ck("les chiffres affichés sont ceux du jeu", "%.1f" % gd.enemy_hp_curve(7) in gd.tier_lines(1)[0] and "%.1f" % gd.enemy_dmg_curve(7) in gd.tier_lines(1)[0])
	tiers[1].button_pressed = true
	for x in bs:
		if x.text == gd.L("loop_start"): x.pressed.emit()
	await process_frame
	ck("NG+1 choisie : campement du monde 1 de NG+1, choix retenu", main._state == main.State.HUB and gd.loop_count == 7 and gd.start_tier == 1)
	gd.run_omen = {}
	main._start_dungeon(); await process_frame
	ck("reliques de départ : %d" % main._current._player.relics.size(), main._current._player.relics.size() == gd.START_RELICS_PER_TIER)
	gd.start_new_run(5)
	ck("boucle verrouillée demandée : bornée", gd.loop_count == 7)
	gd.start_new_run()
	ck("défi du jour et nouvelle partie ordinaire : monde 1", gd.loop_count == 0)
	main._show_menu()
	ck("record conservé", gd.max_loop == 7)

	# --- coop : fichier et déblocages à part
	gd.max_loop = 0
	gd.coop_save = RS.sanitize({"stage": "camp", "seed": 0, "loop": 3, "player_relics": ["damage"], "player_weapons": [], "player_bombs": 2, "player_gold": 7})
	nm.is_host = true; nm.active = false; nm.started = false
	nm.peers = {}
	nm.set_start_loop(3)
	ck("coop : la descente interrompue peut être rouverte", nm.start_loop == 3)
	nm.set_start_loop(21)
	ck("coop : boucle non débloquée refusée", nm.start_loop == 0)
	nm._do_start(1, 3, 1)
	ck("coop : même monde -> équipement conservé", gd.loop_count == 3 and gd.coop_loadout.get("relics", []) == ["damage"])
	nm._do_start(1, 0, 1)
	ck("coop : nouvelle descente -> équipement remis à zéro", gd.coop_loadout.is_empty())
	nm.leave()
	main._show_menu()
	await process_frame
	print("FAILS: %d" % fails)
	quit()
