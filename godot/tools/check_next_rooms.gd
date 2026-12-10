extends SceneTree
## NEXT Phase 2 (salles normales) — vérification de LOGIQUE (headless, rendu non vu) :
## - salle de départ / salle normale : la 3D s'active, décor construit (murs avec portes, herses) ;
## - changement de salle : décor reconstruit (nouvel identifiant), pas de fuite de l'ancien ;
## - contenu dynamique suivi : butin ajouté puis ramassé (retiré), coffre ouvert, herses levées ;
## - salle non représentable (boutique) : repli OG (2D affichée, couche 3D inactive) ;
## - retour OG : tout libéré. La simulation n'est jamais modifiée par le rendu.
var _fails := 0
func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	var stage = null
	for c in main.get_children():
		if c.get_script() != null and str(c.get_script().resource_path).ends_with("NextStage.gd"):
			stage = c
	main._dev_cfg["world"] = 0
	main._dev_launch(false, false)
	gd.render_mode = 1
	for i in 30:
		await process_frame
	var w = main._current
	_check("salle de départ : couche 3D active", stage._active and stage._room3d != null)
	_check("salle de départ : 2D masquée", not w.visible)
	# Une salle NORMALE (ennemis, herses fermées, piliers/pièges possibles).
	var normal := {}
	for r in w._world:
		if int(r.type) == 0 and not r.get("cleared", false):
			normal = r
			break
	_check("une salle normale existe dans le monde généré", not normal.is_empty())
	var first_id: int = stage._room_id
	w._load_room(Vector2i(normal.gx, normal.gy), gd.ROOM_SIZE * 0.5)
	for i in 10:
		await process_frame
	var room = w._room
	_check("changement de salle : décor reconstruit", stage._active and stage._room_id == room.get_instance_id() and stage._room_id != first_id)
	_check("salle normale : herses fermées en 3D", stage._room3d._gates.size() > 0 and stage._room3d._gates[0].visible)
	var kinds := {}
	for k in stage._actors:
		kinds[stage._actors[k].kind] = true
	_check("salle normale : héros + ennemis rendus (%s)" % str(kinds.keys()), kinds.has("player") and kinds.has("enemy"))
	# Butin : apparition puis ramassage (suivi dynamique).
	var n0: int = stage._room3d._props.size()
	room._spawn_pickup(gd.ROOM_SIZE * 0.5 + Vector2(200, 0), "gold", 3)
	for i in 3:
		await process_frame
	_check("butin apparu en 3D", stage._room3d._props.size() == n0 + 1)
	var pk = room._pickups.pop_back()
	pk.node.queue_free()
	for i in 3:
		await process_frame
	_check("butin ramassé : retiré de la 3D", stage._room3d._props.size() == n0)
	# Coffre : ouverture suivie (couvercle qui pivote).
	room._spawn_chest()
	for i in 2:
		await process_frame
	room._chests[-1].opened = true
	for i in 30:
		await process_frame
	var ck: String = "k_%d" % room._chests[-1].node.get_instance_id()
	_check("coffre ouvert : couvercle relevé en 3D", stage._room3d._props.has(ck) and stage._room3d._props[ck].get_node("lid").rotation.x < -1.0)
	# Nettoyage : herses levées, seuils verts.
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	await process_frame
	room._check_cleared()
	for i in 3:
		await process_frame
	_check("salle nettoyée : herses levées, seuils verts", not stage._room3d._gates[0].visible and stage._room3d._thresholds[0].visible)
	# Boutique : contenu non représentable -> repli OG.
	var shop := {}
	for r in w._world:
		if int(r.type) == 3:
			shop = r
	if not shop.is_empty():
		w._load_room(Vector2i(shop.gx, shop.gy), gd.ROOM_SIZE * 0.5)
		for i in 6:
			await process_frame
		_check("boutique : repli OG (3D inactive, 2D visible)", not stage._active and w.visible)
	else:
		print("  (pas de boutique dans ce monde : test de repli sauté)")
	gd.render_mode = 0
	for i in 3:
		await process_frame
	_check("retour OG : couche libérée", not stage._active and stage._vp == null and w.visible)
	main._show_menu()
	await process_frame
	print("FAILS: %d" % _fails)
	quit()
func _check(l: String, ok: bool) -> void:
	if not ok: _fails += 1
	print("  ", "OK   " if ok else "FAIL ", l)
