extends SceneTree
## Génère des MATÉRIAUX DE BIOME ORIGINAUX (sol dallé + mur de roche, seamless 256², avec normal
## map dérivée du relief) pour remplacer les textures à licence non prouvée. 100 % procédural (API
## Image de Godot) : bruit de valeur multi-octaves tileable + Voronoi (dalles) + accents par biome.
## Œuvre originale du projet. Sortie : assets/environments/biomes/<nom>/{floor,wall}{,_n}.png
const N := 256

# base (sombre), pierre (médian), haut (liseré), accent (teinte spéciale), kind accent
# "ember"/"star"/"crystal"/"moss"/"glint"/"none"
var BIOMES := {
	"cavern":  {"base": Color(0.20,0.17,0.14), "stone": Color(0.42,0.38,0.33), "hi": Color(0.60,0.55,0.48), "acc": Color(0.0,0.0,0.0), "kind": "none",    "wall": Color(0.16,0.14,0.12)},
	"ice":     {"base": Color(0.28,0.38,0.52), "stone": Color(0.52,0.66,0.82), "hi": Color(0.82,0.92,1.0),  "acc": Color(0.7,0.9,1.0),  "kind": "crystal", "wall": Color(0.22,0.30,0.44)},
	"hell":    {"base": Color(0.14,0.07,0.06), "stone": Color(0.34,0.16,0.12), "hi": Color(0.52,0.26,0.18), "acc": Color(1.0,0.45,0.1), "kind": "ember",   "wall": Color(0.11,0.05,0.05)},
	"stone":   {"base": Color(0.17,0.19,0.16), "stone": Color(0.36,0.40,0.34), "hi": Color(0.52,0.56,0.48), "acc": Color(0.3,0.5,0.25), "kind": "moss",    "wall": Color(0.14,0.16,0.14)},
	"aether":  {"base": Color(0.16,0.12,0.24), "stone": Color(0.34,0.26,0.48), "hi": Color(0.60,0.48,0.82), "acc": Color(0.8,0.85,1.0), "kind": "star",    "wall": Color(0.13,0.10,0.20)},
	"creator": {"base": Color(0.22,0.19,0.12), "stone": Color(0.48,0.42,0.26), "hi": Color(0.78,0.68,0.42), "acc": Color(1.0,0.9,0.5),  "kind": "glint",   "wall": Color(0.18,0.15,0.10)},
	"abyss":   {"base": Color(0.09,0.09,0.16), "stone": Color(0.20,0.20,0.34), "hi": Color(0.38,0.36,0.58), "acc": Color(0.55,0.4,0.95),"kind": "glint",   "wall": Color(0.07,0.07,0.13)},
}

func _initialize() -> void:
	await process_frame
	for name: String in BIOMES.keys():
		var cfg: Dictionary = BIOMES[name]
		var dir := "res://assets/environments/biomes/%s/" % name
		var floor_h := PackedFloat32Array(); floor_h.resize(N * N)
		var floor_img := _floor(cfg, floor_h)
		var wall_h := PackedFloat32Array(); wall_h.resize(N * N)
		var wall_img := _wall(cfg, wall_h)
		_save(floor_img, dir + "floor.png")
		_save(_normal(floor_h, 2.2), dir + "floor_n.png")
		_save(wall_img, dir + "wall.png")
		_save(_normal(wall_h, 2.6), dir + "wall_n.png")
		print("généré ", name)
	quit()

# ---------- SOL : dalles (Voronoi) + grain + fissures ----------
func _floor(cfg: Dictionary, height: PackedFloat32Array) -> Image:
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	var base: Color = cfg["base"]; var stone: Color = cfg["stone"]; var hi: Color = cfg["hi"]
	for y in N:
		for x in N:
			var u := float(x) / N; var v := float(y) / N
			# Dalles : Voronoi tileable (≈5 dalles). vd.x = teinte par dalle, vd.y = dist au joint.
			var vd := _voronoi(u * 5.0, v * 5.0, 5)
			var grout: float = smoothstep(0.0, 0.07, vd.y)        # 0 au joint -> 1 au centre
			var cellj: float = (vd.x - 0.5) * 0.18                 # variation de dalle
			# Grain de pierre (fbm) + micro-relief.
			var grain := _fbm(u * 8.0, v * 8.0, 8, 4) - 0.5
			var crack := _ridged(u * 9.0, v * 9.0, 9, 3)          # fissures fines
			var crackf: float = smoothstep(0.78, 0.98, crack)
			var lum := 0.5 + cellj + grain * 0.22
			lum = lerp(lum * 0.45, lum, grout)                     # joints plus sombres
			lum -= crackf * 0.35                                   # fissures sombres
			lum = clampf(lum, 0.0, 1.0)
			var c := base.lerp(stone, clampf(lum * 1.4, 0, 1)).lerp(hi, clampf((lum - 0.6) * 2.0, 0, 1))
			c = _accent(c, cfg, u, v, lum)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
			height[y * N + x] = lum * grout - crackf * 0.5        # dalles bombées, joints/fissures creux
	return img

# ---------- MUR : roche rugueuse + assises horizontales ----------
func _wall(cfg: Dictionary, height: PackedFloat32Array) -> Image:
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	var wall: Color = cfg["wall"]; var stone: Color = cfg["stone"]; var hi: Color = cfg["hi"]
	for y in N:
		for x in N:
			var u := float(x) / N; var v := float(y) / N
			var rock := _fbm(u * 6.0, v * 6.0, 6, 5)
			# Assises (blocs) : lignes sombres horizontales + joints verticaux décalés par rangée.
			var row: float = floorf(v * 6.0)
			var course: float = smoothstep(0.0, 0.05, abs(fract(v * 6.0) - 0.0) if fract(v * 6.0) < 0.5 else abs(fract(v * 6.0) - 1.0))
			var off := fmod(row * 0.5, 1.0)
			var vj: float = fract(u * 4.0 + off)
			var vjoint: float = smoothstep(0.0, 0.05, (vj if vj < 0.5 else 1.0 - vj))
			var mortar: float = minf(course, vjoint)
			var lum := 0.42 + (rock - 0.5) * 0.5
			lum = lerp(lum * 0.4, lum, mortar)
			lum = clampf(lum, 0.0, 1.0)
			var c := wall.lerp(stone, clampf(lum * 1.3, 0, 1)).lerp(hi, clampf((lum - 0.7) * 2.0, 0, 1))
			c = _accent(c, cfg, u, v, lum * 0.7)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
			height[y * N + x] = lum * mortar
	return img

## Accents d'identité (braises, étoiles, cristaux, mousse, reflets) — rares, non répétitifs.
func _accent(c: Color, cfg: Dictionary, u: float, v: float, lum: float) -> Color:
	var acc: Color = cfg["acc"]
	match String(cfg["kind"]):
		"ember":
			var e := _fbm(u * 14.0 + 3.1, v * 14.0, 14, 2)
			if e > 0.86 and lum < 0.5:
				var g: float = (e - 0.86) / 0.14
				return c.lerp(acc, g * 0.9)
		"star":
			if _sparkle(u, v, 13) > 0.9:
				return c.lerp(acc, 0.8)
		"crystal":
			var k := _ridged(u * 7.0, v * 7.0, 7, 2)
			if k > 0.9:
				return c.lerp(acc, (k - 0.9) / 0.1 * 0.6)
		"moss":
			var m := _fbm(u * 5.0 + 9.0, v * 5.0, 5, 3)
			if m > 0.72:
				return c.lerp(acc, (m - 0.72) * 1.4)
		"glint":
			if _sparkle(u, v, 11) > 0.93:
				return c.lerp(acc, 0.5)
	return c

# ---------- bruit tileable ----------
func _hash(ix: int, iy: int, period: int) -> float:
	var px := ((ix % period) + period) % period
	var py := ((iy % period) + period) % period
	var n := px * 374761393 + py * 668265263 + period * 2147483647
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0x7fffffff) / float(0x7fffffff)

func _vnoise(x: float, y: float, period: int) -> float:
	var x0 := int(floor(x)); var y0 := int(floor(y))
	var fx := x - x0; var fy := y - y0
	fx = fx * fx * (3.0 - 2.0 * fx); fy = fy * fy * (3.0 - 2.0 * fy)
	var a: float = lerp(_hash(x0, y0, period), _hash(x0 + 1, y0, period), fx)
	var b: float = lerp(_hash(x0, y0 + 1, period), _hash(x0 + 1, y0 + 1, period), fx)
	return lerp(a, b, fy)

func _fbm(x: float, y: float, period: int, oct: int) -> float:
	var sum := 0.0; var amp := 0.5; var tot := 0.0; var p := period
	var fx := x; var fy := y
	for i in oct:
		sum += amp * _vnoise(fx, fy, p)
		tot += amp; amp *= 0.5; fx *= 2.0; fy *= 2.0; p *= 2
	return sum / tot

func _ridged(x: float, y: float, period: int, oct: int) -> float:
	return 1.0 - abs(_fbm(x, y, period, oct) - 0.5) * 2.0

## Voronoi tileable : renvoie Vector2(teinte_cellule, distance_au_joint).
func _voronoi(x: float, y: float, period: int) -> Vector2:
	var xi := int(floor(x)); var yi := int(floor(y))
	var best := 9.0; var best2 := 9.0; var bh := 0.0
	for oy in range(-1, 2):
		for ox in range(-1, 2):
			var cx := xi + ox; var cy := yi + oy
			var hx := _hash(cx, cy, period)
			var hy := _hash(cx + 57, cy + 13, period)
			var px := float(cx) + hx; var py := float(cy) + hy
			var d := Vector2(px - x, py - y).length()
			if d < best:
				best2 = best; best = d; bh = _hash(cx + 31, cy + 7, period)
			elif d < best2:
				best2 = d
	return Vector2(bh, best2 - best)

## Point scintillant épars (tileable) : 1 si proche d'un germe de cellule, sinon 0.
func _sparkle(u: float, v: float, period: int) -> float:
	var vd := _voronoi(u * period, v * period, period)
	return 1.0 - clampf((vd.y) * 6.0, 0.0, 1.0) if vd.x > 0.82 else 0.0

## Normal map depuis un champ de hauteur (Sobel), encodée RGB.
func _normal(h: PackedFloat32Array, strength: float) -> Image:
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var l := h[y * N + ((x - 1 + N) % N)]
			var r := h[y * N + ((x + 1) % N)]
			var up := h[((y - 1 + N) % N) * N + x]
			var dn := h[((y + 1) % N) * N + x]
			var nx := (l - r) * strength
			var ny := (up - dn) * strength
			var nz := 1.0
			var inv := 1.0 / sqrt(nx * nx + ny * ny + nz * nz)
			img.set_pixel(x, y, Color(0.5 + 0.5 * nx * inv, 0.5 + 0.5 * ny * inv, 0.5 + 0.5 * nz * inv, 1.0))
	return img

func _save(img: Image, res_path: String) -> void:
	img.save_png(ProjectSettings.globalize_path(res_path))

func fract(v: float) -> float: return v - floorf(v)
