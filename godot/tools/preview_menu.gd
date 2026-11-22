extends SceneTree
var _f := 0
var _out := "user://preview_menu.png"

func _sb(bg, border, bw, r):
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = border
	s.set_border_width_all(bw); s.set_corner_radius_all(r)
	s.content_margin_left = 16; s.content_margin_right = 16; s.content_margin_top = 8; s.content_margin_bottom = 8
	return s

func _btn(text: String, focused := false) -> Button:
	var b := Button.new(); b.text = text; b.custom_minimum_size = Vector2(380, 50)
	b.add_theme_font_size_override("font_size", 26)
	var BORDER = Color(0.30,0.30,0.37,0.75); var GOLD = Color(0.90,0.72,0.32); var GOLD_L = Color(1.0,0.88,0.5)
	b.add_theme_stylebox_override("normal", _sb(Color(0.15,0.14,0.19,0.95), BORDER, 2, 8))
	b.add_theme_stylebox_override("hover", _sb(Color(0.24,0.19,0.12,0.98), GOLD, 2, 8))
	b.add_theme_stylebox_override("focus", _sb(Color(0.24,0.19,0.12,0.98), GOLD, 2, 8))
	b.add_theme_color_override("font_color", Color(0.9,0.9,0.94))
	b.add_theme_color_override("font_hover_color", GOLD_L)
	b.add_theme_color_override("font_focus_color", GOLD_L)
	return b

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(a.size()):
		if a[i] == "--out" and i+1 < a.size(): _out = a[i+1]
	var root := get_root()
	root.content_scale_size = Vector2i(1280, 720)
	var tr := TextureRect.new(); tr.texture = load("res://assets/textures/menu_bg.png")
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; root.add_child(tr)
	var cc := CenterContainer.new(); cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(cc)
	var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_theme_constant_override("separation", 12); cc.add_child(v)
	var ttl := Label.new(); ttl.text = "THE CURSE OF THE DEPTHS"; ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ttl.add_theme_font_size_override("font_size", 56); ttl.add_theme_color_override("font_color", Color(1.0,0.88,0.5))
	ttl.add_theme_color_override("font_shadow_color", Color(0,0,0,0.6)); ttl.add_theme_constant_override("shadow_offset_x",2); ttl.add_theme_constant_override("shadow_offset_y",3)
	v.add_child(ttl)
	var tag := Label.new(); tag.text = "Brise la malédiction. Encore. Et encore."; tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 20); tag.add_theme_color_override("font_color", Color(0.72,0.66,0.58)); v.add_child(tag)
	var sp := Control.new(); sp.custom_minimum_size = Vector2(0,16); v.add_child(sp)
	var labels = ["Jouer", "Run quotidienne", "Multijoueur", "Classement", "Succès", "Paramètres", "Crédits", "Quitter"]
	for i in range(labels.size()):
		v.add_child(_btn(labels[i], i == 0))
	# focus visuel sur le 1er
	var first = v.get_child(3)
	if first is Button: (first as Button).grab_focus()

func _process(_d: float) -> bool:
	_f += 1
	if _f < 14: return false
	get_root().get_viewport().get_texture().get_image().save_png(_out)
	print("[preview] -> %s" % ProjectSettings.globalize_path(_out)); return true
