extends SceneTree
var _main: Node
var _f := 0
var _step := 0
func _initialize() -> void:
	get_root().size = Vector2i(1000, 760)
	get_root().content_scale_size = Vector2i(1000, 760)
	var gd = get_root().get_node_or_null("GameData")
	gd.discover_lore("world_0"); gd.discover_lore("boss_0"); gd.discover_lore("world_1")
	_main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(_main)
func _process(_d: float) -> bool:
	_f += 1
	if _f < 8: return false
	_f = 0
	match _step:
		0: _main.call("_show_codex")
		1:
			get_root().get_texture().get_image().save_png("user://codex.png")
			var gd = get_root().get_node_or_null("GameData")
			print("[codex] rendu ; découverts=%d/%d" % [gd.found_lore.size(), gd.LORE_FRAGMENTS.size()])
			quit(); return true
	_step += 1
	return false
