extends SceneTree
## Bake d'animations de boss par RIG ARTICULÉ. Le portrait dessiné (PRÉSERVÉ) est décomposé en
## 3 parties (appendice gauche / corps / appendice droit) ; les appendices pivotent autour des
## épaules, le corps respire/flotte, et une VFX d'identité est dessinée image par image. Résultat
## cuit en spritesheets horizontaux (idle/attack/hurt) -> réutilise l'infra _banim (planches).
## Args : 1=outdir 2=portrait 3=lrat 4=rrat 5=nom 6=vfx(fire|dust|orb|rays|void|none) 7=float(0/1)
var SR := 0

func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var outdir: String = a[0] if a.size() > 0 else "user://"
	var src_path: String = a[1] if a.size() > 1 else "res://assets/textures/Boss_3_La_Reine_Demoniaque.png"
	var lrat: float = float(a[2]) if a.size() > 2 else 0.30
	var rrat: float = float(a[3]) if a.size() > 3 else 0.70
	var name: String = a[4] if a.size() > 4 else "boss2"
	var vfx: String = a[5] if a.size() > 5 else "fire"
	var floaty: bool = (a.size() > 6 and a[6] == "1")
	var vfxfx: float = float(a[7]) if a.size() > 7 else 0.12   # position VFX (fraction du perso)
	var vfxfy: float = float(a[8]) if a.size() > 8 else 0.22

	var img: Image
	if src_path.begins_with("res://"):
		img = (load(src_path) as Texture2D).get_image()
	else:
		img = Image.new()
		img.load(src_path)        # chemin absolu (ex. silhouette abysse générée)
	if img.is_compressed(): img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	img = _autocrop(img)
	var H := 400
	var sc := float(H) / img.get_height()
	img.resize(maxi(1, int(img.get_width() * sc)), H, Image.INTERPOLATE_LANCZOS)
	var w := img.get_width()
	var lx := int(w * lrat)
	var rx := int(w * rrat)

	# Parties (chaque partie = image pleine taille, masquée hors de sa bande -> pivots communs).
	var body := _band(img, lx, rx)
	var larm := _band(img, 0, lx)
	var rarm := _band(img, rx, w)
	var lpiv := Vector2(lx, H * 0.34)        # épaule gauche (haut-intérieur de la bande)
	var rpiv := Vector2(rx, H * 0.34)        # épaule droite

	# Canvas avec marge (bras levés / flottement).
	var pad := 70
	var CW := w + pad * 2
	var CH := H + pad * 2
	var off := Vector2(pad, pad)
	var vfxpos := Vector2(vfxfx * w, vfxfy * H)   # position de la VFX dans le repère perso

	_bake_anim(outdir, name, "idle", 8, body, larm, rarm, lpiv, rpiv, off, CW, CH, vfx, floaty, "idle", vfxpos)
	_bake_anim(outdir, name, "attack", 8, body, larm, rarm, lpiv, rpiv, off, CW, CH, vfx, floaty, "attack", vfxpos)
	_bake_anim(outdir, name, "hurt", 4, body, larm, rarm, lpiv, rpiv, off, CW, CH, vfx, floaty, "hurt", vfxpos)
	print("OK %s : idle/attack/hurt cuits (%dx%d/frame)" % [name, CW, CH])
	quit()

## Cuit une animation complète en strip horizontal (frames côte à côte).
func _bake_anim(outdir: String, name: String, anim: String, nf: int, body: Image, larm: Image, rarm: Image, lpiv: Vector2, rpiv: Vector2, off: Vector2, CW: int, CH: int, vfx: String, floaty: bool, kind: String, vfxpos: Vector2) -> void:
	var strip := Image.create(CW * nf, CH, false, Image.FORMAT_RGBA8)
	for f in nf:
		var t: float = float(f) / float(nf)              # 0..1 cyclique
		var frame := Image.create(CW, CH, false, Image.FORMAT_RGBA8)
		# Mouvements selon le type d'anim.
		var bob := 0.0; var la := 0.0; var ra := 0.0; var lean := 0.0; var intens := 1.0
		match kind:
			"idle":
				bob = sin(t * TAU) * 3.0 + (sin(t * TAU) * 4.0 if floaty else 0.0)
				la = sin(t * TAU) * 0.07
				ra = -sin(t * TAU) * 0.05
				intens = 0.8 + 0.2 * (0.5 + 0.5 * sin(t * TAU))
			"attack":
				var sw: float = sin(t * PI)         # 0..1..0
				bob = -sw * 2.0
				la = -sw * 0.6                # lève/abat l'appendice gauche (fouet/arme)
				lean = sw * 6.0
				intens = 1.0 + sw * 1.4
			"hurt":
				var k: float = 1.0 - t
				lean = -k * 10.0 * (1.0 if int(t * nf) % 2 == 0 else 0.6)
				bob = k * 2.0
				intens = 0.7
		var byoff: Vector2 = off + Vector2(lean * 0.3, bob)
		# Corps.
		_blit_rot(frame, body, Vector2.ZERO, byoff, 0.0)
		# Appendices (pivot épaule, translation = lean).
		_blit_rot(frame, larm, lpiv, byoff + Vector2(lean, 0), la)
		_blit_rot(frame, rarm, rpiv, byoff + Vector2(lean * 0.5, 0), ra)
		# VFX d'identité dessinée (par-dessus), à la position propre au boss (suit le corps).
		_draw_vfx(frame, vfx, t, intens, byoff + vfxpos, CW, CH)
		strip.blit_rect(frame, Rect2i(0, 0, CW, CH), Vector2i(f * CW, 0))
	strip.save_png(outdir.path_join("%s_%s.png" % [name, anim]))

## Masque l'image hors de la bande [x0,x1) (garde les pivots/coords communs à toutes les parties).
func _band(img: Image, x0: int, x1: int) -> Image:
	var w := img.get_width(); var h := img.get_height()
	var o := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in range(x0, x1):
			o.set_pixelv(Vector2i(x, y), img.get_pixelv(Vector2i(x, y)))
	return o

## Blit avec rotation autour de `pivot` (coords source) placé à `dstPivotPos` dans la destination.
func _blit_rot(dst: Image, src: Image, pivot: Vector2, dstPos: Vector2, ang: float) -> void:
	var w := src.get_width(); var h := src.get_height()
	var cw := dst.get_width(); var ch := dst.get_height()
	var ca := cos(-ang); var sa := sin(-ang)
	# Parcourt une zone de destination (bornée par la diagonale) autour de dstPos.
	var r := int(sqrt(float(w * w + h * h)))
	var cx := int(dstPos.x); var cy := int(dstPos.y)
	for dy in range(maxi(0, cy - r), mini(ch, cy + r)):
		for dx in range(maxi(0, cx - r), mini(cw, cx + r)):
			# dst -> source : inverse rotation autour du pivot.
			var rx := float(dx) - dstPos.x
			var ry := float(dy) - dstPos.y
			var sx := pivot.x + (rx * ca - ry * sa)
			var sy := pivot.y + (rx * sa + ry * ca)
			if sx < 0 or sy < 0 or sx >= w - 1 or sy >= h - 1: continue
			var c := _bilerp(src, sx, sy)
			if c.a < 0.004: continue
			var d := dst.get_pixelv(Vector2i(dx, dy))
			dst.set_pixelv(Vector2i(dx, dy), _over(c, d))
	# (le blit est en « source over », on garde la profondeur simple corps<appendices<vfx)

func _bilerp(im: Image, x: float, y: float) -> Color:
	var x0 := int(x); var y0 := int(y)
	var fx := x - x0; var fy := y - y0
	var c00 := im.get_pixelv(Vector2i(x0, y0))
	var c10 := im.get_pixelv(Vector2i(x0 + 1, y0))
	var c01 := im.get_pixelv(Vector2i(x0, y0 + 1))
	var c11 := im.get_pixelv(Vector2i(x0 + 1, y0 + 1))
	return c00.lerp(c10, fx).lerp(c01.lerp(c11, fx), fy)

func _over(s: Color, d: Color) -> Color:
	var a := s.a + d.a * (1.0 - s.a)
	if a < 0.0001: return Color(0, 0, 0, 0)
	var r := (s.r * s.a + d.r * d.a * (1.0 - s.a)) / a
	var g := (s.g * s.a + d.g * d.a * (1.0 - s.a)) / a
	var b := (s.b * s.a + d.b * d.a * (1.0 - s.a)) / a
	return Color(r, g, b, a)

## VFX d'identité dessinée image par image (feu, poussière, orbe, rayons, void).
func _draw_vfx(dst: Image, kind: String, t: float, intens: float, pos: Vector2, CW: int, CH: int) -> void:
	match kind:
		"fire":
			_fire_plume(dst, pos, t, intens)
		"rays":
			_halo_rays(dst, pos, t, intens)
		"orb":
			_orb(dst, pos, t, intens)
		"dust":
			_dust(dst, Vector2(CW * 0.5, CH - 60), t, intens)
		"void":
			_void_fx(dst, pos, t, intens)
		_:
			pass

## Void/abysse : anneau de particules violettes sombres qui spiralent + liseré pulsant.
func _void_fx(dst: Image, c: Vector2, t: float, intens: float) -> void:
	for i in 80:
		var ang := TAU * float(i) / 80.0 - t * TAU * 0.4
		var rr := 40.0 + 24.0 * sin(t * TAU + i * 0.3)
		var px := int(c.x + cos(ang) * rr)
		var py := int(c.y + sin(ang) * rr * 1.1)
		var col := Color(0.55, 0.3, 0.95, clampf(0.4 * intens * (0.5 + 0.5 * sin(ang * 2 + t * TAU)), 0, 1))
		_splat(dst, px, py, 1, col)
	# halo rayons violets discrets
	_halo_rays(dst, c, t, intens * 0.5, Color(0.6, 0.4, 1.0))

func _fire_plume(dst: Image, pos: Vector2, t: float, intens: float) -> void:
	var rng := _r(999)
	for i in int(70 * intens):
		var life := fmod(t + float(i) * 0.137, 1.0)
		var up := life * 60.0
		var sway := sin((life + float(i)) * 6.0) * 10.0 * life
		var px := int(pos.x + sway + _rf(rng) * 6.0)
		var py := int(pos.y - up + _rf(rng) * 4.0)
		var heat := 1.0 - life
		var col := Color(1.0, 0.55 * heat + 0.2, 0.08 * heat, clampf(heat * 0.9, 0, 1))
		_splat(dst, px, py, 2, col)

func _halo_rays(dst: Image, c: Vector2, t: float, intens: float, tint := Color(1.0, 0.82, 0.25)) -> void:
	var n := 20
	for i in n:
		var ang := TAU * i / n + t * TAU * 0.15
		var len := 90.0 + 22.0 * sin(t * TAU + i)
		for s in range(10, int(len), 2):
			var px := int(c.x + cos(ang) * s)
			var py := int(c.y + sin(ang) * s)
			var fade := (1.0 - float(s) / len) * 0.5 * intens
			_splat(dst, px, py, 1, Color(tint.r, tint.g, tint.b, clampf(fade, 0, 1)))

func _orb(dst: Image, c: Vector2, t: float, intens: float) -> void:
	for i in 60:
		var ang := TAU * float(i) / 60.0 + t * TAU
		var rr := 10.0 + 6.0 * sin(t * TAU * 2 + i)
		var px := int(c.x + cos(ang) * rr)
		var py := int(c.y + sin(ang) * rr * 0.7)
		var col := Color(0.5, 0.8, 1.0, 0.5 * intens).lerp(Color(1, 0.6, 1, 0.5), 0.5 + 0.5 * sin(ang))
		_splat(dst, px, py, 1, col)

func _dust(dst: Image, c: Vector2, t: float, intens: float) -> void:
	var rng := _r(7)
	for i in int(40 * intens):
		var life := fmod(t + float(i) * 0.09, 1.0)
		var px := int(c.x + (_rf(rng) * 160.0) - 80.0)
		var py := int(c.y - life * 40.0)
		_splat(dst, px, py, 1, Color(0.7, 0.62, 0.5, (1.0 - life) * 0.4))

func _splat(dst: Image, x: int, y: int, r: int, col: Color) -> void:
	for yy in range(y - r, y + r + 1):
		for xx in range(x - r, x + r + 1):
			if xx < 0 or yy < 0 or xx >= dst.get_width() or yy >= dst.get_height(): continue
			var d := dst.get_pixelv(Vector2i(xx, yy))
			dst.set_pixelv(Vector2i(xx, yy), _over(col, d))

var _seed := 1
func _r(s: int) -> int: _seed = s; return s
func _rf(_s: int) -> float:
	_seed = (_seed * 1103515245 + 12345) & 0x7fffffff
	return float(_seed) / float(0x7fffffff)

func _autocrop(im: Image) -> Image:
	var w := im.get_width(); var h := im.get_height()
	var minx := w; var miny := h; var maxx := -1; var maxy := -1
	for y in h:
		for x in w:
			if im.get_pixelv(Vector2i(x, y)).a > 0.15:
				minx = mini(minx, x); maxx = maxi(maxx, x)
				miny = mini(miny, y); maxy = maxi(maxy, y)
	if maxx < minx: return im
	var cw := maxx - minx + 1; var ch := maxy - miny + 1
	var o := Image.create(cw, ch, false, Image.FORMAT_RGBA8)
	o.blit_rect(im, Rect2i(minx, miny, cw, ch), Vector2i.ZERO)
	return o
