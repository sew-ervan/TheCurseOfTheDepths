extends SceneTree
var _main: Node
var _f := 0
var _step := 0
func _initialize() -> void:
	get_root().size = Vector2i(1000, 760)
	get_root().content_scale_size = Vector2i(1000, 760)
	_main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(_main)
func _process(_d: float) -> bool:
	_f += 1
	if _f < 8: return false
	_f = 0
	match _step:
		0:
			_main.set("_settings_tab", 2); _main.call("_show_settings")
		1:
			get_root().get_texture().get_image().save_png("user://set_gameplay.png"); print("[preview] gameplay")
			_main.set("_settings_tab", 3); _main.call("_show_settings")
		2:
			get_root().get_texture().get_image().save_png("user://set_interface.png"); print("[preview] interface")
			quit(); return true
	_step += 1
	return false
