extends SceneTree
var _f := 0
var _out := "user://preview_padfamilies.png"
func _initialize() -> void:
	for i in range(OS.get_cmdline_user_args().size()):
		if OS.get_cmdline_user_args()[i] == "--out": _out = OS.get_cmdline_user_args()[i+1]
	get_root().size = Vector2i(900, 360)
	var gd = get_root().get_node_or_null("GameData")
	var bg := ColorRect.new(); bg.color = Color(0.08,0.07,0.1,1); bg.size = Vector2(900,360); get_root().add_child(bg)
	var v := VBoxContainer.new(); v.position = Vector2(30, 20); v.add_theme_constant_override("separation", 10); get_root().add_child(v)
	var buttons := [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y,
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER,
		JOY_BUTTON_BACK, JOY_BUTTON_START, JOY_BUTTON_GUIDE]
	for fam in ["xbox", "ps", "nintendo"]:
		gd.gamepad_icon_override = fam
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 14)
		var fl := Label.new(); fl.text = fam.to_upper(); fl.custom_minimum_size = Vector2(110,0)
		fl.add_theme_font_size_override("font_size", 22); fl.add_theme_color_override("font_color", gd.gamepad_family_color(fam))
		h.add_child(fl)
		for b in buttons:
			var cell := VBoxContainer.new(); cell.custom_minimum_size = Vector2(64, 0); cell.alignment = BoxContainer.ALIGNMENT_CENTER
			var ic := TextureRect.new(); ic.custom_minimum_size = Vector2(44,44); ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.texture = gd.joy_button_icon(b)
			cell.add_child(ic)
			var tl := Label.new(); tl.text = gd.joy_button_label(b); tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tl.add_theme_font_size_override("font_size", 16); tl.add_theme_color_override("font_color", Color(0.85,0.85,0.92))
			cell.add_child(tl)
			h.add_child(cell)
		v.add_child(h)
	gd.gamepad_icon_override = "auto"
func _process(_d: float) -> bool:
	_f += 1
	if _f < 12: return false
	get_root().get_texture().get_image().save_png(_out)
	print("[preview] -> %s" % ProjectSettings.globalize_path(_out))
	quit(); return true
