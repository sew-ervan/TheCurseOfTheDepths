extends SceneTree
var _main: Node
var _fc: Node
var _f := 0
var _step := 0
var _url := "http://127.0.0.1:8099"
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: _url = a[0]
	get_root().size = Vector2i(1000, 740)
	get_root().content_scale_size = Vector2i(1000, 740)
	_main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(_main)
	_fc = get_root().get_node_or_null("FriendsClient")
	_fc.set_server("")   # force l'état « non configuré » au départ
func _process(_d: float) -> bool:
	_f += 1
	if _f < 6: return false
	_f = 0
	match _step:
		0:
			_main.call("_show_friends", true)
		1:
			get_root().get_texture().get_image().save_png("user://friends_setup.png")
			print("[friends] setup rendu")
			_fc.set_server(_url); _fc.register("Moi")
		2, 3, 4, 5:
			if _fc.my_code != "":
				_fc.refresh(); _step = 10
		10, 11:
			if not _fc.last_state.is_empty():
				_main.call("_show_friends", false)
				_step = 20
		20:
			get_root().get_texture().get_image().save_png("user://friends_connected.png")
			print("[friends] connecté rendu: code=%s status_ok=%s" % [_fc.my_code, not _fc.last_state.is_empty()])
			quit(); return true
	if _step < 10: _step += 1
	elif _step < 20 and _step >= 11: _step += 1
	return false
