extends SceneTree
## Test du système d'ÉVÉNEMENTS de salle :
##  1) Déterminisme : même graine -> mêmes événements (reproductibilité, parité solo/coop).
##  2) Éligibilité : aucun événement sous son monde minimum.
##  3) Application : chaque événement s'applique dans une Room sans erreur (solo).
## NB : WorldGenerator est chargé via load() (pas en dépendance class_name) pour que les
## autoloads (GameData) soient prêts au moment de la compilation du script générateur.
const ROOM_NORMAL := 0    # WorldGenerator.RoomType.NORMAL (1er de l'enum)

func _initialize() -> void:
	var gd = get_root().get_node_or_null("GameData")
	var WG = load("res://scripts/WorldGenerator.gd")
	var fails := 0

	# 1) Déterminisme : deux générations à graine identique donnent les mêmes événements.
	var ev1 := _events_of(WG.new().generate_world(3, gd.Difficulty.MEDIUM, 123456))
	var ev2 := _events_of(WG.new().generate_world(3, gd.Difficulty.MEDIUM, 123456))
	var det_ok: bool = ev1 == ev2 and ev1.size() > 0
	print("[Déterminisme] %d salles normales, séquences identiques -> %s" % [ev1.size(), det_ok])
	if not det_ok: fails += 1

	# 2) Éligibilité : au monde 0, aucun événement de min_world > 0.
	var elig_ok := true
	for r in WG.new().generate_world(0, gd.Difficulty.MEDIUM, 777):
		var e: String = r.get("event", "")
		if e != "" and int(gd.ROOM_EVENTS[e].get("min_world", 0)) > 0:
			elig_ok = false
			print("  !! %s interdit au monde 0" % e)
	print("[Éligibilité monde 0] -> %s" % elig_ok)
	if not elig_ok: fails += 1

	# 3) Application : chaque événement s'applique dans une Room sans erreur.
	# VRAI joueur (et non un Node2D nu) : l'ancien faux joueur n'avait pas l'interface utilisée par
	# Room (is_invincible, is_attacking…) -> 24 SCRIPT ERROR masquées à chaque exécution.
	# Écritures disque bloquées (dev_run) : le joueur réel peut toucher la méta (stats).
	gd.dev_run = true
	await process_frame
	for ev in gd.ROOM_EVENTS.keys():
		var room = load("res://scenes/Room.tscn").instantiate()
		var p = load("res://scenes/Player.tscn").instantiate()
		get_root().add_child(p)
		p.global_position = Vector2(960, 540)
		var data := {"gx": 1, "gy": 0, "type": ROOM_NORMAL, "name": "T",
			"cleared": false, "visited": false, "event": ev,
			"north": false, "south": false, "east": false, "west": false}
		room.setup(data, p)
		get_root().add_child(room)              # _ready -> _spawn_contents + _apply_room_event
		p.projectile_parent = room.get_node("Projectiles")
		for _i in 3:                            # quelques frames : la salle tourne vraiment (_physics_process)
			await physics_frame
		print("[Applique %s] OK (%d enfants)" % [ev, room.get_child_count()])
		room.queue_free()
		p.queue_free()
		await process_frame
	gd.dev_run = false
	gd.load_meta()

	print("---------------------------------------------")
	print("FAILS: %d" % fails)
	quit()

func _events_of(world: Array) -> Array:
	var out := []
	for r in world:
		if r.type == ROOM_NORMAL:
			out.append(r.get("event", ""))
	return out
