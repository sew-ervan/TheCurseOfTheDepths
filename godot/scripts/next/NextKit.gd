extends RefCounted
## BOÎTE À OUTILS de modélisation NEXT : textures de matière PROCÉDURALES (générées une fois, aucun
## asset tiers), contour sombre des personnages, squelette humanoïde articulé (hanches, genoux,
## buste, épaules, coudes) partagé par les héros, les monstres et les boss bipèdes.

static var _tex := {}
static var _outline: StandardMaterial3D = null

## Profil du rendu 3D : 0 Faible, 1 Moyen, 2 Élevé, 3 Ultra (valeurs : GfxProfile.NEXT).
static func quality() -> int:
	return int(GameData.next_quality)

static func gfx() -> Dictionary:
	return GameData.Gfx.next(GameData.next_quality)

## Changement de profil : les matières sont refabriquées à leur nouvelle finesse.
static func reset_cache() -> void:
	_tex.clear()
	_outline = null

## Grain de matière (niveaux de gris, répétable) : "stone", "cloth", "skin", "metal", "wood".
static func grain(kind: String) -> Texture2D:
	if _tex.has(kind):
		return _tex[kind]
	var n := FastNoiseLite.new()
	n.seed = hash(kind) % 9999
	n.fractal_octaves = 4
	var lo := 0.7
	match kind:
		"stone":
			n.noise_type = FastNoiseLite.TYPE_CELLULAR
			n.frequency = 0.05
			lo = 0.55
		"cloth":
			n.frequency = 0.16
			lo = 0.74
		"metal":
			n.frequency = 0.03
			lo = 0.78
		"wood":
			n.noise_type = FastNoiseLite.TYPE_PERLIN
			n.frequency = 0.05
			lo = 0.6
		_:
			n.frequency = 0.06
			lo = 0.82
	# Même motif à toutes les finesses : la fréquence suit la taille, le grain fin s'ajoute en octaves.
	var px := int(gfx().tex)
	n.frequency *= 96.0 / px
	n.fractal_octaves = 4 if px <= 96 else 6
	var img := n.get_seamless_image(px, px)
	# lerp(lo, 1, bruit) = blanc fondu à l'opacité lo (d'un bloc : bien plus rapide que pixel par pixel).
	img.convert(Image.FORMAT_RGBA8)
	var veil := Image.create_empty(px, px, false, Image.FORMAT_RGBA8)
	veil.fill(Color(1, 1, 1, lo))
	img.blend_rect(veil, Rect2i(0, 0, px, px), Vector2i.ZERO)
	img.convert(Image.FORMAT_RGB8)
	img.generate_mipmaps()
	_tex[kind] = ImageTexture.create_from_image(img)
	return _tex[kind]

## Relief (carte de normales) d'une matière — qualité moyenne et plus.
static func bump(kind: String) -> Texture2D:
	var k := kind + "_n"
	if _tex.has(k):
		return _tex[k]
	var img := (grain(kind) as ImageTexture).get_image()
	img.clear_mipmaps()
	img.bump_map_to_normal_map(3.0)
	img.generate_mipmaps()
	_tex[k] = ImageTexture.create_from_image(img)
	return _tex[k]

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
		_outline.grow_amount = 0.016
	return _outline

## Matière d'un personnage ou d'un décor.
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
		m.normal_enabled = true
		m.normal_texture = bump(kind)
		m.normal_scale = 0.7
	return m

## SQUELETTE HUMANOÏDE. o : h (échelle), w (carrure), skin/top/leg/boot/glove (matériaux),
## legs (bool), chest (bool). Renvoie {body, torso, head, hand_l, hand_r, back}. Renseigne le rig de `a`.
static func man(a, o: Dictionary) -> Dictionary:
	var s: float = o.get("h", 1.0)
	var w: float = o.get("w", 1.0)
	var skin: Material = o.skin
	var top: Material = o.get("top", skin)
	var leg: Material = o.get("leg", top)
	var boot: Material = o.get("boot", leg)
	var glove: Material = o.get("glove", skin)
	var arm: Material = o.get("arm", top)
	a._body = a._pivot(a, Vector3.ZERO)
	if o.get("legs", true):
		for sx in [-1.0, 1.0]:
			var hip: Node3D = a._pivot(a._body, Vector3(0.13 * sx * w, 0.58, 0) * s)
			a._part(hip, a._capsule(0.105 * s * sqrt(w), 0.36 * s), leg, Vector3(0, -0.13, 0) * s)
			var knee: Node3D = a._pivot(hip, Vector3(0, -0.28, 0) * s)
			a._part(knee, a._capsule(0.085 * s * sqrt(w), 0.32 * s), boot, Vector3(0, -0.11, 0) * s)
			a._part(knee, a._box(Vector3(0.17, 0.11, 0.3) * s), boot, Vector3(0, -0.25, 0.05) * s)
			a._legs.append(hip)
			a._knees.append(knee)
	var torso: Node3D = a._pivot(a._body, Vector3(0, 0.62, 0) * s)
	a._torso = torso
	if o.get("chest", true):
		a._part(torso, a._cyl(0.17 * w * s, 0.2 * w * s, 0.2 * s), leg, Vector3(0, 0.02, 0) * s, Vector3.ZERO, Vector3(1, 1, 0.75))
		a._part(torso, a._cyl(0.29 * w * s, 0.19 * w * s, 0.42 * s), top, Vector3(0, 0.28, 0) * s, Vector3.ZERO, Vector3(1, 1, 0.66))
		a._part(torso, a._sphere(0.2 * w * s), top, Vector3(0, 0.46, 0) * s, Vector3.ZERO, Vector3(1.4, 0.5, 0.85))
	a._head = a._pivot(torso, Vector3(0, 0.62, 0.02) * s)
	var out := {"body": a._body, "torso": torso, "head": a._head}
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var sh: Node3D = a._pivot(torso, Vector3(0.33 * sx * w, 0.45, 0) * s)
		a._part(sh, a._capsule(0.085 * s * sqrt(w), 0.32 * s), arm, Vector3(0, -0.12, 0) * s)
		var el: Node3D = a._pivot(sh, Vector3(0, -0.25, 0) * s)
		a._part(el, a._capsule(0.075 * s * sqrt(w), 0.3 * s), glove, Vector3(0, -0.11, 0) * s)
		a._part(el, a._sphere(0.085 * s * sqrt(w)), glove, Vector3(0, -0.26, 0) * s)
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

## Cape souple en 3 pans articulés (bat au vent selon la vitesse).
static func cape(a, parent: Node3D, m: StandardMaterial3D, width: float, length: float) -> void:
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var p := parent
	for i in 3:
		var pv: Node3D = a._pivot(p, Vector3(0, 0 if i == 0 else -length / 3.0, 0))
		a._part(pv, a._box(Vector3(width * (1.0 + 0.16 * i), length / 3.0 + 0.02, 0.035)), m, Vector3(0, -length / 6.0, 0))
		a._capes.append(pv)
		p = pv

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
	a._part(parent, a._box(Vector3(r * 1.1, r * 0.5, r * 0.9)), bone, pos + Vector3(0, -r * 0.8, r * 0.28))
	var dark := mat(Color(0.05, 0.03, 0.04))
	for sx in [-1.0, 1.0]:
		a._part(parent, a._sphere(r * 0.3), dark, pos + Vector3(r * 0.38 * sx, r * 0.05, r * 0.82))
		a._part(parent, a._sphere(r * 0.17), eye, pos + Vector3(r * 0.38 * sx, r * 0.05, r * 0.98))
	for k in 3:
		a._part(parent, a._box(Vector3(r * 0.16, r * 0.3, r * 0.05)), dark, pos + Vector3(r * 0.3 * (k - 1), -r * 0.85, r * 0.74))

## Fusionne, par pivot et par matériau, les pièces fixes d'un modèle : un personnage passe d'une
## cinquantaine de maillages à une douzaine (appels de dessin, ombres et contours d'autant réduits).
## Les groupes connus de la bibliothèque sculptée (assets/next/sculpt.res) prennent leur version
## sculptée, peinte et à niveaux de détail ; en qualité basse, les formes simples suffisent.
static var dump_to = null          # outil de sculpture : liste à remplir
static var _lib: Dictionary = {}
static var _lib_ok := false

static func _sculpted() -> Dictionary:
	if not _lib_ok:
		_lib_ok = true
		if ResourceLoader.exists("res://assets/next/sculpt.res"):
			var r = load("res://assets/next/sculpt.res")
			if r != null:
				_lib = r.meshes
	return _lib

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
	return ["raw", float(m.get_aabb().size.x), float(m.get_aabb().size.y), float(m.get_aabb().position.x)]

static func _signature(list: Array, m: Material, voxel: float) -> String:
	var s := "%s|%.3f" % [m.get_meta("grain"), voxel]
	for c in list:
		var t: Transform3D = c.transform
		s += "|%s" % [_shape(c.mesh)]
		for v in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
			s += "%d,%d,%d;" % [roundi(v.x * 1000.0), roundi(v.y * 1000.0), roundi(v.z * 1000.0)]
	return s.md5_text()

static func _dump(sig: String, list: Array, m: Material, voxel: float, pivot: String) -> void:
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
	dump_to.append({"sig": sig, "kind": m.get_meta("grain"), "v": voxel, "pivot": pivot, "parts": parts})

static func bake(a) -> void:
	var voxel := 0.0
	var lib := {}
	if a.get("kind") in ["boss", "player", "enemy"]:
		voxel = clampf(float(a._height) / 60.0, 0.012, 0.045)
		if dump_to == null and quality() > 0:
			lib = _sculpted()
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
				var sig := _signature(groups[m], m, voxel)
				if dump_to != null:
					_dump(sig, groups[m], m, voxel, "%d_%d" % [a.get_instance_id(), pid])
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
				stack.erase(c)
				n.remove_child(c)
				c.free()
		var mi := MeshInstance3D.new()
		mi.mesh = am
		n.add_child(mi)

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
	var out = _sculpted().get("d:" + name)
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
		var mesh = _sculpted().get("d:wall:%d:%s:%d:%s" % [style, "b" if low else "t", va, "h" if quality() >= 2 else "l"])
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
