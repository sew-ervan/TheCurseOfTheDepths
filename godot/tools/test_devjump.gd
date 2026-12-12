extends SceneTree
## Test des raccourcis de test DEV (accès direct monde / boss / NG+ / Reflet).
## Vérifie : (1) isolation totale des sauvegardes pendant une run DEV (meta.cfg / run.cfg /
## social.cfg inchangés octet pour octet), (2) restauration de l'état réel en mémoire à la sortie
## (loop_count, classe, difficulté, forge), (3) le warp place bien le joueur dans la salle du boss
## avec le profil d'équipement, (4) le Reflet se lance, (5) refus hors run DEV.
## Lancé via le VRAI Main (chargé au runtime, pas de preload : autoloads).
var _fails := 0

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	print("=== TEST raccourcis DEV (dev jump) ===")
	_check("build debug : outils DEV disponibles", gd.dev_tools_enabled())

	# --- Empreinte des fichiers de sauvegarde AVANT ---
	var files := ["user://meta.cfg", "user://run.cfg", "user://social.cfg"]
	var before := {}
	for f in files:
		before[f] = _digest(f)

	# --- État réel simulé (en mémoire) ---
	gd.loop_count = 3
	gd.selected_class = gd.PlayerClass.MAGE
	gd.difficulty = gd.Difficulty.EASY
	var real_up: Dictionary = gd.meta_upgrades.duplicate()
	var real_gold: int = gd.meta_gold

	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame

	# --- Refus hors run DEV ---
	gd.dev_apply_forge(2)
	_check("dev_apply_forge inerte hors run DEV", gd.meta_upgrades == real_up)

	# --- Lancement « devant le boss », monde 6, NG+2, profil max, laser ---
	main._dev_cfg = {"class": gd.PlayerClass.BERSERKER, "world": 5, "tier": 2, "profile": 2, "weapon": 2, "diff": 1}
	main._dev_launch(true, false)
	await process_frame
	_check("run DEV active", gd.dev_run)
	_check("loop_count = 2*7+5 (monde 6, NG+2)", gd.loop_count == 19)
	_check("cycle-malédiction actif (NG+2)", gd.is_curse_cycle())
	var w = main._current
	_check("monde instancié", w != null and w.has_method("dev_current_room_type"))
	if w:
		_check("joueur dans la salle du BOSS", w.dev_current_room_type() == 2)
		var p = w._player
		_check("classe Berserker", p.player_class == gd.PlayerClass.BERSERKER)
		_check("arme = laser", p.weapon_type == 2)
		# >= 6 : les perks de forge RÉELS (« relic », reliques extra) s'ajoutent légitimement.
		var prof_ok: bool = p.relics.size() >= 6 and p.relics.count("damage") >= 2 \
			and p.relics.has("multishot") and p.relics.has("crit") and p.relics.has("armor")
		_check("reliques du profil max présentes (%d au total)" % p.relics.size(), prof_ok)
		_check("forge max = plafond de la boucle testée (NG+2 : 30)", int(gd.meta_upgrades["damage"]) == 30 and gd.upgrade_level("damage") == 30)
		_check("PV pleins", p.health == p.max_health)
		# Écritures tentées pendant la run DEV : doivent toutes être no-op.
		gd.meta_gold += 999
		gd.save_meta()
		gd.unlock_achievement("boss_slayer")
		get_root().get_node("Social").record_score(12345, gd.loop_count, 0)
		w._save_run()
		gd.clear_run()

	# --- Sortie (retour menu) : tout est restauré ---
	main._show_menu()
	await process_frame
	_check("run DEV terminée", not gd.dev_run)
	_check("loop_count réel restauré (3)", gd.loop_count == 3)
	_check("classe réelle restaurée (Mage)", gd.selected_class == gd.PlayerClass.MAGE)
	_check("difficulté réelle restaurée (facile)", gd.difficulty == gd.Difficulty.EASY)
	_check("forge réelle rechargée", gd.meta_upgrades == real_up)
	_check("or réel rechargé", gd.meta_gold == real_gold)

	# --- Le Reflet ---
	main._dev_cfg = {"class": 0, "world": 0, "tier": 0, "profile": 1, "weapon": 0, "diff": 1}
	main._dev_launch(false, true)
	await process_frame
	_check("Reflet : mode nocturne", gd.nightmare_mode)
	_check("Reflet : au moins NG+1", gd.ngplus_tier() >= 1)
	_check("profil moyen : moitié du plafond (NG+1 : 10)", int(gd.meta_upgrades["damage"]) == 10)
	_check("Reflet : salle = BOSS", main._current != null and main._current.dev_current_room_type() == 2)
	main._show_menu()
	await process_frame
	_check("Reflet : sortie propre", not gd.dev_run and not gd.nightmare_mode and gd.loop_count == 3)

	# --- Fichiers de sauvegarde STRICTEMENT inchangés ---
	for f in files:
		_check("%s inchangé" % f, _digest(f) == before[f])

	main.queue_free()
	print("FAILS: %d" % _fails)
	quit(1 if _fails > 0 else 0)

func _digest(path: String) -> String:
	if not FileAccess.file_exists(path):
		return "<absent>"
	return FileAccess.get_md5(path)

func _check(label: String, ok: bool) -> void:
	if ok:
		print("  OK   ", label)
	else:
		_fails += 1
		print("  FAIL ", label)
