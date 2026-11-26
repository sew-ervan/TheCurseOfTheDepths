extends SceneTree
var _world: Node
var _f := 0
var _step := 0
func _initialize() -> void:
	get_root().size = Vector2i(1280, 720)
	get_root().content_scale_size = Vector2i(1280, 720)
	var gd = get_root().get_node_or_null("GameData")
	gd.selected_class = 0
	gd.reset_run_stats()
	gd.run_seed = 12345
	_world = load("res://scenes/World.tscn").instantiate()
	get_root().add_child(_world)
func _process(_d: float) -> bool:
	_f += 1
	if _f < 12: return false
	_f = 0
	match _step:
		0:
			_world.call("_boss_say", "Le Roi Liche", "La mort n'est qu'une porte. Je la tiens ouverte pour toi.")
		1, 2: pass
		3:
			get_root().get_texture().get_image().save_png("user://bossdlg.png")
			print("[bossdlg] rendu")
			quit(); return true
	_step += 1
	return false
