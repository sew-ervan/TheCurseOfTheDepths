extends SceneTree
## Rend les VRAIES frames dessinées (Soldier) idle/walk/attack sur fond sombre,
## puis capture un PNG. QA visuelle réelle des assets intégrés.

var _t := 0
var _done := false

func _make(set_name: String, anim: String, fps: float) -> AnimatedSprite2D:
	var path := "res://assets/characters/%s/%s.png" % [set_name, anim]
	var tex := load(path) as Texture2D
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	sf.add_animation(anim)
	sf.set_animation_speed(anim, fps)
	var h := int(tex.get_height())
	var n := int(tex.get_width() / h)
	for i in range(n):
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(i * h, 0, h, h)
		sf.add_frame(anim, at)
	var a := AnimatedSprite2D.new()
	a.sprite_frames = sf
	a.animation = anim
	a.scale = Vector2(2.0, 2.0)
	a.play(anim)
	return a

func _initialize() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.05, 0.09)
	bg.size = Vector2(1152, 648)
	root.add_child(bg)
	# Héros animé + 3 variantes d'ennemis recolorées, toutes en "walk".
	var sets := [
		["soldier", "HÉROS"], ["orc", "WALKER (vert)"],
		["orc_red", "CHASER (rouge)"], ["orc_blue", "KAMIKAZE (bleu)"],
	]
	var x := 180
	for s in sets:
		var a := _make(s[0], "walk", 12.0)
		a.scale = Vector2(2.6, 2.6)
		a.position = Vector2(x, 300)
		root.add_child(a)
		var lb := Label.new()
		lb.text = s[1]
		lb.position = Vector2(x - 70, 430)
		root.add_child(lb)
		x += 250
	# Lumière pour montrer que l'art réagit (ambiance du jeu).
	var cm := CanvasModulate.new()
	cm.color = Color(0.5, 0.5, 0.6)
	root.add_child(cm)

func _process(_dt: float) -> bool:
	_t += 1
	if _t == 40 and not _done:
		_done = true
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path("res://preview_soldier.png"))
		print("[preview] capture ok")
		return true
	return false
