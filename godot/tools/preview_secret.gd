extends SceneTree
var _main: Node
var _secret: Node
var _step := 0
var _f := 0
func _initialize() -> void:
	get_root().size = Vector2i(1100, 720)
	get_root().content_scale_size = Vector2i(1100, 720)
	_main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(_main)
	_secret = get_root().get_node_or_null("Secret")

func _process(_d: float) -> bool:
	_f += 1
	if _f < 10: return false
	_f = 0
	match _step:
		0:
			_secret.unlocked = true
			_main.call("_show_secret")
		1:
			get_root().get_texture().get_image().save_png("user://lab_screen.png")
			print("[preview] lab_screen.png")
			# Active des effets visuels puis affiche le menu (fond illustré) pour voir le post-traitement.
			_secret.set_val("inverted", false)
			_secret.set_val("chroma", 55.0)
			_secret.set_val("wobble", 45.0)
			_secret.set_val("rainbow", 80.0)
			_main.call("_show_menu")
		2: pass  # laisse le shader s'appliquer + le hue avancer
		3: pass
		4:
			get_root().get_texture().get_image().save_png("user://lab_effects.png")
			print("[preview] lab_effects.png")
			quit()
			return true
	_step += 1
	return false
