extends SceneTree
## Génère assets/textures/secret_wall.png (64×64, création originale) : le bloc de pierre des
## piliers (pillar.png) FISSURÉ — réseau de fissures en zigzag (trait sombre + arête claire),
## éclats manquants, gravats au pied, teinte légèrement plus chaude -> lisible comme « fragile ».
## Déterministe (graine fixe). Usage : godot --headless --path . --script tools/gen_secret_wall.gd
func _initialize() -> void:
	var src := Image.load_from_file("res://assets/textures/pillar.png")
	src.convert(Image.FORMAT_RGBA8)
	var img := src.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77031
	# Teinte : un peu plus chaude / sableuse que les piliers (repère discret).
	for y in 64:
		for x in 64:
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.0:
				img.set_pixel(x, y, Color(c.r * 1.06 + 0.02, c.g * 1.0, c.b * 0.9, c.a))
	var dark := Color(0.07, 0.06, 0.06)
	var lite := Color(0.78, 0.74, 0.66)
	# Fissure principale : du centre-haut vers le bas, avec 3 branches.
	_crack(img, rng, Vector2(30, 6), Vector2(36, 58), 7, dark, lite)
	_crack(img, rng, Vector2(33, 24), Vector2(10, 40), 5, dark, lite)
	_crack(img, rng, Vector2(35, 36), Vector2(56, 28), 5, dark, lite)
	_crack(img, rng, Vector2(34, 46), Vector2(20, 58), 4, dark, lite)
	# Éclats manquants (coins ébréchés) : trous sombres irréguliers.
	for chip in [Vector2(6, 7), Vector2(55, 50), Vector2(48, 9)]:
		for i in 14:
			var p: Vector2 = chip + Vector2(rng.randi_range(-3, 3), rng.randi_range(-2, 2))
			_px(img, p, Color(0.1, 0.09, 0.09))
	# Gravats au pied du bloc.
	for i in 10:
		var p := Vector2(rng.randi_range(8, 56), rng.randi_range(57, 61))
		_px(img, p, Color(0.45, 0.42, 0.38))
		_px(img, p + Vector2(1, 0), Color(0.3, 0.28, 0.26))
	img.save_png("res://assets/textures/secret_wall.png")
	print("secret_wall.png écrit")
	quit()

func _crack(img: Image, rng: RandomNumberGenerator, a: Vector2, b: Vector2, segs: int, dark: Color, lite: Color) -> void:
	var prev := a
	for i in range(1, segs + 1):
		var t := float(i) / float(segs)
		var p := a.lerp(b, t)
		if i < segs:
			p += Vector2(rng.randf_range(-4, 4), rng.randf_range(-2, 2))
		var n := int(prev.distance_to(p)) + 1
		for k in n + 1:
			var q := prev.lerp(p, float(k) / float(n))
			_px(img, q, dark)
			_px(img, q + Vector2(1, 0), dark)
			_px(img, q + Vector2(-1, 1), lite)       # arête éclairée (lumière haut-gauche)
		prev = p

func _px(img: Image, p: Vector2, c: Color) -> void:
	var x := int(round(p.x)); var y := int(round(p.y))
	if x >= 0 and y >= 0 and x < 64 and y < 64 and img.get_pixel(x, y).a > 0.0:
		img.set_pixel(x, y, c)
