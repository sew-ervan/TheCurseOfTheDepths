extends RefCounted
## BOÎTE À OUTILS de modélisation NEXT : textures de matière PROCÉDURALES (générées une fois, aucun
## asset tiers), contour sombre des personnages, squelette humanoïde articulé (hanches, genoux,
## buste, épaules, coudes) partagé par les héros, les monstres et les boss bipèdes.

static var _tex := {}
static var _outline: StandardMaterial3D = null
static var shots := {}           # formes de tir fusionnées de la salle (NextActor._projectile)

## Profil du rendu 3D : 0 Faible, 1 Moyen, 2 Élevé, 3 Ultra (valeurs : GfxProfile.NEXT).
static func quality() -> int:
	return int(GameData.next_quality)

static func gfx() -> Dictionary:
	return GameData.Gfx.next(GameData.next_quality)

## Changement de profil : les matières sont refabriquées à leur nouvelle finesse.
static func reset_cache() -> void:
	_tex.clear()
	_outline = null
	_lib.clear()

## Matières PROCÉDURALES répétables, en trois cartes tirées d'un même relief : teinte (grain), pentes (bump)
## et brillance (gloss). C'est la brillance INÉGALE (usure, traces, fil du tissu) qui distingue un métal
## d'un cuir ; avec une seule valeur par matière, tout avait l'air modelé dans la même pâte.
## kind : "stone", "cloth", "skin", "metal", "wood".
const LO := {"stone": 0.55, "cloth": 0.66, "metal": 0.72, "wood": 0.52, "skin": 0.8}

static func _noise_img(sd: int, px: int, freq: float, oct: int, cell := false) -> PackedByteArray:
	var n := FastNoiseLite.new()
	n.seed = sd
	n.fractal_octaves = oct
	n.frequency = freq * 96.0 / px               # même motif à toutes les finesses
	if cell:
		n.noise_type = FastNoiseLite.TYPE_CELLULAR
	var im := n.get_seamless_image(px, px)
	im.convert(Image.FORMAT_L8)
	return im.get_data()

## Construit les trois cartes d'une matière (une fois par profil graphique).
static func _weave(kind: String) -> void:
	var px := int(gfx().tex)
	var sd: int = hash(kind) % 9999
	var big := _noise_img(sd, px, 0.03, 3)                                          # grandes taches : usure, crasse
	var fine := _noise_img(sd + 1, px, 0.16, 4)
	var cell := _noise_img(sd + 2, px, 0.05, 3, true) if kind in ["stone", "skin", "metal"] else fine
	var hgt := PackedByteArray()
	var rgh := PackedByteArray()
	var alb := PackedByteArray()
	hgt.resize(px * px); rgh.resize(px * px); alb.resize(px * px)
	var lo: float = LO.get(kind, 0.8)
	var th := TAU * (px / 8) / px                # fils du tissu : 8 points par motif, raccord exact
	for y in px:
		var sy := sin(y * th)
		for x in px:
			var i := y * px + x
			var b := big[i] / 255.0
			var f := fine[i] / 255.0
			var c := cell[i] / 255.0
			var h := f
			var r := 1.0
			var v := 0.0
			match kind:
				"cloth":                              # armure toile : fils dessus, dessous
					h = 0.5 + 0.16 * sin(x * th) * sy + 0.5 * (f - 0.5)
					r = 0.86 + 0.14 * b
					v = 0.55 * b + 0.45 * h
				"metal":                              # martelage large, rayures fines, poli inégal
					var line := fine[((y / 3) % px) * px + (x * 5 + y) % px] / 255.0
					h = 0.75 - 0.35 * absf(c - 0.5) + (0.16 * (line - 0.5))
					r = clampf(0.42 + 0.75 * absf(b - 0.45) * 2.0 + 0.25 * (line - 0.5), 0.25, 1.0)
					v = 0.45 + 0.55 * b
				"wood":                               # fibres couchées dans le sens de la pièce
					var fib := fine[(((y / 6) % px) * px + x)] / 255.0
					h = 0.65 * fib + 0.35 * f
					r = 0.75 + 0.25 * fib
					v = 0.3 * b + 0.7 * fib
				"stone":
					h = 0.55 * c + 0.45 * f
					r = 0.82 + 0.18 * f
					v = 0.5 * c + 0.3 * b + 0.2 * f
				_:                                    # peau : pores, zones plus mates
					h = 0.55 + 0.25 * (c - 0.5) + 0.2 * (f - 0.5)
					r = 0.72 + 0.28 * b
					v = 0.7 * b + 0.3 * f
			hgt[i] = int(clampf(h, 0.0, 1.0) * 255.0)
			rgh[i] = int(clampf(r, 0.0, 1.0) * 255.0)
			alb[i] = int(clampf(lo + (1.0 - lo) * v * 1.25, 0.0, 1.0) * 255.0)
	for q in [["", alb], ["_r", rgh]]:
		var im := Image.create_from_data(px, px, false, Image.FORMAT_L8, q[1])
		im.generate_mipmaps()
		_tex[kind + q[0]] = ImageTexture.create_from_image(im)
	if quality() >= 1:
		var nm := Image.create_from_data(px, px, false, Image.FORMAT_L8, hgt)
		nm.convert(Image.FORMAT_RGBA8)
		nm.bump_map_to_normal_map({"stone": 4.0, "wood": 3.0, "cloth": 2.2, "metal": 1.6}.get(kind, 1.8) * px / 160.0)
		nm.generate_mipmaps()
		_tex[kind + "_n"] = ImageTexture.create_from_image(nm)

static func grain(kind: String) -> Texture2D:
	if not _tex.has(kind):
		_weave(kind)
	return _tex[kind]

## Relief (carte de normales) d'une matière — qualité moyenne et plus.
static func bump(kind: String) -> Texture2D:
	grain(kind)
	return _tex.get(kind + "_n")

## Brillance inégale d'une matière.
static func gloss(kind: String) -> Texture2D:
	grain(kind)
	return _tex[kind + "_r"]

## Contour sombre (coque inversée) : silhouette nette sur tous les décors. Nul en qualité basse.
static func outline() -> StandardMaterial3D:
	if quality() <= 0:
		return null
	if _outline == null:
		_outline = StandardMaterial3D.new()
		_outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_outline.albedo_color = Color(0.02, 0.015, 0.025)
		_outline.cull_mode = BaseMaterial3D.CULL_FRONT
		_outline.grow = true
		_outline.grow_amount = 0.009     # trait fin : sépare du décor sans cerner comme un dessin
	return _outline

## Matière d'un personnage ou d'un décor.
## Teinte une couleur vers `to` en gardant SA clarté : le fer reste plus clair que le cuir, les matières se
## distinguent encore sur un boss transformé (un simple mélange les ramène toutes à la même valeur).
static func tinted(c: Color, to: Color, k: float) -> Color:
	var lum := maxf(c.get_luminance(), 0.02)
	var f := clampf(lerpf(lum, to.get_luminance(), 0.35) / maxf(to.get_luminance(), 0.02), 0.3, 4.0)
	var t := Color(minf(to.r * f, 1.0), minf(to.g * f, 1.0), minf(to.b * f, 1.0), c.a)
	return c.lerp(t, k)

static func mat(col: Color, kind := "skin", rough := 0.8, metal := 0.0, tile := 1.2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.albedo_texture = grain(kind)
	m.uv1_triplanar = true
	m.vertex_color_use_as_albedo = true     # peinture par sommet des modèles sculptés (blanc sinon)
	m.set_meta("grain", kind)
	m.uv1_scale = Vector3.ONE * tile
	m.roughness = rough
	m.metallic = metal
	if quality() >= 1:
		m.roughness_texture = gloss(kind)
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.normal_enabled = true
		m.normal_texture = bump(kind)
		m.normal_scale = 0.7
	return m

## SQUELETTE HUMANOÏDE. o : h (échelle), w (carrure), skin/top/leg/boot/glove (matériaux),
## legs (bool), chest (bool). Renvoie {body, torso, head, hand_l, hand_r, back}. Renseigne le rig de `a`.
static func man(a, o: Dictionary) -> Dictionary:
	var s: float = o.get("h", 1.0)
	var w: float = o.get("w", 1.0)
	var q := sqrt(w)
	var skin: Material = o.skin
	var top: Material = o.get("top", skin)
	var leg: Material = o.get("leg", top)
	var boot: Material = o.get("boot", leg)
	var glove: Material = o.get("glove", skin)
	var arm: Material = o.get("arm", top)
	a._body = a._pivot(a, Vector3.ZERO)
	var bones: bool = o.get("bones", false)      # squelette : os fins et articulations, pas de chair
	if o.get("legs", true):
		for sx in [-1.0, 1.0]:
			if bones:
				var bh: Node3D = a._pivot(a._body, Vector3(0.13 * sx * w, 0.58, 0) * s)
				bh.set_meta("detail", 0.75)
				a._part(bh, a._sphere(0.055 * s), leg, Vector3.ZERO)
				a._part(bh, a._cyl(0.032 * s, 0.028 * s, 0.26 * s, 8), leg, Vector3(0, -0.14, 0) * s)
				var bk: Node3D = a._pivot(bh, Vector3(0, -0.28, 0) * s)
				bk.set_meta("detail", 0.75)
				a._part(bk, a._sphere(0.052 * s), leg, Vector3(0, 0, 0.008) * s)
				bone_between(a, bk, Vector3(0, -0.24, 0) * s, Vector3(0, -0.01, 0) * s, 0.042 * s, leg)
				bone_between(a, bk, Vector3(0.035 * sx, -0.03, -0.01) * s, Vector3(0.03 * sx, -0.24, -0.01) * s, 0.02 * s, leg)
				a._part(bk, a._sphere(0.045 * s), leg, Vector3(0, -0.25, -0.02) * s)
				for f in 3:
					bone_between(a, bk, Vector3(0, -0.255, 0) * s, Vector3(0.034 * (f - 1) + 0.01 * sx, -0.275, 0.17 - 0.015 * absf(f - 1)) * s, 0.026 * s, leg)
				a._legs.append(bh)
				a._knees.append(bk)
				continue
			var hip: Node3D = a._pivot(a._body, Vector3(0.13 * sx * w, 0.58, 0) * s)
			a._part(hip, a._capsule(0.105 * s * sqrt(w), 0.36 * s), leg, Vector3(0, -0.13, 0) * s)
			var knee: Node3D = a._pivot(hip, Vector3(0, -0.28, 0) * s)
			knee.set_meta("detail", 0.75)
			a._part(knee, a._cyl(0.088 * s * q, 0.062 * s * q, 0.28 * s), boot, Vector3(0, -0.12, 0) * s)
			a._part(knee, a._sphere(0.075 * s * q), boot, Vector3(0, -0.07, -0.025) * s)           # mollet
			a._part(knee, a._sphere(0.072 * s * q), boot, Vector3(0, -0.25, -0.02) * s)            # talon
			a._part(knee, a._sphere(0.082 * s * q), boot, Vector3(0.012 * sx, -0.252, 0.1) * s, Vector3(0, 0.12 * sx, 0), Vector3(1.0, 0.62, 1.4))
			if o.has("cop"):                       # genouillère et revers de botte
				a._part(knee, a._sphere(0.092 * s * q), o.cop, Vector3(0, 0.0, 0.035) * s, Vector3.ZERO, Vector3(1.0, 1.0, 0.75))
			if o.has("cuff"):
				a._part(knee, a._cyl(0.108 * s * q, 0.092 * s * q, 0.07 * s), o.cuff, Vector3(0, -0.05, 0) * s)
			a._legs.append(hip)
			a._knees.append(knee)
	var torso: Node3D = a._pivot(a._body, Vector3(0, 0.62, 0) * s)
	a._torso = torso
	torso.set_meta("detail", 0.8)
	if o.get("chest", true):
		a._part(torso, a._cyl(0.17 * w * s, 0.2 * w * s, 0.2 * s), leg, Vector3(0, 0.02, 0) * s, Vector3.ZERO, Vector3(1, 1, 0.75))
		a._part(torso, a._cyl(0.29 * w * s, 0.19 * w * s, 0.42 * s), top, Vector3(0, 0.28, 0) * s, Vector3.ZERO, Vector3(1, 1, 0.66))
		a._part(torso, a._sphere(0.2 * w * s), top, Vector3(0, 0.46, 0) * s, Vector3.ZERO, Vector3(1.4, 0.5, 0.85))
		a._part(torso, a._cyl(0.075 * s * q, 0.1 * s * q, 0.16 * s), skin, Vector3(0, 0.53, 0.0) * s)      # cou
		a._part(torso, a._cyl(0.1 * s * q, 0.27 * w * s, 0.1 * s), top, Vector3(0, 0.525, 0) * s, Vector3.ZERO, Vector3(1, 1, 0.66))      # trapèzes
	a._head = a._pivot(torso, Vector3(0, 0.62, 0.02) * s)
	a._head.set_meta("detail", 0.62)
	var out := {"body": a._body, "torso": torso, "head": a._head}
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var sh: Node3D = a._pivot(torso, Vector3(0.33 * sx * w, 0.45, 0) * s)
		if bones:
			a._part(sh, a._sphere(0.052 * s), arm, Vector3.ZERO)
			a._part(sh, a._cyl(0.026 * s, 0.024 * s, 0.24 * s, 8), arm, Vector3(0, -0.12, 0) * s)
		else:
			a._part(sh, a._capsule(0.085 * s * sqrt(w), 0.32 * s), arm, Vector3(0, -0.12, 0) * s)
		var el: Node3D = a._pivot(sh, Vector3(0, -0.25, 0) * s)
		el.set_meta("detail", 0.7)
		if bones:
			a._part(el, a._sphere(0.042 * s), glove, Vector3.ZERO)
			for k in [-1.0, 1.0]:
				bone_between(a, el, Vector3(0.012 * k, -0.01, 0.012 * k) * s, Vector3(0.024 * k, -0.22, 0.012 * k) * s, 0.023 * s, glove)
		else:
			a._part(el, a._cyl(0.078 * s * q, 0.056 * s * q, 0.24 * s), glove, Vector3(0, -0.09, 0) * s)
			a._part(el, a._sphere(0.075 * s * q), glove, Vector3(0, -0.01, 0) * s)
		# Poing fermé sur l'axe +Z de l'arme : paume, quatre doigts repliés, pouce par-dessus.
		a._part(el, a._sphere(0.07 * s * q), glove, Vector3(0, -0.235, 0.015) * s, Vector3.ZERO, Vector3(0.95, 0.95, 1.1))
		for f in 4:
			a._part(el, a._capsule(0.024 * s * q, 0.11 * s * q), glove, Vector3(-0.012 * sx, -0.3 + 0.004 * absf(f - 1.5), -0.048 + 0.044 * f) * s, Vector3(0, 0, PI / 2 + 0.25 * sx))
		a._part(el, a._capsule(0.026 * s * q, 0.12 * s * q), glove, Vector3(-0.07 * sx, -0.262, 0.055) * s, Vector3(1.15, 0, 0))
		if o.has("cop"):
			a._part(el, a._sphere(0.092 * s * q), o.cop, Vector3(0, 0.0, -0.02) * s, Vector3.ZERO, Vector3(1.0, 0.9, 0.95))
		if o.has("cuff"):
			a._part(el, a._cyl(0.098 * s * q, 0.074 * s * q, 0.1 * s), o.cuff, Vector3(0, -0.12, 0) * s)
		var hand: Node3D = a._pivot(el, Vector3(0, -0.27, 0.02) * s)
		a._elbows.append(el)
		if i == 0:
			a._arm_l = sh
			out["hand_l"] = hand
		else:
			a._arm_r = sh
			out["hand_r"] = hand
	a._weapon = out.hand_r
	a._hand_l = out.hand_l
	var back: Node3D = a._pivot(torso, Vector3(0, 0.48, -0.2 * w) * s)
	out["back"] = back
	return out

## Pièce forgée : contour `out` au fil, replat `inn` (même nombre de points) à ±t. Donne aux lames, plumes
## et écus un vrai biseau qui accroche la lumière, là où une boîte n'avait que des faces plates.
static func forged(out: Array, inn: Array, t: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var flat := PackedVector2Array(inn)
	var tri := Geometry2D.triangulate_polygon(flat)
	var cw := Geometry2D.is_polygon_clockwise(PackedVector2Array(out))
	var n := out.size()
	var put := func(p0: Vector3, p1: Vector3, p2: Vector3, up: Vector3) -> void:
		if (p1 - p0).cross(p2 - p0).dot(up) > 0.0:      # Godot : face visible en sens horaire
			var k := p1
			p1 = p2
			p2 = k
		for v in [p0, p1, p2]:
			st.set_uv(Vector2(v.x, v.y))
			st.add_vertex(v)
	for z in [t, -t]:
		for i in range(0, tri.size(), 3):
			put.call(Vector3(inn[tri[i]].x, inn[tri[i]].y, z), Vector3(inn[tri[i + 1]].x, inn[tri[i + 1]].y, z), Vector3(inn[tri[i + 2]].x, inn[tri[i + 2]].y, z), Vector3(0, 0, z))
		for i in n:
			var j := (i + 1) % n
			var e: Vector2 = out[j] - out[i]
			var side := Vector2(e.y, -e.x) * (-1.0 if cw else 1.0)
			var up := Vector3(side.x, side.y, 0).normalized() * 0.02 + Vector3(0, 0, z)
			var a0 := Vector3(out[i].x, out[i].y, 0)
			var a1 := Vector3(out[j].x, out[j].y, 0)
			var b0 := Vector3(inn[i].x, inn[i].y, z)
			var b1 := Vector3(inn[j].x, inn[j].y, z)
			put.call(a0, a1, b1, up)
			put.call(a0, b1, b0, up)
	st.generate_normals()
	st.index()          # sans index, la fusion avec une forme indexée la ferait disparaître
	return st.commit()

## Lame droite de longueur `l` (vers +Y) et de demi-largeur `w`, gouttière centrale, pointe affûtée.
static func blade_mesh(l: float, w: float, t := 0.018) -> ArrayMesh:
	return forged([Vector2(-w, 0), Vector2(w, 0), Vector2(w * 0.86, l * 0.8), Vector2(0, l), Vector2(-w * 0.86, l * 0.8)],
		[Vector2(-w * 0.35, 0), Vector2(w * 0.35, 0), Vector2(w * 0.3, l * 0.78), Vector2(0, l * 0.92), Vector2(-w * 0.3, l * 0.78)], t)

## Plume, penne : longueur `l` vers +Y, demi-largeur `w`.
static func feather_mesh(l: float, w: float, t := 0.012) -> ArrayMesh:
	var o := [Vector2(-w * 0.3, 0), Vector2(w * 0.3, 0), Vector2(w, l * 0.3), Vector2(w * 0.95, l * 0.68), Vector2(w * 0.1, l), Vector2(-w * 0.7, l * 0.72), Vector2(-w * 0.85, l * 0.3)]
	var i := o.map(func(p): return Vector2(p.x * 0.22, l * 0.04 + p.y * 0.9))
	return forged(o, i, t)

## Cape souple : UNE toile plissée tendue sur cinq os. Trois planches articulées montraient leurs
## cassures et se dressaient d'un bloc pendant l'esquive. NextActor._drape la fait pendre et flotter.
const CLOTH_BONES := 5
static var _cloth := {}

static func cape(a, parent: Node3D, m: StandardMaterial3D, width: float, length: float) -> void:
	var sk := Skeleton3D.new()
	var skin := Skin.new()
	var seg := length / CLOTH_BONES
	for i in CLOTH_BONES:
		sk.add_bone("c%d" % i)
		if i > 0:
			sk.set_bone_parent(i, i - 1)
		var at := Vector3(0, 0.0 if i == 0 else -seg, 0)
		sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, at))
		sk.set_bone_pose_position(i, at)
		skin.add_bind(i, Transform3D(Basis.IDENTITY, Vector3(0, seg * i, 0)))
	parent.add_child(sk)
	var mi := MeshInstance3D.new()
	mi.mesh = _cloth_mesh(width, length)
	mi.material_override = m
	mi.skin = skin
	mi.set_meta("keep", true)                  # ni fusion ni sculpture : la toile doit rester déformable
	mi.custom_aabb = AABB(Vector3.ONE * -length * 1.2, Vector3.ONE * length * 2.4).expand(Vector3(width, 0, 0)).expand(Vector3(-width, 0, 0))
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	a._cloths.append(sk)

## Toile : évasée vers le bas, plis qui se creusent en descendant, bords ramenés vers les épaules, ourlet
## inégal. Deux faces et une tranche, pour que le contour noir ait un volume à cerner.
static func _cloth_mesh(width: float, length: float) -> ArrayMesh:
	var key := [width, length, quality()]
	if _cloth.has(key):
		return _cloth[key]
	var nx := 8 if quality() <= 0 else 20
	var ny := 6 if quality() <= 0 else 14
	var folds := maxf(1.0, roundf(width / 0.13))
	var deep := minf(0.05, width * 0.07)
	var at := func(u: float, v: float, side: float) -> Vector3:
		var c := u * 2.0 - 1.0
		var hem := (0.05 * sin(u * 17.0) + 0.035 * sin(u * 41.0 + 1.0)) * length * smoothstep(0.75, 1.0, v)
		var z := cos(u * folds * TAU) * deep * (0.25 + 0.75 * v) + c * c * width * 0.12 * (1.0 - 0.5 * v)
		return Vector3(c * 0.5 * width * (1.0 + 0.36 * v), -v * length + hem, z + side * 0.011)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		for y in ny + 1:
			for x in nx + 1:
				var u := float(x) / nx
				var v := float(y) / ny
				var b := clampf(v * CLOTH_BONES - 0.5, 0.0, CLOTH_BONES - 1.0)      # fondu d'un os au suivant
				var i0 := int(b)
				st.set_bones(PackedInt32Array([i0, mini(i0 + 1, CLOTH_BONES - 1), 0, 0]))
				st.set_weights(PackedFloat32Array([1.0 - (b - i0), b - i0, 0.0, 0.0]))
				var shade := 0.86 - 0.14 * cos(u * folds * TAU) * (0.3 + 0.7 * v)      # creux des plis plus sombres
				st.set_color(Color(shade, shade, shade))
				st.set_uv(Vector2(u, v))
				st.add_vertex(at.call(u, v, side))
	var row := nx + 1
	var back := row * (ny + 1)
	var quad := func(p: int, q: int, r: int, s: int) -> void:
		for i in [p, q, r, q, s, r]:
			st.add_index(i)
	for y in ny:
		for x in nx:
			var i := y * row + x
			quad.call(i + 1, i, i + 1 + row, i + row)                     # dehors (-Z)
			quad.call(back + i, back + i + 1, back + i + row, back + i + 1 + row)
		var l := y * row
		quad.call(l, back + l, l + row, back + l + row)
		quad.call(back + l + nx, l + nx, back + l + nx + row, l + nx + row)
	for x in nx:
		var h := ny * row + x
		quad.call(h + 1, h, back + h + 1, back + h)
		quad.call(x, x + 1, back + x, back + x + 1)
	st.generate_normals()
	_cloth[key] = st.commit()
	return _cloth[key]

## Aile : nervures + membrane (triangles) dans le plan XY, vers +X (side = 1) ou -X.
static func wing(a, parent: Node3D, m: StandardMaterial3D, bone: Material, side: float, span: float) -> void:
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var tips := [Vector3(0.75, 0.75, -0.1), Vector3(1.0, 0.35, -0.2), Vector3(0.95, -0.15, -0.2), Vector3(0.62, -0.5, -0.12), Vector3(0.12, -0.45, 0)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in tips.size() - 1:
		var p0: Vector3 = tips[i] * span
		var p1: Vector3 = tips[i + 1] * span
		var mid := (p0 + p1) * 0.5 * 0.8           # bord festonné
		for tri in [[Vector3.ZERO, p0, mid], [Vector3.ZERO, mid, p1]]:
			for v in tri:
				st.set_uv(Vector2(v.x, v.y))
				st.add_vertex(Vector3(v.x * side, v.y, v.z))
	st.generate_normals()
	a._part(parent, st.commit(), m, Vector3.ZERO)
	for t in tips:
		var e: Vector3 = (t as Vector3) * span
		e.x *= side
		bone_between(a, parent, Vector3.ZERO, e, 0.045 * span * 0.5, bone)

## Cylindre effilé entre deux points (os, branche, nervure).
static func bone_between(a, parent: Node3D, p0: Vector3, p1: Vector3, r: float, m: Material) -> MeshInstance3D:
	var d := p1 - p0
	var mi: MeshInstance3D = a._part(parent, a._cyl(r * 0.45, r, d.length(), 8), m, (p0 + p1) * 0.5)
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT).normalized()
	mi.basis = Basis(x, y, x.cross(y))
	return mi

## Crâne (orbites lumineuses) posé dans un pivot.
static func skull(a, parent: Node3D, r: float, bone: Material, eye: Material, pos := Vector3.ZERO) -> void:
	a._part(parent, a._sphere(r), bone, pos, Vector3.ZERO, Vector3(0.95, 1.0, 1.05))
	var dark := mat(Color(0.05, 0.03, 0.04))
	# face : pommettes, arcades froncées, fosse nasale, mâchoire détachée, dents une à une
	a._part(parent, a._sphere(r * 0.62), bone, pos + Vector3(0, -r * 0.45, r * 0.42), Vector3.ZERO, Vector3(1.0, 0.75, 0.95))
	a._part(parent, a._torus_flat(r * 0.36, r * 0.58), bone, pos + Vector3(0, -r * 0.98, r * 0.42), Vector3(0.12, 0, 0), Vector3(1.05, 1.5, 1.05))
	for sx in [-1.0, 1.0]:
		a._part(parent, a._sphere(r * 0.26), bone, pos + Vector3(r * 0.58 * sx, -r * 0.3, r * 0.6), Vector3.ZERO, Vector3(1.1, 0.7, 0.9))
		a._part(parent, a._capsule(r * 0.13, r * 0.68), bone, pos + Vector3(r * 0.4 * sx, r * 0.32, r * 0.86), Vector3(0, 0, PI / 2 + 0.32 * sx))
		a._part(parent, a._sphere(r * 0.27), dark, pos + Vector3(r * 0.39 * sx, r * 0.04, r * 0.84), Vector3(0, 0, 0.3 * sx), Vector3(1.1, 0.92, 0.8))
		a._part(parent, a._sphere(r * 0.12), eye, pos + Vector3(r * 0.38 * sx, r * 0.03, r * 1.02))
		a._part(parent, a._cyl(0.0, r * 0.075, r * 0.24, 5), dark, pos + Vector3(r * 0.07 * sx, -r * 0.3, r * 1.0), Vector3(-0.25, 0, -0.2 * sx))
	for k in 5:
		var x := r * 0.17 * (k - 2)
		var z := r * (1.0 - 0.06 * absf(k - 2) * absf(k - 2))
		a._part(parent, a._box(Vector3(r * 0.13, r * 0.2, r * 0.08)), bone, pos + Vector3(x, -r * 0.7, z - r * 0.04))
		a._part(parent, a._box(Vector3(r * 0.12, r * 0.15, r * 0.08)), bone, pos + Vector3(x, -r * 0.9, z - r * 0.06))
	a._part(parent, a._box(Vector3(r * 0.85, r * 0.3, r * 0.1)), dark, pos + Vector3(0, -r * 0.8, r * 0.8))

## Fusionne, par pivot et par matériau, les pièces fixes d'un modèle : un personnage passe d'une
## cinquantaine de maillages à une douzaine (appels de dessin, ombres et contours d'autant réduits).
## Les groupes connus de la bibliothèque sculptée (assets/next/sculpt_<famille>.res) prennent leur version
## sculptée, peinte et à niveaux de détail ; en qualité basse, les formes simples suffisent.
static var dump_to = null          # outil de sculpture : liste à remplir
static var _lib: Dictionary = {}     # famille -> maillages

## Bibliothèque d'UNE famille : heroes, foes, decor, boss0..boss7, wall0..wall6. D'un seul bloc, les sept
## boss et les murs des sept mondes restaient en mémoire vidéo toute la partie. Un seul boss et un seul
## jeu de murs sont gardés à la fois (les modèles déjà en scène conservent leurs maillages).
static func _sculpted(fam: String) -> Dictionary:
	if not _lib.has(fam):
		var stem := fam.rstrip("0123456789")
		if stem != fam:
			for k in _lib.keys():
				if (k as String).begins_with(stem):
					_lib.erase(k)
		_lib[fam] = {}
		var path := "res://assets/next/sculpt_%s.res" % fam
		if ResourceLoader.exists(path):
			var r = load(path)
			if r != null:
				_lib[fam] = r.meshes
	return _lib[fam]

## Famille de bibliothèque d'un acteur.
static func family(kind: String, world: int) -> String:
	return "boss%d" % world if kind == "boss" else ("heroes" if kind == "player" else "foes")

## Description d'une pièce de base : type + cotes.
static func _shape(m: Mesh) -> Array:
	if m is SphereMesh:
		return ["sphere", m.radius, 0.0, 0.0]
	if m is CapsuleMesh:
		return ["capsule", m.radius, m.height, 0.0]
	if m is CylinderMesh:
		return ["cyl", m.top_radius, m.bottom_radius, m.height]
	if m is BoxMesh:
		return ["box", m.size.x, m.size.y, m.size.z]
	if m is PrismMesh:
		return ["prism", m.size.x, m.size.y, m.size.z]
	if m is TorusMesh:
		return ["torus", m.inner_radius, m.outer_radius, 0.0]
	return ["raw", float(m.get_aabb().size.x), float(m.get_aabb().size.y), float(m.get_aabb().position.x), (m as ArrayMesh).surface_get_array_len(0)]

static func _signature(list: Array, m: Material, voxel: float) -> String:
	var s := "%s|%.3f" % [m.get_meta("grain"), voxel]
	for c in list:
		var t: Transform3D = c.transform
		s += "|%s" % [_shape(c.mesh)]
		for v in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
			s += "%d,%d,%d;" % [roundi(v.x * 1000.0), roundi(v.y * 1000.0), roundi(v.z * 1000.0)]
	return s.md5_text()

static func _dump(sig: String, list: Array, m: Material, voxel: float, pivot: String, fam: String, soft: float) -> void:
	var parts := []
	for c in list:
		var sh := _shape(c.mesh)
		var t: Transform3D = c.transform
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.append_from(c.mesh, 0, t)
		st.index()
		var arr := st.commit_to_arrays()
		var P := []
		var N := []
		for v in arr[Mesh.ARRAY_VERTEX]:
			P.append_array([v.x, v.y, v.z])
		for v in arr[Mesh.ARRAY_NORMAL]:
			N.append_array([v.x, v.y, v.z])
		var b := []
		for v in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
			b.append_array([v.x, v.y, v.z])
		parts.append({"t": sh[0], "a": sh[1], "c": sh[2], "d": sh[3], "b": b, "P": P, "N": N, "I": Array(arr[Mesh.ARRAY_INDEX])})
	dump_to.append({"sig": sig, "kind": m.get_meta("grain"), "v": voxel, "pivot": pivot, "parts": parts, "fam": fam, "soft": soft})

static func bake(a) -> void:
	var voxel := 0.0
	var lib := {}
	if a.get("kind") in ["boss", "player", "enemy"]:
		voxel = clampf(float(a._height) / 60.0, 0.012, 0.045)
		if dump_to == null and quality() > 0:
			lib = _sculpted(a.get_meta("fam", "heroes"))
	var pid := 0
	var stack: Array = [a]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var groups := {}
		for c in n.get_children():
			stack.append(c)
			if not (c is MeshInstance3D) or c.get_child_count() > 0 or c == a.get("_dome") or c == a.get("_rune") or c.has_meta("keep"):
				continue
			if c.material_override == null or not c.visible:
				continue
			groups.get_or_add(c.material_override, []).append(c)
		if groups.is_empty():
			continue
		pid += 1
		if voxel > 0.0 and (dump_to != null or not lib.is_empty()):
			for m in groups.keys():
				if not m.has_meta("grain"):
					continue
				var vx := voxel * float(n.get_meta("detail", 1.0))        # tête et mains : grille plus fine
				var sig := _signature(groups[m], m, vx)
				if dump_to != null:
					_dump(sig, groups[m], m, vx, "%d_%d" % [a.get_instance_id(), pid], a.get_meta("fam", "heroes"), 0.3 if float(n.get_meta("detail", 1.0)) < 0.7 else 1.0)
				elif lib.has(sig):
					for c in groups[m]:
						stack.erase(c)
						n.remove_child(c)
						c.free()
					groups.erase(m)
					var sm := MeshInstance3D.new()
					sm.mesh = lib[sig]
					sm.material_override = m
					sm.set_meta("keep", true)      # déjà cuit : une seconde passe (forme de boss) n'y touche pas
					n.add_child(sm)
			if groups.is_empty():
				continue
		# Les menues pièces du décor (sans ombre, effacées au loin, voir NextBiome.Deco.part) gardent
		# ces réglages : fusionnées avec le reste, elles reprenaient l'ombre et la portée infinie (monde 4
		# en profil Moyen : 266 cailloux sculptés, 210 k triangles dessinés partout et dans les ombres).
		# Regroupées par carreau de 6 m : la portée se mesure au centre de chaque lot, un seul lot de la
		# taille de la salle serait masqué ou montré d'un bloc.
		var lod := {}
		for m in groups:
			for c in groups[m]:
				if c.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and c.visibility_range_end > 0.0:
					lod.get_or_add([c.visibility_range_end, c.visibility_range_end_margin, Vector2i((Vector2(c.position.x, c.position.z) / 6.0).floor())], {}).get_or_add(m, []).append(c)
		for key in lod:
			for m in lod[key]:
				for c in lod[key][m]:
					groups[m].erase(c)
		for m in groups.keys():
			if groups[m].is_empty():
				groups.erase(m)
		for m in groups:
			for c in groups[m]:
				stack.erase(c)
		for key in lod:
			for m in lod[key]:
				for c in lod[key][m]:
					stack.erase(c)
		for key in lod:
			var far: MeshInstance3D = _merged(lod[key], voxel)
			far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			far.visibility_range_end = key[0]
			far.visibility_range_end_margin = key[1]
			n.add_child(far)
		if groups.is_empty():
			continue
		n.add_child(_merged(groups, voxel))

## Pièces groupées par matière réunies en un seul maillage (une surface par matière) ; les
## originaux sont libérés.
static func _merged(groups: Dictionary, voxel: float) -> MeshInstance3D:
	var am := ArrayMesh.new()
	for m in groups:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var mixed: bool = groups[m].any(func(c): return c.mesh is ArrayMesh) and groups[m].any(func(c): return not (c.mesh is ArrayMesh))
		for c in groups[m]:
			var src: Mesh = _whitened(c.mesh) if mixed else c.mesh
			if c.mesh is ArrayMesh and voxel <= 0.0:
				st.append_from(_placed(src, c.transform), 0, Transform3D.IDENTITY)
			else:
				st.append_from(src, 0, c.transform)
		st.commit(am)
		am.surface_set_material(am.get_surface_count() - 1, m)
	for m in groups:
		for c in groups[m]:
			c.get_parent().remove_child(c)
			c.free()
	var mi := MeshInstance3D.new()
	mi.mesh = am
	return mi

# ------------------------------------------------------------------ décors sculptés
const ARCH := [Vector2(1, 1), Vector2(1, 0.35), Vector2(1, 0.12), Vector2(0.28, 0.28), Vector2(0.32, 0.1), Vector2(0.1, 0.1)]

## Version SCULPTÉE d'une forme de décor (tools/next_sculpt, gabarits « d: ») : [maillage, base à
## appliquer avant la rotation], ou [] s'il faut garder la forme simple (qualité basse, pas de gabarit).
static func deco(mesh: Mesh, m: Material, salt: int) -> Array:
	if quality() <= 0 or m == null or dump_to != null:
		return []
	var kind: String = m.get_meta("grain", "")
	var s := mesh.get_aabb().size
	var big := maxf(s.x, maxf(s.y, s.z))
	var end := "%d:%s" % [posmod(salt, 2), "h" if big > 0.7 and quality() >= 2 else "l"]
	var name := ""
	var b := Basis.from_scale(s)
	if mesh is BoxMesh and kind != "":
		var ax := [0, 1, 2]          # axes du plus long au plus court
		ax.sort_custom(func(p, q): return s[p] > s[q])
		if s[ax[2]] < 0.02 or kind == "skin" or (s[ax[2]] < 0.13 and s[ax[0]] < 1.0 and s[ax[1]] > 0.4):     # tôle, cerclage : franc
			return []
		var ra := Vector2(s[ax[1]], s[ax[2]]) / s[ax[0]]
		var best := 0
		var bd := INF
		for i in ARCH.size():
			var d := absf(log(ra.x / ARCH[i].x)) + absf(log(ra.y / ARCH[i].y))
			if d < bd:
				bd = d
				best = i
		# Cube ou presque : garder la verticale du monde (planches debout).
		if best == 0:
			ax = [1, 0, 2]
		var cols := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
		for q in [[0, ax[1]], [1, ax[0]], [2, ax[2]]]:
			var v := Vector3.ZERO
			v[q[1]] = s[q[1]]
			cols[q[0]] = v
		b = Basis(cols[0], cols[1], cols[2])
		if b.determinant() < 0.0:
			b.z = -b.z
		name = "box:%s:%d:%s" % [kind, best, end]
	elif mesh is CylinderMesh:
		var rt: float = mesh.top_radius
		var rb: float = mesh.bottom_radius
		var t := minf(rt, rb) / maxf(0.001, maxf(rt, rb))
		var slim := s.y / maxf(0.001, s.x) > 1.2
		if t < 0.35 and (kind == "" or kind == "metal"):
			if mesh.radial_segments <= 5:
				name = "crystal:%d" % posmod(salt, 2)
		elif t < 0.35 and kind == "cloth" and mesh.radial_segments > 5:
			name = "fir:" + end
		elif t < 0.35 and kind in ["stone", "wood"]:
			name = "stal:" + end
		elif kind == "stone":
			name = ("col:" if slim else "drum:") + end
		elif kind == "wood" and slim:
			name = "log:" + end
		if name != "" and rt > rb:
			b = Basis(Vector3.RIGHT, PI) * b
	elif mesh is SphereMesh:
		if kind == "stone":
			name = "rock:" + end
		elif kind == "cloth":
			name = "bush:" + end
	elif mesh is PrismMesh and kind == "cloth":
		name = "tent:" + end
	if name == "":
		return []
	var out = _sculpted("decor").get("d:" + name)
	return [] if out == null else [out, b]

## Mur sculpté : pans de ~2,4 m alignés le long d'une boîte (`size`, centrée en `pos`). Renvoie faux
## si la bibliothèque n'est pas disponible (l'appelant garde alors la boîte simple).
static func wall(parent: Node3D, w: int, size: Vector3, pos: Vector3, m: Material, side: String) -> bool:
	if quality() <= 0:
		return false
	var low := size.y < 1.0
	var along_x := side in ["north", "south"]
	var span := size.x if along_x else size.z
	var depth := size.z if along_x else size.x
	var n := maxi(1, roundi(span / 2.4))
	var yaw := 0.0 if along_x else (PI * 0.5 if side == "west" else -PI * 0.5)
	var nv := 2 if low else 3
	var lots := {}
	for i in n:
		var va := posmod(hash([i, side, w]), nv)
		lots.get_or_add(va, []).append(-span * 0.5 + span * (i + 0.5) / n)
	var style := w if w < 7 else 3
	for va in lots:
		var mesh = _sculpted("wall%d" % style).get("d:wall:%d:%s:%d:%s" % [style, "b" if low else "t", va, "h" if quality() >= 2 else "l"])
		if mesh == null:
			return false
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = lots[va].size()
		var b := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(span / n + 0.02, size.y, depth))
		for i in lots[va].size():
			var o: float = lots[va][i]
			mm.set_instance_transform(i, Transform3D(b, pos + (Vector3(o, 0, 0) if along_x else Vector3(0, 0, o))))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = m
		parent.add_child(mi)
	return true

## Pièces identiques (même forme, même matière) posées directement sous `n` : réunies en un seul lot
## (MultiMesh). Un barreau ou une pointe ne bouge jamais seul, c'est le support qui se déplace.
static func lots(n: Node3D) -> void:
	var groups := {}
	for c in n.get_children():
		if c is MeshInstance3D and c.visible and c.mesh != null and c.get_child_count() == 0 and c.get_meta_list().is_empty():
			groups.get_or_add([c.mesh, c.material_override], []).append(c)
	for k in groups:
		if groups[k].size() < 3:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = k[0]
		mm.instance_count = groups[k].size()
		for i in groups[k].size():
			mm.set_instance_transform(i, groups[k][i].transform)
			n.remove_child(groups[k][i])
			groups[k][i].free()
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = k[1]
		n.add_child(mi)

## Gabarit étiré et posé. SurfaceTool.append_from applique aux normales la même échelle qu'aux
## sommets : sur une forme étirée (linteau, dalle) elles basculaient, d'où des taches noires. Il faut
## la transposée inverse.
static func _placed(m: Mesh, t: Transform3D) -> Mesh:
	var arr := m.surface_get_arrays(0)
	arr[Mesh.ARRAY_VERTEX] = t * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	arr[Mesh.ARRAY_NORMAL] = Transform3D(t.basis.inverse().transposed(), Vector3.ZERO) * (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array)
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out

## Maillage muni de couleurs de sommet (blanc) : un gabarit peint et une forme simple peuvent alors
## être fusionnés dans la même surface sans noircir la seconde.
static func _whitened(m: Mesh) -> Mesh:
	var arr := m.surface_get_arrays(0)
	if arr[Mesh.ARRAY_COLOR] != null and (arr[Mesh.ARRAY_COLOR] as PackedColorArray).size() > 0:
		return m
	var c := PackedColorArray()
	c.resize((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	c.fill(Color.WHITE)
	arr[Mesh.ARRAY_COLOR] = c
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out
