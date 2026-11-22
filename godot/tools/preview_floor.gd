extends SceneTree
## Rend un sol-matériau (diffus+normal) sous une lumière ponctuelle pour vérifier que
## la VRAIE normal map produit un relief par pixel (QA réelle de l'éclairage 2D).
var _t := 0

func _light_tex() -> Texture2D:
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := n * 0.5
	for y in n:
		for x in n:
			var d: float = Vector2(x - c, y - c).length() / c
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)

func _initialize() -> void:
	var cm := CanvasModulate.new()
	cm.color = Color(0.16, 0.16, 0.2)       # ambiance sombre : la lumière révèle le relief
	root.add_child(cm)
	var ct := CanvasTexture.new()
	ct.diffuse_texture = load("res://assets/environments/biomes/stone/floor.png")
	ct.normal_texture = load("res://assets/environments/biomes/stone/floor_n.png")
	var spr := Sprite2D.new()
	spr.texture = ct
	spr.centered = false
	spr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	spr.region_enabled = true
	spr.region_rect = Rect2(Vector2.ZERO, Vector2(1152, 648))
	root.add_child(spr)
	var lt := PointLight2D.new()
	lt.texture = _light_tex()
	lt.texture_scale = 3.0
	lt.energy = 2.2
	lt.color = Color(1.0, 0.92, 0.78)
	lt.position = Vector2(560, 300)
	root.add_child(lt)

func _process(_dt: float) -> bool:
	_t += 1
	if _t == 30:
		root.get_viewport().get_texture().get_image().save_png(
			ProjectSettings.globalize_path("res://preview_floor.png"))
		print("[floor] capture ok")
		return true
	return false
