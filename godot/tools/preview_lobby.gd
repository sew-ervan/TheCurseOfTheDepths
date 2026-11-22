extends SceneTree
## Aperçu du rang de skins du lobby : un emplacement par joueur (classes variées), espacement
## régulier, tailles de cellule normalisées. Rend un PNG puis quitte.
##   godot --path <projet> --script res://tools/preview_lobby.gd -- --out <png>

var _frames := 0
var _out := "user://preview_lobby.png"

func _slot(root, gd, class_idx: int, pname: String, ready: bool, x: float) -> void:
	# panneau bordé (vert si prêt)
	var pan := ColorRect.new(); pan.color = Color(0.11,0.10,0.15,0.92); pan.position = Vector2(x-6, 172); pan.size = Vector2(162, 206); root.add_child(pan)
	var bd := ColorRect.new(); bd.color = (Color(0.45,0.85,0.5) if ready else Color(0.42,0.4,0.32)); bd.position = Vector2(x-6,172); bd.size = Vector2(162,3); root.add_child(bd)
	var box := ColorRect.new(); box.color = Color(1,1,1,0.04)
	box.position = Vector2(x, 180); box.size = Vector2(150, 150); root.add_child(box)
	var set_name = gd.class_char_set(class_idx)
	if gd.has_char_set(set_name):
		var frames = gd.build_char_frames(set_name)
		if frames != null:
			var a := AnimatedSprite2D.new()
			a.sprite_frames = frames; a.animation = "idle"; a.play("idle"); a.centered = false
			var ft = frames.get_frame_texture("idle", 0)
			if ft != null:
				var img = ft.get_image()
				var used = img.get_used_rect()
				var bh = max(1.0, float(used.size.y))
				var sc = 112.0 / bh
				a.scale = Vector2(sc, sc)
				a.position = Vector2(
					x + 75.0 - (float(used.position.x) + float(used.size.x) * 0.5) * sc,
					180 + 112.0 - float(used.position.y + used.size.y) * sc)
			root.add_child(a)
	var nl := Label.new(); nl.text = pname; nl.position = Vector2(x + 50, 334); root.add_child(nl)
	var cl := Label.new(); cl.text = gd.class_display(class_idx); cl.add_theme_color_override("font_color", Color(0.95,0.78,0.35)); cl.position = Vector2(x + 44, 354); root.add_child(cl)
	var st := Label.new(); st.text = ("Prêt" if ready else "Pas prêt"); st.add_theme_color_override("font_color", (Color(0.45,0.85,0.5) if ready else Color(0.62,0.62,0.7))); st.position = Vector2(x + 52, 376); root.add_child(st)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--out" and i + 1 < args.size(): _out = args[i + 1]
	var gd = load("res://autoload/GameData.gd").new()
	var root := get_root()
	var bg := ColorRect.new(); bg.color = Color(0.1, 0.09, 0.13); bg.size = Vector2(1280, 720); root.add_child(bg)
	var t := Label.new(); t.text = "Lobby — aperçu skins (6 classes, 1 emplacement chacune)"
	t.position = Vector2(40, 60); root.add_child(t)
	# 6 classes = pire cas d'affichage (toutes les tailles de cellule)
	var names := ["Alice", "Bob", "Cara", "Dan", "Eve", "Fay"]
	var x := 90.0
	for c in range(6):
		_slot(root, gd, c, names[c], c % 2 == 0, x)
		x += 185.0

func _process(_d: float) -> bool:
	_frames += 1
	if _frames < 12: return false
	get_root().get_viewport().get_texture().get_image().save_png(_out)
	print("[preview] -> %s" % ProjectSettings.globalize_path(_out))
	return true
