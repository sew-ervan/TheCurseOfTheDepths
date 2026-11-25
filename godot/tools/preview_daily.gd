extends SceneTree
var _main: Node
var _gd: Node
var _f := 0
var _step := 0
func _initialize() -> void:
	get_root().size = Vector2i(1000, 740)
	get_root().content_scale_size = Vector2i(1000, 740)
	_main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(_main)
	_gd = get_root().get_node_or_null("GameData")
func _process(_d: float) -> bool:
	_f += 1
	if _f < 8: return false
	_f = 0
	match _step:
		0:
			var c = _gd.daily_config()
			print("[daily] config=%s" % c)
			print("[daily] catalogue=%d jours, objectif='%s'" % [_gd.daily_days, _gd.daily_objective()])
			_main.call("_start_daily")
		1:
			get_root().get_texture().get_image().save_png("user://daily_briefing.png")
			print("[daily] briefing rendu")
			var c = _gd.daily_config()
			_main.call("_begin_daily", c)
		2:
			var cur = _main.get("_current")
			var is_world = cur != null and String(cur.get_script().resource_path).ends_with("World.gd")
			print("[daily] lancé: World=%s classe_imposée=%d mods_imposés=%s" % [is_world, _gd.selected_class, _gd.daily_mods])
			print("[daily] has_ng_mod(mod0)=%s (effet gameplay actif)" % (_gd.has_ng_mod(_gd.daily_mods[0]) if _gd.daily_mods.size() > 0 else "n/a"))
			quit(); return true
	_step += 1
	return false
