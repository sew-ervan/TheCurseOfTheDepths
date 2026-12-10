extends SceneTree
## Vérification STATIQUE : compile les scripts du jeu (erreurs de parse/typage) et instancie Main
## quelques frames (erreurs d'initialisation). N'exécute aucun scénario de jeu. Écritures bloquées
## par GameData.sandbox (auto en --script).
func _initialize() -> void:
	await process_frame
	var bad := 0
	var dirs := ["res://scripts", "res://scripts/next", "res://scripts/mobile", "res://autoload"]
	for d in dirs:
		var da := DirAccess.open(d)
		if da == null:
			continue
		for f in da.get_files():
			if not f.ends_with(".gd"):
				continue
			var s = load(d + "/" + f)
			if s == null or not s.can_instantiate():
				bad += 1
				print("  KO  ", d, "/", f)
	print("scripts KO: ", bad)
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	for i in 20:
		await process_frame
	print("Main OK ; enfants tactile/NEXT: ", main.get_children().filter(func(c): return c is CanvasLayer).size())
	print("FAILS: %d" % bad)
	quit()
