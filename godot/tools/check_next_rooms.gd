extends SceneTree
## NEXT Phase 2 (salles normales) — vérification de LOGIQUE (headless, rendu non vu) :
## - salle de départ / salle normale : la 3D s'active, décor construit (murs avec portes, herses) ;
## - changement de salle : décor reconstruit (nouvel identifiant), pas de fuite de l'ancien ;
## - contenu dynamique suivi : butin ajouté puis ramassé (retiré), coffre ouvert, herses levées ;
## - interactifs : piédestal + énigme, autel, portail, boutique (marchand + casino) suivis en 3D ;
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
	# Appels de dessin : une seule carte d'ombre, barreaux et pointes en lots (tools/bench_draws.gd).
	var suns: Array = stage._root3d.find_children("*", "DirectionalLight3D", true, false).filter(func(l): return l.shadow_enabled)
	_check("soleil : une seule carte d'ombre", suns.all(func(l): return l.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL))
	var gate: Node3D = stage._room3d._gates[0]
	_check("herse : barreaux en un lot", gate.find_children("*", "MultiMeshInstance3D", true, false).size() == 1 and gate.get_child_count() <= 2)
	var grid := Node3D.new()
	stage._room3d.add_child(grid)
	stage._room3d._spike_grid(grid, [Vector3.ZERO, Vector3(2, 0, 2)], StandardMaterial3D.new(), 0.0)
	var pts := 0
	for l in grid.get_children():
		pts += l.multimesh.instance_count if l is MultiMeshInstance3D else 1
	_check("grille de pics : 98 pièces en %d lots" % grid.get_child_count(), pts == 98 and grid.get_child_count() <= 4)
	grid.free()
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
	# Interactifs (fin de Phase 2) dans la salle courante : piédestal + énigme, autel, portail.
	room._spawn_relic_pedestal()
	if not room._pz_active:
		room._build_puzzle()
	room._spawn_devil_altar()
	for i in 3:
		await process_frame
	var r3 = stage._room3d
	_check("piédestal 3D : relique grisée tant que l'énigme est active", r3._pedestal != null and (r3._pedestal.get_node("relic").get_child(0).material_override as StandardMaterial3D).emission_energy_multiplier < 1.0)
	_check("énigme : 3 dalles en 3D", r3._pads.size() == 3)
	# La démonstration allume les dalles d'elle-même : on compare la 3D à la simulation, dalle par dalle.
	# À la bascule, la 3D peut lire la simulation juste avant qu'elle change : une image de retard est admise,
	# deux de suite sont un vrai désaccord.
	var gap := [0, 0, 0]
	var worst := 0
	var flips := 0
	var prev := [false, false, false]
	for f in 90:
		await process_frame
		for i in 3:
			var lit_sim: bool = room._pz_pads[i].node.color == room._pz_pads[i].base
			var lit_3d: bool = (r3._pads[i].material_override as StandardMaterial3D).emission_energy_multiplier > 1.0
			gap[i] = gap[i] + 1 if lit_sim != lit_3d and f > 0 else 0
			worst = maxi(worst, gap[i])
			if f > 0 and lit_sim != prev[i]:
				flips += 1
			prev[i] = lit_sim
	print("  dalles : %d bascules, désaccord le plus long %d image(s)" % [flips, worst])
	_check("énigme : chaque dalle allumée/éteinte comme en simulation (90 images, au plus une de retard)", worst <= 1)
	room._pedestal.used = true
	room._altar.used = true
	await process_frame
	await process_frame
	_check("relique prise : disparaît ; pacte scellé : bougies éteintes", not r3._pedestal.get_node("relic").visible and not r3._altar.get_node("flame0").visible)
	room._spawn_exit_portal()
	await process_frame
	await process_frame
	_check("portail de sortie apparu en 3D (la salle RESTE en 3D)", stage._active and r3._portal != null)
	# Boutique : marchand + casino désormais modélisés -> reste en 3D.
	var shop := {}
	for r in w._world:
		if int(r.type) == 3:
			shop = r
	if not shop.is_empty():
		w._load_room(Vector2i(shop.gx, shop.gy), gd.ROOM_SIZE * 0.5)
		for i in 6:
			await process_frame
		_check("boutique : rendue en 3D (marchand + casino), plus de repli OG", stage._active and not w.visible and stage._room3d != null and stage._room3d.get_child_count() > 10)
	else:
		print("  (pas de boutique dans ce monde : test sauté)")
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
