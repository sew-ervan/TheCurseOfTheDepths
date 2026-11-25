extends SceneTree
var _main: Node
var _f := 0
var _step := 0
func _initialize() -> void:
	get_root().size = Vector2i(1280, 720)
	get_root().content_scale_size = Vector2i(1280, 720)
	_main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(_main)
func _process(_d: float) -> bool:
	_f += 1
	if _f < 10: return false
	_f = 0
	match _step:
		0:
			var nm = get_root().get_node_or_null("NetManager")
			nm.host_game()
			# ajoute deux coéquipiers fictifs (classes/états/titres variés)
			nm.peers[2] = {"name": "Kael", "class": 2, "ready": true, "code": "", "score": 0, "loop": 0, "title": "Le Brave"}
			nm.peers[3] = {"name": "Mira", "class": 4, "ready": false, "code": "", "score": 0, "loop": 0, "title": ""}
			_main.call("_show_lobby")
		1, 2: pass   # laisse les anims/braises démarrer
		3:
			get_root().get_texture().get_image().save_png("user://lobby_live.png")
			print("[lobby] rendu")
			quit(); return true
	_step += 1
	return false
