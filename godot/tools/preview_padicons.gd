extends SceneTree
var _f := 0
var _out := "user://preview_padicons.png"
func _sb(bg,bc): var s := StyleBoxFlat.new(); s.bg_color=bg; s.border_color=bc; s.set_border_width_all(2); s.set_corner_radius_all(8); s.content_margin_left=12; s.content_margin_right=12; s.content_margin_top=6; s.content_margin_bottom=6; return s
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(a.size()):
		if a[i]=="--out" and i+1<a.size(): _out=a[i+1]
	var root := get_root()
	var bg := ColorRect.new(); bg.color=Color(0.08,0.07,0.1,1); bg.size=Vector2(900,520); root.add_child(bg)
	var v := VBoxContainer.new(); v.position=Vector2(60,40); v.add_theme_constant_override("separation",10); root.add_child(v)
	var ttl := Label.new(); ttl.text="Remap manette — icônes de boutons"; ttl.add_theme_font_size_override("font_size",26); ttl.add_theme_color_override("font_color",Color(1,0.88,0.5)); v.add_child(ttl)
	var rows = [["Attaque","btn_a"],["Esquive","btn_b"],["Interagir","btn_x"],["Objet actif","btn_y"],["Bombe","btn_lb"],["Carte","btn_rb"],["Haut","dpad_up"],["Pause","btn_start"]]
	for r in rows:
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation",24)
		var l := Label.new(); l.text=r[0]; l.custom_minimum_size=Vector2(200,0); l.add_theme_font_size_override("font_size",21); h.add_child(l)
		var b := Button.new(); b.custom_minimum_size=Vector2(160,46); b.icon=load("res://assets/ui/gamepad/%s.png" % r[1]); b.expand_icon=false
		b.add_theme_stylebox_override("normal", _sb(Color(0.15,0.14,0.19,0.95),Color(0.3,0.3,0.37,0.75)))
		h.add_child(b); v.add_child(h)
func _process(_d: float) -> bool:
	_f += 1
	if _f<12: return false
	get_root().get_viewport().get_texture().get_image().save_png(_out)
	print("[preview] -> %s" % ProjectSettings.globalize_path(_out)); return true
