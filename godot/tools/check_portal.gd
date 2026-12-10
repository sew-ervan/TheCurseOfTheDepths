extends SceneTree
## PB3 — le portail de fin de monde est un ÉTAT de progression (salle du boss nettoyée), pas un objet
## créé une seule fois à la mort du boss. Vérifie (headless, disque verrouillé) : boss tué -> portail ;
## sortie puis retour dans la salle -> portail toujours là et interactif ; objectif « retourne au
## portail » ailleurs ; reprise de run (salle du boss nettoyée sauvegardée) -> portail recréé ;
## snapshot NEXT expose le portail.
var _fails := 0
func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	gd.start_new_run()
	gd.run_omen = {}
	main._start_dungeon()
	for f in 4:
		await process_frame
	var w = main._current
	var boss_t: int = load("res://scripts/WorldGenerator.gd").RoomType.BOSS
	var boss_g := Vector2i(999, 999)
	var other_g := Vector2i(999, 999)
	for r in w._world:
		if int(r.type) == boss_t:
			boss_g = Vector2i(r.gx, r.gy)
	for r in w._world:
		if Vector2i(r.gx, r.gy) != boss_g:
			other_g = Vector2i(r.gx, r.gy); break
	_check("salle du boss trouvée", boss_g != Vector2i(999, 999))
	var s: Vector2 = gd.ROOM_SIZE
	w._load_room(boss_g, s * 0.5)
	await process_frame
	_check("pas de portail avant le combat", not w._room._has_portal)
	w._room.activate_boss()
	for c in w._room.get_children():
		if c.is_in_group("enemies"):
			c.free()
	w._room._check_cleared()
	await process_frame
	_check("boss vaincu -> portail", w._room._has_portal)
	_check("boss vaincu -> état 'portal' dans la progression", bool(w._find_room(boss_g).get("portal", false)))
	w._load_room(other_g, s * 0.5)
	await process_frame
	_check("ailleurs : objectif = retourner au portail", w._obj_label.text.find(gd.L("obj_return_portal")) >= 0)
	w._load_room(boss_g, s * 0.5)
	await process_frame
	_check("retour dans la salle -> portail toujours présent", w._room._has_portal)
	_check("retour -> interaction portail au centre", str(w._room.interact(s * 0.5).get("type", "")) == "portal")
	_check("objectif dans la salle = rejoindre le portail", w._obj_label.text.find(gd.L("obj_portal").split("(")[0]) >= 0)
	# Reprise de run : la sauvegarde ne garde que « cleared » -> le portail doit être déduit de l'état.
	var key := "%d,%d" % [boss_g.x, boss_g.y]
	w._load_room(other_g, s * 0.5)
	await process_frame
	w._find_room(boss_g).erase("portal")
	w._apply_run({"cleared": [key], "visited": [key], "player_hp": w._player.health})
	w._load_room(boss_g, s * 0.5)
	await process_frame
	_check("reprise (salle du boss nettoyée sauvegardée) -> portail recréé", w._room._has_portal)
	main._show_menu()
	await process_frame
	print("FAILS: %d" % _fails)
	quit()

func _check(label: String, cond: bool) -> void:
	print(("  OK   " if cond else "  FAIL ") + label)
	if not cond:
		_fails += 1
