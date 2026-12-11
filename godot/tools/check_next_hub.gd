extends SceneTree
## NEXT Phase 3 (hub) — vérification de LOGIQUE (headless, rendu non vu) :
## - hub en NEXT : couche 3D active, 2D masquée, HUD du hub (indications/panneau) TOUJOURS visible ;
## - 6 statues de classe 3D ; anneau sur la classe choisie ; changement de classe -> héros reconstruit ;
## - porte proche -> halo vert renforcé ; achat à la forge -> gerbe d'étincelles ;
## - entrée au donjon : le hub 3D est libéré, la salle de départ prend le relais ; retour OG : libéré.
## État modifié pour le test (classe, éclats) restauré ; GameData.sandbox bloque toute écriture disque.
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
	var old_cls: int = gd.selected_class
	var old_shards: int = gd.meta_shards
	main._start_hub(1)
	gd.render_mode = 1
	for i in 20:
		await process_frame
	var hub = main._current
	_check("hub : couche 3D active (décor du hub construit)", stage._active and stage._hub3d != null)
	_check("hub : 2D masquée", not hub.visible)
	var hud_ok := true
	for c in hub.get_children():
		if c is CanvasLayer and not c.visible:
			hud_ok = false
	_check("hub : HUD (indications, panneau de classe) toujours visible", hud_ok)
	var h3 = stage._hub3d
	_check("hub : 6 statues de classe en 3D", h3._statues.size() == gd.CLASS_COUNT)
	var lit := []
	for st in h3._statues:
		if st.ring.visible:
			lit.append(st.cls)
	_check("anneau allumé sur la classe choisie (%s)" % str(lit), gd.selected_class in lit)
	# Changement de classe (comme l'interaction à une statue) -> héros 3D reconstruit.
	var new_cls: int = (old_cls + 2) % int(gd.CLASS_COUNT)
	gd.selected_class = new_cls
	hub._player._apply_class_stats()
	for i in 4:
		await process_frame
	var hero_cls := -1
	for k in stage._actors:
		var a = stage._actors[k]
		if is_instance_valid(a) and a.kind == "player" and not a.is_queued_for_deletion():
			hero_cls = int(a.get_meta("cls", -1)) / 1000   # classe x 1000 + arme x 10 + bouclier
	_check("changement de classe : héros 3D reconstruit (classe %d)" % hero_cls, hero_cls == new_cls)
	# Porte proche -> halo renforcé.
	hub._player.global_position = hub._door_rect.get_center()
	for i in 3:
		await process_frame
	_check("porte proche : halo vert renforcé", (h3._door_glow.material_override as StandardMaterial3D).albedo_color.a > 0.35)
	# Achat à la forge (signature de progression changée) -> étincelles.
	h3._sparks.emitting = false
	gd.meta_shards += 1
	for i in 3:
		await process_frame
	_check("achat à la forge : gerbe d'étincelles", h3._sparks.emitting)
	# Entrée au donjon : la salle de départ prend le relais.
	hub.enter_dungeon.emit()
	for i in 25:
		await process_frame
	_check("donjon : hub 3D libéré, salle de départ en 3D", stage._active and stage._hub3d == null and stage._room3d != null and not stage._hub_mode)
	gd.render_mode = 0
	for i in 3:
		await process_frame
	_check("retour OG : couche libérée", not stage._active)
	gd.selected_class = old_cls
	gd.meta_shards = old_shards
	print("FAILS: %d" % _fails)
	quit()

func _check(label: String, ok: bool) -> void:
	print(("  OK   " if ok else "  FAIL ") + label)
	if not ok:
		_fails += 1
