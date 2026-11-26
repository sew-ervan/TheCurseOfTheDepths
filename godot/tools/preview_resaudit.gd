extends SceneTree
var _main: Node
var _f := 0
var _step := 0
func _initialize() -> void:
	get_root().size = Vector2i(2560, 1080)   # ultrawide 21:9
	_main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(_main)
func _process(_d: float) -> bool:
	_f += 1
	if _f < 10: return false
	_f = 0
	match _step:
		0:
			_main.set("_settings_tab", 0); _main.call("_show_settings")
		1:
			get_root().get_texture().get_image().save_png("user://res_ultrawide.png")
			print("[res] ultrawide (settings) rendu, viewport=%s" % get_root().size)
			# 16:10
			get_root().size = Vector2i(1680, 1050)
			_main.call("_show_menu")
		2, 3: pass
		4:
			get_root().get_texture().get_image().save_png("user://res_1610.png")
			print("[res] 16:10 (menu) rendu")
			quit(); return true
	_step += 1
	return false
