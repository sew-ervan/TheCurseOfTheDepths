extends SceneTree
## Vérification rapide du NEXT Mode (Phase 0) : la couche 3D s'active dans la salle du Roi Gobelin
## quand Rendu = NEXT, affiche des acteurs, et rend la main à l'OG (2D ré-affichée) quand on repasse
## en OG. Headless : le rendu n'est pas vu, seule la logique d'activation/synchronisation l'est.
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
	_check("couche NEXT créée (inerte)", stage != null and not stage._active)
	gd.render_mode = 0
	main._dev_cfg["world"] = 0
	main._dev_launch(true, false)
	for i in 40:
		await process_frame
	_check("OG : couche 3D inactive en salle du boss", not stage._active and main._current.visible)
	gd.render_mode = 1
	for i in 30:
		await process_frame
	_check("NEXT : couche 3D active dans la salle du Roi Gobelin", stage._active)
	_check("NEXT : 2D du monde masquée, simulation toujours là", is_instance_valid(main._current) and not main._current.visible)
	var kinds := {}
	for k in stage._actors:
		kinds[stage._actors[k].kind] = true
	_check("NEXT : acteurs héros + boss synchronisés (%s)" % str(kinds.keys()), kinds.has("player") and kinds.has("boss"))
	gd.render_mode = 0
	for i in 5:
		await process_frame
	_check("retour OG : couche libérée, 2D ré-affichée", not stage._active and main._current.visible and stage._vp == null)
	gd.render_mode = 0
	main._show_menu()
	await process_frame
	print("FAILS: %d" % _fails)
	quit()
func _check(l: String, ok: bool) -> void:
	if not ok: _fails += 1
	print("  ", "OK   " if ok else "FAIL ", l)
