extends SceneTree
var _f := 0
var _out := "user://preview_ach.png"
var gd

func _row(id: String) -> Control:
	var done: bool = gd.has_achievement(id)
	var hidden: bool = gd.ach_is_hidden(id) and not done
	var row := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14,0.12,0.08,0.9) if done else Color(0.10,0.10,0.13,0.75)
	sb.border_color = Color(0.85,0.68,0.3,0.9) if done else Color(0.3,0.3,0.36,0.5)
	sb.set_border_width_all(2); sb.set_corner_radius_all(6)
	sb.content_margin_left = 10; sb.content_margin_right = 10; sb.content_margin_top = 5; sb.content_margin_bottom = 5
	row.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 10)
	var icon := Label.new(); icon.text = "T" if done else ("?" if hidden else "L"); icon.add_theme_font_size_override("font_size", 22); hb.add_child(icon)
	var col := VBoxContainer.new(); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nl := Label.new(); var nm: String = ("???" if hidden else gd.ach_name(id))
	var t: String = gd.title_text(id)
	if done and t != "": nm += "   * " + t
	nl.text = nm; nl.add_theme_font_size_override("font_size", 18)
	nl.add_theme_color_override("font_color", Color(0.98,0.88,0.55) if done else Color(0.85,0.85,0.9)); col.add_child(nl)
	var dl := Label.new(); dl.text = ("Succes cache" if hidden else gd.ach_desc(id)); dl.add_theme_font_size_override("font_size", 14)
	dl.add_theme_color_override("font_color", Color(0.65,0.65,0.72)); col.add_child(dl)
	if not done and not hidden:
		var pr = gd.ach_progress(id)
		if int(pr[1]) > 1:
			var bar := ProgressBar.new(); bar.max_value = pr[1]; bar.value = pr[0]; bar.show_percentage = false
			bar.custom_minimum_size = Vector2(0, 10); col.add_child(bar)
			var fr := Label.new(); fr.text = "%d / %d" % [pr[0], pr[1]]; fr.add_theme_font_size_override("font_size", 12)
			fr.add_theme_color_override("font_color", Color(0.6,0.6,0.68)); col.add_child(fr)
	hb.add_child(col); row.add_child(hb)
	return row

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(a.size()):
		if a[i] == "--out" and i+1 < a.size(): _out = a[i+1]
	gd = load("res://autoload/GameData.gd").new()
	gd.load_ach_catalog()
	gd.achievements = {"first_blood": true, "boss_slayer": true, "try_knight": true, "deep_diver": true, "combo_10": true}
	gd.meta_stats = {"total_kills": 340, "chests_opened": 12, "bosses_beaten": 1, "classes_played": 1, "relics_collected": 7, "gold_total": 210, "max_combo_ever": 12}
	gd.run_stats = {}
	var root := get_root()
	var bg := ColorRect.new(); bg.color = Color(0.06,0.05,0.08,1); bg.size = Vector2(1000,720); root.add_child(bg)
	var v := VBoxContainer.new(); v.position = Vector2(50,20); v.custom_minimum_size = Vector2(900,0); v.add_theme_constant_override("separation",6); root.add_child(v)
	var ttl := Label.new(); ttl.text = "Succès   5 / 48"; ttl.add_theme_font_size_override("font_size",32); ttl.add_theme_color_override("font_color", Color(0.95,0.82,0.45)); v.add_child(ttl)
	# montre 2 catégories (progression, combat) pour l'aperçu
	for c in ["progression", "combat"]:
		var hdr := Label.new(); hdr.text = "  " + c.capitalize(); hdr.add_theme_font_size_override("font_size",21); hdr.add_theme_color_override("font_color", Color(0.6,0.78,0.95)); v.add_child(hdr)
		var cnt := 0
		for id in gd.ach_order:
			if gd.ach_category(id) == c:
				v.add_child(_row(id)); cnt += 1
				if cnt >= 5: break

func _process(_d: float) -> bool:
	_f += 1
	if _f < 12: return false
	get_root().get_viewport().get_texture().get_image().save_png(_out)
	print("[preview] -> %s" % ProjectSettings.globalize_path(_out)); return true
