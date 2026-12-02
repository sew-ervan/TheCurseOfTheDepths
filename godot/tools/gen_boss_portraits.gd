extends SceneTree
## Génère des PORTRAITS DE BOSS ORIGINAUX (remplacement des Boss_3..6 à provenance non prouvée).
## 100 % procédural (API Image de Godot) : silhouette par METABALLS (distincte par boss) + ombrage
## directionnel (relief depuis le champ) + occlusion + LISERÉ (rim-light biome) + VFX d'identité
## subtils + fond vignette sombre teinté. Chaque boss garde son identité (cornes/ailes, masse
## rocheuse, robe-tentacules+orbe, halo rayonnant). Œuvre originale du projet.
## Arg 1 = outdir ; arg 2 = nom de boss à générer (ou "all"). Sortie : <outdir>/<cible>.png
const S := 512

func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var outdir: String = a[0] if a.size() > 0 else "user://"
	var only: String = a[1] if a.size() > 1 else "all"
	for key: String in BOSSES.keys():
		if only != "all" and only != key:
			continue
		var img := _render(BOSSES[key])
		var p: String = outdir.path_join(BOSSES[key]["file"])
		img.save_png(p)
		print("généré ", key, " -> ", BOSSES[key]["file"])
	quit()

# Palette : base (ombre), mid, hi (lumière) ; rim (liseré) ; bg (fond) ; eye (lueur).
# blobs : [x, y, rx, ry, w] (x symétrisé autour de 0.5 si sym=true). features : voir _features.
var BOSSES := {
	"reine": {   # Boss_3 — Reine Démoniaque (enfer, rouge) : cornes + ailes + silhouette élancée
		"file": "Boss_3_La_Reine_Demoniaque.png",
		"base": Color(0.17,0.04,0.05), "mid": Color(0.55,0.12,0.12), "hi": Color(0.90,0.42,0.28),
		"rim": Color(1.0,0.45,0.18), "bg": Color(0.10,0.03,0.04), "eye": Color(1.0,0.85,0.4),
		"kind": "demon",
		"blobs": [
			[0.5,0.30,0.085,0.10,1.0],                 # tête
			[0.5,0.56,0.14,0.22,1.0],                  # torse
			[0.5,0.80,0.11,0.16,0.9],                  # bas robe
			[0.66,0.52,0.075,0.17,0.8],[0.73,0.70,0.05,0.12,0.7], # bras/jupe (miroir auto)
			[0.74,0.40,0.12,0.075,0.72],[0.86,0.34,0.07,0.05,0.6], # ailes (masses, miroir)
		],
	},
	"golem": {   # Boss_4 — Roi Golem (pierre, vert) : masse trapue, large, gemme centrale
		"file": "Boss_4_Le_Roi_Golem.png",
		"base": Color(0.12,0.13,0.11), "mid": Color(0.34,0.37,0.31), "hi": Color(0.60,0.62,0.52),
		"rim": Color(0.45,0.85,0.4), "bg": Color(0.07,0.09,0.07), "eye": Color(0.4,1.0,0.5),
		"kind": "golem",
		"blobs": [
			[0.5,0.30,0.11,0.10,1.0],                  # tête massive
			[0.5,0.58,0.22,0.20,1.0],                  # torse large
			[0.72,0.50,0.11,0.14,0.95],                # épaule/bras (miroir)
			[0.62,0.80,0.09,0.13,0.9],                 # jambe (miroir)
		],
	},
	"aetherax": {# Boss_5 — Aetherax (éther, violet) : grand, fin, robe-tentacules, orbe, étoiles
		"file": "Boss_5_Aetherax.png",
		"base": Color(0.12,0.08,0.20), "mid": Color(0.34,0.24,0.50), "hi": Color(0.66,0.54,0.88),
		"rim": Color(0.6,0.85,1.0), "bg": Color(0.07,0.05,0.13), "eye": Color(0.7,0.95,1.0),
		"kind": "aether",
		"blobs": [
			[0.5,0.26,0.07,0.11,1.0],                  # tête allongée
			[0.5,0.50,0.12,0.20,1.0],                  # buste
			[0.5,0.82,0.15,0.20,0.9],                  # robe évasée
			[0.60,0.86,0.06,0.14,0.7],[0.68,0.80,0.045,0.12,0.6], # tentacules (miroir)
		],
	},
	"createur": {# Boss_6 — Le Créateur (or, divin) : armure droite, halo rayonnant
		"file": "Boss_6_Le_Createur.png",
		"base": Color(0.16,0.13,0.06), "mid": Color(0.52,0.44,0.22), "hi": Color(0.95,0.85,0.5),
		"rim": Color(1.0,0.9,0.45), "bg": Color(0.09,0.07,0.04), "eye": Color(1.0,0.97,0.7),
		"kind": "creator",
		"blobs": [
			[0.5,0.32,0.08,0.09,1.0],                  # tête
			[0.5,0.56,0.15,0.20,1.0],                  # torse/armure
			[0.5,0.80,0.12,0.16,0.9],                  # bas
			[0.70,0.54,0.07,0.16,0.85],                # bras écartés (miroir)
		],
	},
}

func _render(cfg: Dictionary) -> Image:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var blobs: Array = cfg["blobs"]
	var base: Color = cfg["base"]; var mid: Color = cfg["mid"]; var hi: Color = cfg["hi"]
	var rim: Color = cfg["rim"]; var bg: Color = cfg["bg"]
	var thr := 0.55
	var ld := Vector2(-0.55, -0.83)   # lumière haut-gauche
	for yy in S:
		for xx in S:
			var u := float(xx) / S; var v := float(yy) / S
			var f := _field(u, v, blobs)
			# Hors silhouette -> TRANSPARENT (sprite propre), avec une AURA douce teintée au bord.
			if f < thr - 0.05:
				var go := smoothstep(thr - 0.13, thr - 0.05, f) * 0.38
				img.set_pixel(xx, yy, Color(rim.r, rim.g, rim.b, go)); continue
			var alpha := smoothstep(thr - 0.05, thr + 0.008, f)  # bord net
			var h := clampf((f - thr) * 2.4, 0.0, 1.0)           # volume (0 bord -> 1 centre)
			# Relief : gradient du champ -> normale -> éclairage directionnel.
			var e := 0.004
			var gx := _field(u + e, v, blobs) - _field(u - e, v, blobs)
			var gy := _field(u, v + e, blobs) - _field(u, v - e, blobs)
			var n := Vector2(-gx, -gy)
			if n.length() > 0.0001: n = n.normalized()
			var diff := clampf(n.dot(ld) * 0.5 + 0.5, 0.0, 1.0)
			var vgrad := 1.0 - v * 0.33                          # plus sombre en bas
			var grain := (_grain(u * 60.0, v * 60.0) - 0.5) * 0.14   # grain de matière (anti-gommeux)
			# Contraste d'ombrage renforcé (aspect sculpté) + occlusion douce vers les creux.
			var shade := clampf((0.14 + 1.08 * diff) * (0.40 + 0.75 * h) * vgrad + grain, 0.0, 1.0)
			var col := base.lerp(mid, clampf(shade * 1.6, 0, 1)).lerp(hi, clampf((shade - 0.58) * 2.6, 0, 1))
			# Liseré : bord de silhouette (h faible mais dans la forme) -> accent lumineux resserré.
			var rimf := pow(1.0 - h, 4.0) * smoothstep(0.25, 0.7, alpha)
			col = col.lerp(rim, clampf(rimf * 1.0, 0, 1))
			# Figure OPAQUE (alpha adouci au bord ; l'aura déjà posée dessous reste visible autour).
			var cura := img.get_pixel(xx, yy).a
			img.set_pixel(xx, yy, Color(col.r, col.g, col.b, maxf(alpha, cura * (1.0 - alpha))))
	_features(img, cfg, blobs, thr)
	return img

## Champ metaball (gaussien anisotrope), symétrisé autour de x=0.5.
func _field(u: float, v: float, blobs: Array) -> float:
	var f := 0.0
	for b in blobs:
		for sx in [1.0, -1.0]:
			var bx: float = 0.5 + (float(b[0]) - 0.5) * sx
			if sx < 0 and abs(float(b[0]) - 0.5) < 0.012:
				continue                                        # évite de doubler les blobs centraux
			var dx := (u - bx) / float(b[2])
			var dy := (v - float(b[1])) / float(b[3])
			f += float(b[4]) * exp(-(dx * dx + dy * dy))
	return f

## Détails d'identité par-dessus (cornes, gemme, orbe, halo, étoiles, yeux). Dessinés nets.
func _features(img: Image, cfg: Dictionary, blobs: Array, thr: float) -> void:
	var kind := String(cfg["kind"])
	var eye: Color = cfg["eye"]; var rim: Color = cfg["rim"]; var hi: Color = cfg["hi"]
	# Yeux (2) sur la tête (1er blob).
	var head: Array = blobs[0]
	var hy: float = float(head[1])
	_glow(img, Vector2(0.5 - 0.035, hy + 0.005), 0.012, eye, 1.0)
	_glow(img, Vector2(0.5 + 0.035, hy + 0.005), 0.012, eye, 1.0)
	match kind:
		"demon":
			# Cornes : arcs montant depuis la tête, vers l'extérieur.
			for s in [-1.0, 1.0]:
				_horn(img, Vector2(0.5 + s * 0.055, hy - 0.02), s, cfg)
			# Couronne de la Reine : 3 pointes lumineuses au sommet de la tête.
			for k in 3:
				var cx: float = 0.5 + (k - 1) * 0.03
				_disc(img, Vector2(cx, hy - 0.085 - (0.012 if k == 1 else 0.0)), 0.012, hi)
				_disc(img, Vector2(cx, hy - 0.075), 0.006, cfg["eye"])
		"golem":
			_glow(img, Vector2(0.5, 0.56), 0.05, cfg["eye"], 0.9)       # gemme centrale
			_glow(img, Vector2(0.5, 0.56), 0.085, Color(cfg["rim"].r, cfg["rim"].g, cfg["rim"].b, 0.5), 0.4)
		"aether":
			_glow(img, Vector2(0.5 - 0.17, 0.46), 0.055, Color(0.7,0.9,1.0), 0.95)  # orbe (côté)
			_glow(img, Vector2(0.5 - 0.17, 0.46), 0.09, Color(0.5,0.7,1.0,0.5), 0.5)
			_stars(img, blobs)                                          # étoiles dans la robe
		"creator":
			_halo(img, Vector2(0.5, 0.30), cfg)                         # halo rayonnant derrière la tête

func _glow(img: Image, c: Vector2, r: float, col: Color, intens: float) -> void:
	var cx := int(c.x * S); var cy := int(c.y * S); var rp := int(r * S)
	for y in range(maxi(0, cy - rp * 3), mini(S, cy + rp * 3)):
		for x in range(maxi(0, cx - rp * 3), mini(S, cx + rp * 3)):
			var d := Vector2(float(x - cx) / (r * S), float(y - cy) / (r * S)).length()
			var a := exp(-d * d) * intens
			if a < 0.01: continue
			_add(img, x, y, col, clampf(a, 0, 1))

func _horn(img: Image, base: Vector2, s: float, cfg: Dictionary) -> void:
	var dark: Color = cfg["base"].darkened(0.2); var rim: Color = cfg["rim"]
	var steps := 46
	for i in steps:
		var t := float(i) / steps
		var ang := (-1.4 + 0.7 * t) * s                        # se courbe vers l'extérieur puis haut
		var px := base.x + s * (0.02 + 0.10 * t) * cos(ang * 0.0 + 1.0) + s * 0.06 * t
		var py := base.y - 0.16 * t - 0.02 * sin(t * 3.0)
		var w := (1.0 - t) * 0.028 + 0.004
		_disc(img, Vector2(px, py), w, dark.lerp(rim, t * 0.5))
		if t > 0.5: _disc(img, Vector2(px, py), w * 0.4, rim)  # pointe lumineuse

func _wing(img: Image, c: Vector2, s: float, cfg: Dictionary, thr: float) -> void:
	# Éventail de 3 « plumes » anguleuses derrière le corps.
	var dark: Color = cfg["base"].darkened(0.1); var rim: Color = cfg["rim"]
	for k in 3:
		var ang := (-0.5 - 0.35 * k) * s
		var len := 0.22 - 0.03 * k
		for i in 40:
			var t := float(i) / 40.0
			var px := c.x + s * 0.02 + cos(ang) * len * t
			var py := c.y + sin(ang) * len * t
			var w := (1.0 - t) * 0.022 + 0.003
			_disc_bg(img, Vector2(px, py), w, dark, rim, t)

func _halo(img: Image, c: Vector2, cfg: Dictionary) -> void:
	var rim: Color = cfg["rim"]
	var R := 0.14
	# Anneau.
	for i in 220:
		var ang := TAU * i / 220.0
		_disc(img, Vector2(c.x + cos(ang) * R, c.y + sin(ang) * R * 1.0), 0.010, rim)
	# Rayons.
	for i in 24:
		var ang := TAU * i / 24.0
		for j in range(int(R * S) + 4, int(R * S) + 40, 2):
			var px := c.x + cos(ang) * (float(j) / S)
			var py := c.y + sin(ang) * (float(j) / S)
			var fade := 1.0 - (float(j) / S - R) / 0.08
			_add(img, int(px * S), int(py * S), rim, clampf(fade * 0.5, 0, 1))

func _stars(img: Image, blobs: Array) -> void:
	var rng := 12345
	for i in 70:
		rng = (rng * 1103515245 + 12345) & 0x7fffffff
		var u := 0.35 + float(rng % 1000) / 1000.0 * 0.30
		rng = (rng * 1103515245 + 12345) & 0x7fffffff
		var v := 0.60 + float(rng % 1000) / 1000.0 * 0.32
		if _field(u, v, blobs) > 0.55:
			_add(img, int(u * S), int(v * S), Color(0.85, 0.92, 1.0), 0.8)

func _disc(img: Image, c: Vector2, r: float, col: Color) -> void:
	var cx := int(c.x * S); var cy := int(c.y * S); var rp := maxi(1, int(r * S))
	for y in range(maxi(0, cy - rp), mini(S, cy + rp + 1)):
		for x in range(maxi(0, cx - rp), mini(S, cx + rp + 1)):
			var d := Vector2(x - cx, y - cy).length() / float(rp)
			if d <= 1.0: _add(img, x, y, col, clampf((1.0 - d) * 1.5, 0, 1))

func _disc_bg(img: Image, c: Vector2, r: float, dark: Color, rim: Color, t: float) -> void:
	var cx := int(c.x * S); var cy := int(c.y * S); var rp := maxi(1, int(r * S))
	for y in range(maxi(0, cy - rp), mini(S, cy + rp + 1)):
		for x in range(maxi(0, cx - rp), mini(S, cx + rp + 1)):
			var d := Vector2(x - cx, y - cy).length() / float(rp)
			if d <= 1.0:
				var c2 := dark.lerp(rim, (1.0 - d) * t * 0.6)
				_add(img, x, y, c2, clampf((1.0 - d) * 1.2, 0, 1) * 0.9)

## Bruit de valeur lissé (grain de matière).
func _grain(x: float, y: float) -> float:
	var x0 := int(floor(x)); var y0 := int(floor(y))
	var fx := x - x0; var fy := y - y0
	fx = fx * fx * (3.0 - 2.0 * fx); fy = fy * fy * (3.0 - 2.0 * fy)
	var a: float = lerp(_h2(x0, y0), _h2(x0 + 1, y0), fx)
	var b: float = lerp(_h2(x0, y0 + 1), _h2(x0 + 1, y0 + 1), fx)
	return lerp(a, b, fy)

func _h2(ix: int, iy: int) -> float:
	var n := ix * 374761393 + iy * 668265263
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0x7fffffff) / float(0x7fffffff)

func _add(img: Image, x: int, y: int, col: Color, a: float) -> void:
	if x < 0 or y < 0 or x >= S or y >= S or a <= 0.0: return
	var d := img.get_pixel(x, y)
	var na := a + d.a * (1.0 - a)                       # src-over (gère le fond transparent)
	if na < 0.001:
		img.set_pixel(x, y, Color(0, 0, 0, 0)); return
	var r := (col.r * a + d.r * d.a * (1.0 - a)) / na
	var g := (col.g * a + d.g * d.a * (1.0 - a)) / na
	var b := (col.b * a + d.b * d.a * (1.0 - a)) / na
	img.set_pixel(x, y, Color(r, g, b, na))
