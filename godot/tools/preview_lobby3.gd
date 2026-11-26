extends SceneTree
var _main: Node
var _nm: Node
var _f := 0
var _step := 0
func _initialize() -> void:
	get_root().size = Vector2i(1280, 720)
	get_root().content_scale_size = Vector2i(1280, 720)
	_main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(_main)
	_nm = get_root().get_node_or_null("NetManager")
func _process(_d: float) -> bool:
	_f += 1
	if _f < 10: return false
	_f = 0
	match _step:
		0:
			_nm.host_game()
			_nm.peers[2] = {"name": "Kael", "class": 2, "ready": true, "code": "", "score": 0, "loop": 0, "title": "Le Brave"}
			_nm.peers[3] = {"name": "Mira", "class": 4, "ready": false, "code": "", "score": 0, "loop": 0, "title": ""}
			_nm.peers[4] = {"name": "Thorne", "class": 5, "ready": true, "code": "", "score": 0, "loop": 0, "title": "Gardien"}
			_main.call("_show_lobby")
		1, 2: pass
		3:
			_main.call("_play_lobby_emote", 2, 1)   # Kael fait « GG »
			_main.call("_play_lobby_emote", 1, 0)   # hôte fait « Salut ! »
		4:
			get_root().get_texture().get_image().save_png("user://lobby_emote.png")
			print("[lobby] 4 joueurs + emotes rendu")
			quit(); return true
	_step += 1
	return false
