extends SceneTree
## Générateur de VRAIES normal maps (fichiers PNG) à partir des textures diffuses du jeu.
## Méthode : hauteur = luminance perçue -> gradient Sobel -> normale tangent-space encodée RGB.
## C'est le pipeline 2D standard (Godot CanvasTexture.normal_texture) : des fichiers réels,
## pas une approximation faite en shader à la volée.
##
## Lancement : godot --headless --script res://tools/gen_normalmaps.gd
## Sortie    : res://assets/textures/normals/<nom>_n.png

const SRC_DIR := "res://assets/textures"
const OUT_DIR := "res://assets/textures/normals"
const STRENGTH := 2.4          # amplitude du relief
const BLUR := true             # pré-lissage pour éviter le bruit de pixel

func _initialize() -> void:
	var da := DirAccess.open(SRC_DIR)
	if da == null:
		push_error("Dossier source introuvable")
		quit(1); return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var count := 0
	for f in da.get_files():
		if not f.ends_with(".png"):
			continue
		if f.ends_with("_n.png"):
			continue
		var img := Image.new()
		if img.load(SRC_DIR + "/" + f) != OK:
			print("  skip (load fail): ", f)
			continue
		img.convert(Image.FORMAT_RGBA8)
		var nrm := _to_normal(img)
		var out_path := OUT_DIR + "/" + f.get_basename() + "_n.png"
		var abs := ProjectSettings.globalize_path(out_path)
		if nrm.save_png(abs) == OK:
			count += 1
			print("  ok  %s  (%dx%d)" % [out_path, img.get_width(), img.get_height()])
		else:
			print("  save FAIL: ", out_path)
	print("[gen_normalmaps] %d normal maps générées." % count)
	quit(0)

func _lum(img: Image, x: int, y: int) -> float:
	var w := img.get_width()
	var h := img.get_height()
	x = clampi(x, 0, w - 1)
	y = clampi(y, 0, h - 1)
	var c := img.get_pixel(x, y)
	# Pixel transparent -> hauteur neutre (surface plane) pour ne pas créer de faux bords.
	if c.a < 0.08:
		return 0.5
	return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b

func _height(img: Image, x: int, y: int) -> float:
	if not BLUR:
		return _lum(img, x, y)
	# Lissage 3x3 léger.
	var s := 0.0
	for j in range(-1, 2):
		for i in range(-1, 2):
			s += _lum(img, x + i, y + j)
	return s / 9.0

func _to_normal(img: Image) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			# Sobel horizontal / vertical sur la hauteur.
			var tl := _height(img, x - 1, y - 1)
			var tc := _height(img, x,     y - 1)
			var tr := _height(img, x + 1, y - 1)
			var ml := _height(img, x - 1, y)
			var mr := _height(img, x + 1, y)
			var bl := _height(img, x - 1, y + 1)
			var bc := _height(img, x,     y + 1)
			var br := _height(img, x + 1, y + 1)
			var dx := (tr + 2.0 * mr + br) - (tl + 2.0 * ml + bl)
			var dy := (bl + 2.0 * bc + br) - (tl + 2.0 * tc + tr)
			var n := Vector3(-dx * STRENGTH, -dy * STRENGTH, 1.0).normalized()
			out.set_pixel(x, y, Color(
				n.x * 0.5 + 0.5,
				n.y * 0.5 + 0.5,
				n.z * 0.5 + 0.5,
				1.0))
	return out
