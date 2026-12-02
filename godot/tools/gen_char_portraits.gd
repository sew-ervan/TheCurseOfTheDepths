extends SceneTree
## Génère des PORTRAITS ORIGINAUX pour les BOSS 0/1 (Roi Gobelin, Roi Liche) et les 6 CLASSES
## (chevalier, assassin, mage, berserker, rôdeur, paladin). Remplace les illustrations « IA locale »
## à provenance non documentée. 100 % procédural (API Image de Godot), MÊME cœur de rendu que
## tools/gen_boss_portraits.gd (silhouette par METABALLS distincte + ombrage directionnel/relief +
## occlusion + LISERÉ + VFX d'identité + fond transparent avec aura douce). Chaque sujet garde son
## identité : le Gobelin reste un roi gobelin trapu (oreilles, crocs, couronne), la Liche un souverain
## mort-vivant (crâne, orbites rougeoyantes, couronne d'os), et chaque classe a une SILHOUETTE de
## coiffe propre (heaume / capuche pointue / chapeau conique / cornes / capuche+plume / heaume à
## crête+halo). Œuvre originale du projet.
## Arg 1 = outdir ; arg 2 = cible ("all" ou une clé). Sortie : <outdir>/<fichier>.
const S := 512

func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var outdir: String = a[0] if a.size() > 0 else "user://"
	var only: String = a[1] if a.size() > 1 else "all"
	for key: String in SUBJECTS.keys():
		if only != "all" and only != key:
			continue
		var img := _render(SUBJECTS[key])
		var p: String = outdir.path_join(SUBJECTS[key]["file"])
		img.save_png(p)
		print("généré ", key, " -> ", SUBJECTS[key]["file"])
	quit()

# base (ombre), mid, hi (lumière) ; rim (liseré) ; bg (inutilisé, fond transparent) ; eye (lueur).
# blobs : [x, y, rx, ry, w] (x symétrisé auto autour de 0.5). kind : voir _features.
var SUBJECTS := {
	# ---- BOSS 0 : Roi Gobelin (caverne, vert) : figure trapue + grandes oreilles + couronne + crocs
	"gobelin": {
		"file": "boss_roi_gobelin.png",
		"base": Color(0.09,0.14,0.07), "mid": Color(0.33,0.52,0.20), "hi": Color(0.64,0.84,0.42),
		"rim": Color(0.72,0.98,0.40), "bg": Color(0.06,0.09,0.05), "eye": Color(1.0,0.82,0.22),
		"kind": "goblin", "frame": "figure",
		"blobs": [
			[0.5,0.33,0.105,0.095,1.0],                 # tête large
			[0.5,0.60,0.21,0.18,1.0],                   # torse trapu
			[0.73,0.56,0.095,0.14,0.92],                # bras/épaule (miroir)
			[0.60,0.83,0.10,0.15,0.9],                  # jambe (miroir)
		],
	},
	# ---- BOSS 1 : Roi Liche (mort-vivant, froid) : figure élancée en robe + crâne + couronne d'os
	"liche": {
		"file": "boss_roi_liche.png",
		"base": Color(0.10,0.10,0.16), "mid": Color(0.40,0.42,0.50), "hi": Color(0.80,0.82,0.88),
		"rim": Color(0.40,0.92,1.0), "bg": Color(0.06,0.06,0.10), "eye": Color(0.35,1.0,0.90),
		"kind": "lich", "frame": "figure",
		"blobs": [
			[0.5,0.26,0.075,0.095,1.0],                 # crâne
			[0.5,0.52,0.125,0.20,1.0],                  # buste (robe haute)
			[0.5,0.83,0.17,0.20,0.9],                   # robe évasée
			[0.67,0.56,0.06,0.17,0.72],                 # manche (miroir)
		],
	},
	# ================= CLASSES (bustes : tête + épaules, coiffe = silhouette propre) =================
	# Bustes : MÊME ossature (tête + cou-pont + épaules larges qui sortent du bas du cadre) pour une
	# lecture homogène ; la COIFFE (blobs du haut) donne la silhouette propre à chaque classe.
	# Ossature de buste partagée : tête RONDE distincte (0.34) + cou COURT (0.47) + torse plein qui
	# s'élargit et SORT du bas du cadre (épaules 0.80 + ancrage bas 0.99). Coiffe = blobs du haut.
	"knight": {
		"file": "portrait_knight.png",
		"base": Color(0.10,0.12,0.17), "mid": Color(0.31,0.39,0.53), "hi": Color(0.64,0.74,0.90),
		"rim": Color(0.55,0.76,1.0), "bg": Color(0.07,0.08,0.11), "eye": Color(0.70,0.90,1.0),
		"kind": "knight", "frame": "bust",
		"blobs": [
			[0.5,0.34,0.12,0.12,1.0],                   # heaume (tête)
			[0.5,0.26,0.12,0.06,0.8],                   # dôme du heaume
			[0.5,0.52,0.09,0.11,0.9],                   # cou (pont large)
			[0.5,0.76,0.30,0.21,1.0],                   # épaules/plastron
			[0.73,0.73,0.12,0.11,0.9],                  # épaulière (miroir)
			[0.5,0.99,0.20,0.14,0.9],                   # ancrage bas (sort du cadre)
		],
	},
	"assassin": {
		"file": "portrait_assassin.png",
		"base": Color(0.09,0.05,0.09), "mid": Color(0.40,0.16,0.27), "hi": Color(0.70,0.38,0.52),
		"rim": Color(0.92,0.32,0.56), "bg": Color(0.06,0.04,0.07), "eye": Color(1.0,0.30,0.42),
		"kind": "assassin", "frame": "bust",
		"blobs": [
			[0.5,0.34,0.115,0.12,1.0],                  # tête (sous capuche)
			[0.5,0.19,0.055,0.085,0.9],                 # pointe de capuche
			[0.63,0.34,0.055,0.10,0.7],                 # pan de capuche (miroir)
			[0.5,0.52,0.085,0.11,0.9],                  # cou (pont large)
			[0.5,0.76,0.27,0.21,1.0],                   # épaules (lithe)
			[0.70,0.72,0.10,0.10,0.88],                 # épaulière (miroir)
			[0.5,0.99,0.18,0.14,0.9],                   # ancrage bas
		],
	},
	"mage": {
		"file": "portrait_mage.png",
		"base": Color(0.08,0.12,0.20), "mid": Color(0.16,0.33,0.58), "hi": Color(0.48,0.70,0.96),
		"rim": Color(0.42,0.72,1.0), "bg": Color(0.05,0.08,0.13), "eye": Color(0.75,0.96,1.0),
		"kind": "mage", "frame": "bust",
		"blobs": [
			[0.5,0.35,0.11,0.115,1.0],                  # tête
			[0.5,0.06,0.025,0.05,0.8],                  # pointe du chapeau
			[0.5,0.13,0.05,0.06,0.9],                   # chapeau (milieu)
			[0.5,0.22,0.105,0.04,1.0],                  # large bord du chapeau
			[0.5,0.52,0.085,0.11,0.9],                  # cou (pont large)
			[0.5,0.76,0.28,0.21,1.0],                   # épaules (robe)
			[0.73,0.74,0.11,0.10,0.88],                 # épaulière (miroir)
			[0.5,0.99,0.20,0.14,0.9],                   # ancrage bas
		],
	},
	"berserker": {
		"file": "portrait_berserker.png",
		"base": Color(0.14,0.04,0.03), "mid": Color(0.70,0.24,0.18), "hi": Color(0.96,0.52,0.36),
		"rim": Color(1.0,0.42,0.26), "bg": Color(0.09,0.03,0.02), "eye": Color(1.0,0.86,0.30),
		"kind": "berserker", "frame": "bust",
		"blobs": [
			[0.5,0.35,0.125,0.125,1.0],                 # tête
			[0.5,0.52,0.10,0.11,0.9],                   # cou épais (pont)
			[0.5,0.77,0.33,0.22,1.0],                   # épaules massives (nues)
			[0.80,0.72,0.13,0.12,0.92],                 # deltoïde énorme (miroir)
			[0.5,0.99,0.22,0.14,0.9],                   # ancrage bas
		],
	},
	"ranger": {
		"file": "portrait_ranger.png",
		"base": Color(0.07,0.12,0.08), "mid": Color(0.24,0.57,0.35), "hi": Color(0.57,0.86,0.62),
		"rim": Color(0.50,0.96,0.56), "bg": Color(0.05,0.09,0.06), "eye": Color(0.82,1.0,0.72),
		"kind": "ranger", "frame": "bust",
		"blobs": [
			[0.5,0.35,0.115,0.12,1.0],                  # tête
			[0.5,0.22,0.125,0.085,0.95],                # capuche (coiffe arrondie)
			[0.60,0.42,0.055,0.13,0.62],                # pan de capuche qui retombe (miroir)
			[0.5,0.52,0.085,0.11,0.9],                  # cou (pont large)
			[0.5,0.76,0.27,0.21,1.0],                   # épaules
			[0.70,0.72,0.10,0.10,0.88],                 # épaulière (miroir)
			[0.5,0.99,0.18,0.14,0.9],                   # ancrage bas
		],
	},
	"paladin": {
		"file": "portrait_paladin.png",
		"base": Color(0.14,0.11,0.05), "mid": Color(0.56,0.43,0.14), "hi": Color(0.98,0.88,0.56),
		"rim": Color(1.0,0.90,0.45), "bg": Color(0.09,0.07,0.03), "eye": Color(1.0,0.97,0.70),
		"kind": "paladin", "frame": "bust",
		"blobs": [
			[0.5,0.34,0.12,0.12,1.0],                   # heaume (tête)
			[0.5,0.26,0.12,0.06,0.8],                   # dôme du heaume
			[0.5,0.15,0.032,0.095,0.9],                 # crête du heaume (plus marquée)
			[0.5,0.52,0.09,0.11,0.9],                   # cou (pont large)
			[0.5,0.80,0.30,0.20,1.0],                   # plastron
			[0.73,0.73,0.12,0.11,0.9],                  # épaulière (miroir)
			[0.5,0.99,0.20,0.14,0.9],                   # ancrage bas
		],
	},
}

func _render(cfg: Dictionary) -> Image:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var blobs: Array = cfg["blobs"]
	var base: Color = cfg["base"]; var mid: Color = cfg["mid"]; var hi: Color = cfg["hi"]
	var rim: Color = cfg["rim"]
	var thr := 0.55
	var ld := Vector2(-0.55, -0.83)   # lumière haut-gauche
	for yy in S:
		for xx in S:
			var u := float(xx) / S; var v := float(yy) / S
			var f := _field(u, v, blobs)
			if f < thr - 0.05:
				var go := smoothstep(thr - 0.13, thr - 0.05, f) * 0.36
				img.set_pixel(xx, yy, Color(rim.r, rim.g, rim.b, go)); continue
			var alpha := smoothstep(thr - 0.05, thr + 0.008, f)
			var h := clampf((f - thr) * 2.4, 0.0, 1.0)
			var e := 0.004
			var gx := _field(u + e, v, blobs) - _field(u - e, v, blobs)
			var gy := _field(u, v + e, blobs) - _field(u, v - e, blobs)
			var n := Vector2(-gx, -gy)
			if n.length() > 0.0001: n = n.normalized()
			var diff := clampf(n.dot(ld) * 0.5 + 0.5, 0.0, 1.0)
			var vgrad := 1.0 - v * 0.33
			var grain := (_grain(u * 60.0, v * 60.0) - 0.5) * 0.14
			var shade := clampf((0.14 + 1.08 * diff) * (0.40 + 0.75 * h) * vgrad + grain, 0.0, 1.0)
			var col := base.lerp(mid, clampf(shade * 1.6, 0, 1)).lerp(hi, clampf((shade - 0.58) * 2.6, 0, 1))
			var rimf := pow(1.0 - h, 4.0) * smoothstep(0.25, 0.7, alpha)
			col = col.lerp(rim, clampf(rimf * 1.0, 0, 1))
			var cura := img.get_pixel(xx, yy).a
			img.set_pixel(xx, yy, Color(col.r, col.g, col.b, maxf(alpha, cura * (1.0 - alpha))))
	_features(img, cfg, blobs, thr)
	return img

func _field(u: float, v: float, blobs: Array) -> float:
	var f := 0.0
	for b in blobs:
		for sx in [1.0, -1.0]:
			var bx: float = 0.5 + (float(b[0]) - 0.5) * sx
			if sx < 0 and abs(float(b[0]) - 0.5) < 0.012:
				continue
			var dx := (u - bx) / float(b[2])
			var dy := (v - float(b[1])) / float(b[3])
			f += float(b[4]) * exp(-(dx * dx + dy * dy))
	return f

func _features(img: Image, cfg: Dictionary, blobs: Array, thr: float) -> void:
	var kind := String(cfg["kind"])
	var eye: Color = cfg["eye"]; var rim: Color = cfg["rim"]; var hi: Color = cfg["hi"]
	# Repère tête : pour un buste, le blob de tête n'est pas le 1er (coiffe d'abord). On cherche le
	# blob le plus large près du haut comme "tête" ; sinon on prend le 1er (figures de boss).
	var head: Array = _head_blob(cfg, blobs)
	var hx := 0.5
	var hy: float = float(head[1])
	var hrx: float = float(head[2])
	var draw_eyes := true
	match kind:
		"goblin":
			# Grandes oreilles pointues sur les côtés de la tête.
			for s in [-1.0, 1.0]:
				_ear(img, Vector2(hx + s * (hrx * 0.85), hy - 0.01), s, cfg)
			# Couronne dentelée dorée assise sur le front.
			_crown(img, hx, hy - hrx * 0.45, hrx, 5, Color(1.0,0.84,0.3), cfg)
			# Deux crocs clairs sous la bouche.
			for s in [-1.0, 1.0]:
				_disc(img, Vector2(hx + s * 0.028, hy + hrx * 0.62), 0.011, Color(0.95,0.96,0.85))
		"lich":
			# Orbites creuses rougeoyantes (cyan nécromantique) : socle sombre + lueur centrale.
			draw_eyes = false
			for s in [-1.0, 1.0]:
				_socket(img, Vector2(hx + s * 0.032, hy + 0.004), 0.019, eye)
			# Couronne d'os/fer à pointes + gemmes, assise sur le front.
			_crown(img, hx, hy - hrx * 0.55, hrx * 1.05, 5, Color(0.85,0.88,0.80), cfg)
			# Fente de mâchoire (bouche de crâne).
			for k in 4:
				_disc(img, Vector2(hx + (k - 1.5) * 0.016, hy + hrx * 0.70), 0.006, cfg["base"].darkened(0.3))
		"knight":
			# Fente de visière : bande sombre horizontale, yeux lumineux derrière.
			_visor(img, hx, hy + 0.005, hrx, cfg)
			draw_eyes = false
			_glow(img, Vector2(hx - 0.035, hy + 0.006), 0.010, eye, 1.0)
			_glow(img, Vector2(hx + 0.035, hy + 0.006), 0.010, eye, 1.0)
			# Plumet vertical bleu-blanc au sommet.
			_plume(img, Vector2(hx, hy - hrx * 0.95), Color(0.80,0.90,1.0), rim)
		"assassin":
			# Visage dans l'ombre : on assombrit la zone du visage, yeux = éclats vifs.
			_shadow_face(img, hx, hy + 0.01, hrx, cfg)
			draw_eyes = false
			_glow(img, Vector2(hx - 0.034, hy + 0.0), 0.0095, eye, 1.0)
			_glow(img, Vector2(hx + 0.034, hy + 0.0), 0.0095, eye, 1.0)
		"mage":
			# Étoile sur le chapeau + yeux calmes ; barbe suggérée par une zone claire basse.
			_star_mark(img, Vector2(hx, 0.185), 0.03, Color(0.85,0.95,1.0))
			_beard(img, hx, hy + hrx * 0.5, hrx, hi)
		"berserker":
			# Deux grandes cornes recourbées + peinture de guerre sous les yeux.
			for s in [-1.0, 1.0]:
				_horn(img, Vector2(hx + s * (hrx * 0.55), hy - hrx * 0.70), s, cfg)
			for s in [-1.0, 1.0]:
				_warpaint(img, hx + s * 0.04, hy + hrx * 0.35, s, cfg["rim"])
		"ranger":
			# Ombre douce de capuche sur le front, puis plume plantée en biais sur le côté.
			_shadow_face(img, hx, hy - hrx * 0.15, hrx, cfg, 0.40)
			_feather(img, Vector2(hx + hrx * 1.05, hy - hrx * 0.1), 1.0, Color(0.70,1.0,0.68), cfg["base"])
		"paladin":
			# Halo rayonnant au-dessus/derrière la tête + petites ailes de heaume + crête lumineuse.
			_halo(img, Vector2(hx, hy - 0.09), cfg)
			for s in [-1.0, 1.0]:
				_helm_wing(img, Vector2(hx + s * hrx * 0.9, hy - 0.01), s, cfg)
			# Accent lumineux le long de la crête.
			for i in 10:
				_disc(img, Vector2(hx, hy - hrx * 0.5 - i * 0.022), 0.006, hi)
	if draw_eyes:
		_glow(img, Vector2(hx - 0.035, hy + 0.005), 0.012, eye, 1.0)
		_glow(img, Vector2(hx + 0.035, hy + 0.005), 0.012, eye, 1.0)

## Choisit le blob "tête" : pour un buste, le blob le plus large situé dans le tiers supérieur ;
## pour une figure, le 1er blob.
func _head_blob(cfg: Dictionary, blobs: Array) -> Array:
	if String(cfg.get("frame", "figure")) != "bust":
		return blobs[0]
	var best: Array = blobs[0]; var bestw := -1.0
	for b in blobs:
		if float(b[1]) <= 0.52:
			var area: float = float(b[2]) * float(b[3])
			if area > bestw:
				bestw = area; best = b
	return best

# ---------------- helpers de dessin (src-over, bornés) ----------------

func _glow(img: Image, c: Vector2, r: float, col: Color, intens: float) -> void:
	var cx := int(c.x * S); var cy := int(c.y * S); var rp := int(r * S)
	for y in range(maxi(0, cy - rp * 3), mini(S, cy + rp * 3)):
		for x in range(maxi(0, cx - rp * 3), mini(S, cx + rp * 3)):
			var d := Vector2(float(x - cx) / (r * S), float(y - cy) / (r * S)).length()
			var a := exp(-d * d) * intens
			if a < 0.01: continue
			_add(img, x, y, col, clampf(a, 0, 1))

func _disc(img: Image, c: Vector2, r: float, col: Color) -> void:
	var cx := int(c.x * S); var cy := int(c.y * S); var rp := maxi(1, int(r * S))
	for y in range(maxi(0, cy - rp), mini(S, cy + rp + 1)):
		for x in range(maxi(0, cx - rp), mini(S, cx + rp + 1)):
			var d := Vector2(x - cx, y - cy).length() / float(rp)
			if d <= 1.0: _add(img, x, y, col, clampf((1.0 - d) * 1.5, 0, 1))

## Oreille de gobelin : triangle pointu allongé vers l'extérieur-haut.
func _ear(img: Image, base: Vector2, s: float, cfg: Dictionary) -> void:
	var dark: Color = cfg["base"]; var mid: Color = cfg["mid"]; var rim: Color = cfg["rim"]
	var steps := 42
	for i in steps:
		var t := float(i) / steps
		var px := base.x + s * (0.03 + 0.11 * t)
		var py := base.y - 0.03 - 0.10 * t
		var w := (1.0 - t) * 0.040 + 0.003
		_disc(img, Vector2(px, py), w, dark.lerp(mid, 0.6).lerp(rim, t * 0.5))

## Crâne/orbite : socle sombre creusé + lueur froide au centre.
func _socket(img: Image, c: Vector2, r: float, eye: Color) -> void:
	_disc(img, c, r, Color(0.02, 0.03, 0.03, 1.0))
	_glow(img, c, r * 0.7, eye, 1.0)

## Couronne : bandeau continu + pointes triangulaires (gemmes aux pointes). cx,cy = base du bandeau.
func _crown(img: Image, cx: float, cy: float, rx: float, n: int, col: Color, cfg: Dictionary) -> void:
	var lich := String(cfg["kind"]) == "lich"
	var gem: Color = cfg["eye"]
	# Bandeau continu (fondu aux extrémités), seulement là où le crâne est opaque.
	var bw := int(rx * 1.45 * S)
	for i in range(-bw, bw + 1):
		var x := int(cx * S) + i
		var edge := 1.0 - absf(float(i) / float(bw))
		for dy in range(-8, 9):
			var y := int(cy * S) + dy
			if x < 0 or y < 0 or x >= S or y >= S: continue
			if img.get_pixel(x, y).a < 0.5: continue
			_add(img, x, y, col.darkened(0.15), clampf((1.0 - absf(float(dy)) / 9.0) * smoothstep(0.0, 0.25, edge), 0, 1) * 0.95)
	# Pointes triangulaires (plus hautes au centre).
	for k in n:
		var t := float(k) / float(n - 1) - 0.5           # -0.5..0.5
		var px := cx + t * rx * 1.45
		var hh := 0.036 - 0.013 * absf(t) * 2.0          # centre plus haut
		for j in 11:
			var tj := float(j) / 11.0
			_disc(img, Vector2(px, cy - 0.004 - hh * tj), (1.0 - tj) * 0.012 + 0.002, col.lerp(col.lightened(0.35), tj))
		_disc(img, Vector2(px, cy - 0.004 - hh), 0.006, gem if lich else col.lightened(0.45))

## Visière de heaume : bande sombre horizontale, BORNÉE au heaume et aux pixels opaques.
func _visor(img: Image, cx: float, cy: float, rx: float, cfg: Dictionary) -> void:
	var dark: Color = cfg["base"].darkened(0.35)
	var wseg := int(rx * 0.82 * S)
	for i in range(-wseg, wseg + 1):
		var x := int(cx * S) + i
		var edge := 1.0 - absf(float(i) / float(wseg))
		for dy in range(-6, 7):
			var y := int(cy * S) + dy
			if x < 0 or y < 0 or x >= S or y >= S: continue
			if img.get_pixel(x, y).a < 0.5: continue
			_add(img, x, y, dark, clampf(1.0 - absf(float(dy)) / 7.0, 0, 1) * 0.85 * smoothstep(0.0, 0.18, edge))

## Zone de visage assombrie (capuche/ombre) : atténuation radiale sous la coiffe.
func _shadow_face(img: Image, cx: float, cy: float, rx: float, cfg: Dictionary, strength := 0.6) -> void:
	var rp := int(rx * 0.95 * S)
	var dark: Color = cfg["base"].darkened(0.2)
	for y in range(maxi(0, int(cy * S) - rp), mini(S, int(cy * S) + rp)):
		for x in range(maxi(0, int(cx * S) - rp), mini(S, int(cx * S) + rp)):
			if img.get_pixel(x, y).a < 0.5: continue
			var d := Vector2(float(x) / S - cx, float(y) / S - cy).length() / (rx * 0.95)
			if d <= 1.0:
				_add(img, x, y, dark, clampf((1.0 - d) * strength, 0, 1))

## Crête/plumet vertical (heaume) : triangle effilé vers le haut.
func _plume(img: Image, base: Vector2, col: Color, rim: Color) -> void:
	for i in 32:
		var t := float(i) / 32.0
		var py := base.y - 0.11 * t
		var w := (1.0 - t) * 0.028 + 0.004               # large à la base, pointe fine
		_disc(img, Vector2(base.x, py), w, col.lerp(rim, t * 0.5))

## Étoile à 5 branches.
func _star_mark(img: Image, c: Vector2, r: float, col: Color) -> void:
	for k in 5:
		var ang := -PI / 2.0 + TAU * k / 5.0
		for j in 16:
			var t := float(j) / 16.0
			_disc(img, Vector2(c.x + cos(ang) * r * t, c.y + sin(ang) * r * t), 0.006 * (1.0 - t) + 0.002, col)
	_disc(img, c, 0.012, col)

## Barbe suggérée (mage) : masse claire sous le visage.
func _beard(img: Image, cx: float, cy: float, rx: float, hi: Color) -> void:
	var rp := int(rx * 0.8 * S)
	for y in range(maxi(0, int(cy * S)), mini(S, int(cy * S) + rp)):
		for x in range(maxi(0, int(cx * S) - rp), mini(S, int(cx * S) + rp)):
			if img.get_pixel(x, y).a < 0.5: continue
			var dx := (float(x) / S - cx) / (rx * 0.8)
			var dy := (float(y) / S - cy) / (rx * 0.9)
			var d := sqrt(dx * dx + dy * dy)
			if d <= 1.0 and float(y) / S > cy:
				_add(img, x, y, hi.lightened(0.15), clampf((1.0 - d) * 0.5, 0, 1))

## Peinture de guerre : trait diagonal vif.
func _warpaint(img: Image, x0: float, y0: float, s: float, col: Color) -> void:
	for i in 14:
		var t := float(i) / 14.0
		_disc(img, Vector2(x0 + s * 0.01 * t, y0 + 0.05 * t), 0.008 * (1.0 - t * 0.4), col)

## Plume de rôdeur : forme de feuille en biais (large au milieu, pointe en haut) + nervure claire.
func _feather(img: Image, base: Vector2, s: float, col: Color, dark: Color) -> void:
	var dir := Vector2(0.42, -0.91).normalized()         # part en haut-extérieur
	for i in 48:
		var t := float(i) / 48.0
		var c := base + dir * (0.20 * t)
		var w := sin(t * PI) * 0.028 + 0.003             # ventre au milieu, effilé aux bouts
		_disc(img, c, w, dark.lerp(col, 0.3 + t * 0.5))
	# Nervure centrale claire.
	for i in 48:
		var t := float(i) / 48.0
		_disc(img, base + dir * (0.20 * t), 0.004, col.lightened(0.3))

## Petite aile latérale de heaume (paladin).
func _helm_wing(img: Image, base: Vector2, s: float, cfg: Dictionary) -> void:
	var rim: Color = cfg["rim"]; var hi: Color = cfg["hi"]
	for k in 3:
		var ang := (-0.3 - 0.28 * k) * 1.0
		var len := 0.075 - 0.015 * k
		for i in 22:
			var t := float(i) / 22.0
			var px := base.x + s * (0.012 + cos(ang) * len * t)
			var py := base.y - sin(ang) * len * t
			var w := (1.0 - t) * 0.012 + 0.002
			_disc(img, Vector2(px, py), w, hi.lerp(rim, t))

## Corne recourbée (berserker ; identique au cœur boss).
func _horn(img: Image, base: Vector2, s: float, cfg: Dictionary) -> void:
	var dark: Color = cfg["base"].darkened(0.1); var rim: Color = cfg["rim"]
	var bone := Color(0.90, 0.88, 0.78)
	var steps := 48
	for i in steps:
		var t := float(i) / steps
		var px := base.x + s * (0.03 + 0.12 * t) + s * 0.05 * t * t
		var py := base.y - 0.17 * t - 0.02 * sin(t * 3.0)
		var w := (1.0 - t) * 0.030 + 0.004
		_disc(img, Vector2(px, py), w, dark.lerp(bone, t * 0.7))
		if t > 0.55: _disc(img, Vector2(px, py), w * 0.4, rim)

func _halo(img: Image, c: Vector2, cfg: Dictionary) -> void:
	var rim: Color = cfg["rim"]
	var R := 0.15
	for i in 220:
		var ang := TAU * i / 220.0
		_disc(img, Vector2(c.x + cos(ang) * R, c.y + sin(ang) * R), 0.009, rim)
	for i in 24:
		var ang := TAU * i / 24.0
		for j in range(int(R * S) + 4, int(R * S) + 36, 2):
			var px := c.x + cos(ang) * (float(j) / S)
			var py := c.y + sin(ang) * (float(j) / S)
			var fade := 1.0 - (float(j) / S - R) / 0.075
			_add(img, int(px * S), int(py * S), rim, clampf(fade * 0.45, 0, 1))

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
	var na := a + d.a * (1.0 - a)
	if na < 0.001:
		img.set_pixel(x, y, Color(0, 0, 0, 0)); return
	var r := (col.r * a + d.r * d.a * (1.0 - a)) / na
	var g := (col.g * a + d.g * d.a * (1.0 - a)) / na
	var b := (col.b * a + d.b * d.a * (1.0 - a)) / na
	img.set_pixel(x, y, Color(r, g, b, na))
