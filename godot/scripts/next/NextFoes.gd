extends RefCounted
## MONSTRES du NEXT Mode : un modèle 3D original par type d'ennemi (Enemy.Type), silhouettes
## distinctes. Les élites portent une couronne d'or à leur taille et un cercle d'or usé au sol.

const Kit := preload("res://scripts/next/NextKit.gd")
const RING := preload("res://scripts/next/next_elite.gdshader")

static func build(a, t: int, elite := false) -> void:
	match t:
		1: _skeleton(a)
		2: _bone_archer(a)
		3: _eye(a)
		4: _mushroom(a, 1.0)
		5: _mushroom(a, 0.55)
		6: _necro(a)
		7: _sorcerer(a)
		_: _goblin(a)
	if elite:
		_elite(a, t)
		a.scale = Vector3.ONE * 1.3

## Marques d'élite. Chaque tête a sa forme (casque, capuche, chapeau, œil) : la couronne est ajustée à
## chacune, sinon ses pointes se plantent dans le casque ou disparaissent sous le chapeau.
## [rayon, hauteur, avancée, inclinaison, rayon du cercle au sol]
const CROWN := [[0.2, 0.2, -0.01, -0.06, 0.62], [0.165, 0.17, -0.02, -0.1, 0.56], [0.165, 0.2, -0.09, -0.25, 0.56],
	[0.2, 0.31, -0.06, -0.12, 0.6], [0.23, 0.4, -0.02, 0.0, 0.66], [0.135, 0.225, -0.01, 0.0, 0.46],
	[0.185, 0.19, -0.05, -0.12, 0.64], [0.225, 0.17, -0.02, 0.0, 0.64]]

static func _elite(a, t: int) -> void:
	var c: Array = CROWN[clampi(t, 0, CROWN.size() - 1)]
	var on: Node3D = a._head
	if t == 3:
		on = a._wings[0].get_parent()                 # l'œil n'a pas de tête : son globe
	elif t == 4 or t == 5:
		on = a._head.get_child(0)                     # champignon : le chapeau, qui penche
	# Or vrai (métal, contour), à peine lumineux pour rester lisible dans une salle sombre.
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.95, 0.68, 0.24)
	gold.metallic = 0.7
	gold.roughness = 0.35
	gold.emission_enabled = true
	gold.emission = Color(0.9, 0.5, 0.12)
	gold.emission_energy_multiplier = 0.35
	gold.next_pass = Kit.outline()
	var gem: Material = a._emissive(Color(1.0, 0.2, 0.15), 1.4)
	var r: float = c[0]
	var crown: Node3D = a._pivot(on, Vector3(0, c[1], c[2]))
	crown.name = "EliteCrown"
	crown.rotation.x = c[3]
	a._part(crown, a._cyl(r * 1.04, r, r * 0.34, 20), gold, Vector3.ZERO)
	a._part(crown, a._torus_flat(r * 0.96, r * 1.12), gold, Vector3(0, -r * 0.17, 0), Vector3.ZERO, Vector3(1, 0.7, 1))
	for i in 7:                                      # pointes évasées, celle du front plus haute
		var an := TAU * i / 7.0
		var h := r * (1.15 if i == 0 else 0.8)
		a._part(crown, a._cyl(0.0, r * 0.27, h, 4), gold, Vector3(sin(an) * r * 1.02, r * 0.12 + h * 0.5, cos(an) * r * 1.02),
			Vector3(cos(an) * 0.16, 0, -sin(an) * 0.16))
	a._part(crown, a._sphere(r * 0.15), gem, Vector3(0, r * 0.02, r * 1.06), Vector3.ZERO, Vector3(1, 1.2, 0.6))
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * float(c[4]) * 2.0
	var m := ShaderMaterial.new()
	m.shader = RING
	var ring: MeshInstance3D = a._part(a, plane, m, Vector3(0, 0.03, 0))
	ring.name = "EliteRing"
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.set_meta("keep", true)                       # matière animée : jamais fusionnée avec le corps

static func _goblin(a) -> void:
	a._style = "club"
	a._height = 1.25
	a._hunch = 0.35
	var skin: Material = a._mat(Color(0.4, 0.62, 0.22), 0.75, 0.0, true)
	var pale: Material = a._mat(Color(0.62, 0.7, 0.36), 0.8, 0.0, false)
	var rag: Material = a._mat(Color(0.42, 0.26, 0.15), 0.95, 0.0, true, "cloth")
	var dark: Material = a._mat(Color(0.2, 0.14, 0.1), 0.95, 0.0, true, "wood")
	var iron: Material = a._mat(Color(0.5, 0.45, 0.42), 0.55, 0.6, false, "metal")
	var strap: Material = a._mat(Color(0.26, 0.16, 0.1), 0.8, 0.0, false, "skin")
	var ivory: Material = a._mat(Color(0.92, 0.88, 0.72), 0.7, 0.0, false, "")
	var mouth: Material = a._mat(Color(0.16, 0.04, 0.05), 0.8, 0.0, false, "")
	var r := Kit.man(a, {"w": 0.95, "h": 0.8, "skin": skin, "top": rag, "leg": dark, "boot": skin, "glove": skin, "arm": skin})
	# tête : crâne bas, pommettes, arcades froncées, nez crochu, rictus à crocs
	a._part(a._head, a._sphere(0.22), skin, Vector3.ZERO, Vector3.ZERO, Vector3(1.15, 0.9, 1.0))
	a._part(a._head, a._sphere(0.14), skin, Vector3(0, -0.1, 0.09), Vector3.ZERO, Vector3(1.25, 0.8, 1.0))
	a._part(a._head, a._box(Vector3(0.21, 0.05, 0.05)), mouth, Vector3(0, -0.1, 0.205))
	for i in 5:
		a._part(a._head, a._cyl(0.016, 0.0, 0.045, 5), ivory, Vector3(0.04 * (i - 2), -0.085, 0.235 - 0.008 * absf(i - 2)))
	for k in [-1.0, 1.0]:
		a._part(a._head, a._cyl(0.0, 0.1, 0.44, 8), skin, Vector3(0.36 * k, 0.07, -0.04), Vector3(0, 0, -1.25 * k), Vector3(1, 1, 0.45))
		a._part(a._head, a._cyl(0.0, 0.055, 0.3, 6), pale, Vector3(0.34 * k, 0.062, -0.012), Vector3(0, 0, -1.25 * k), Vector3(1, 1, 0.3))
		a._part(a._head, a._cyl(0.0, 0.024, 0.11, 6), ivory, Vector3(0.1 * k, -0.07, 0.225), Vector3(0.15, 0, -0.12 * k))
		a._part(a._head, a._capsule(0.032, 0.17), skin, Vector3(0.1 * k, 0.112, 0.185), Vector3(0, 0, PI / 2 + 0.38 * k))
		a._part(a._head, a._sphere(0.055), skin, Vector3(0.15 * k, -0.015, 0.15))
		a._part(a._head, a._sphere(0.03), skin, Vector3(0.032 * k, -0.02, 0.25))
	Kit.bone_between(a, a._head, Vector3(0, 0.045, 0.19), Vector3(0, -0.005, 0.31), 0.052, skin)
	Kit.bone_between(a, a._head, Vector3(0, 0.0, 0.295), Vector3(0, -0.07, 0.32), 0.034, skin)
	a._part(a._head, a._sphere(0.018), pale, Vector3(0.02, 0.045, 0.275))           # verrue
	a._eye_mat = a._emissive(Color(1.0, 0.85, 0.15), 2.4)
	for k in [-1.0, 1.0]:
		a._part(a._head, a._sphere(0.044), a._eye_mat, Vector3(0.09 * k, 0.05, 0.185), Vector3(0, 0, 0.3 * k), Vector3(1.15, 0.75, 0.8))
		a._part(a._head, a._sphere(0.014), mouth, Vector3(0.085 * k, 0.05, 0.22), Vector3.ZERO, Vector3(0.6, 1.7, 0.6))
	# calotte de fer cabossée, rebord, rivets
	a._part(a._head, a._sphere(0.215), iron, Vector3(0, 0.12, -0.02), Vector3(-0.1, 0, 0.08), Vector3(1.06, 0.66, 1.0))
	a._part(a._head, a._torus_flat(0.2, 0.25), iron, Vector3(0, 0.135, -0.02), Vector3(-0.1, 0, 0.08), Vector3(1.02, 0.9, 0.95))
	a._part(a._head, a._box(Vector3(0.05, 0.03, 0.36)), strap, Vector3(0.0, 0.252, -0.02), Vector3(-0.1, 0, 0.08))
	for i in 6:
		var an := TAU * (i + 0.5) / 6.0
		a._part(a._head, a._sphere(0.02), strap, Vector3(sin(an) * 0.235, 0.15, cos(an) * 0.22 - 0.02))
	# gilet de cuir lacé, baudrier, ceinture, pagne, épaulière ébréchée, bandes aux poignets
	a._part(r.torso, a._cyl(0.2, 0.22, 0.12, 14), rag, Vector3(0, -0.02, 0), Vector3.ZERO, Vector3(1, 1, 0.78))
	a._part(r.torso, a._cyl(0.185, 0.185, 0.055, 14), strap, Vector3(0, 0.05, 0), Vector3.ZERO, Vector3(1, 1, 0.82))
	a._part(r.torso, a._box(Vector3(0.075, 0.07, 0.03)), iron, Vector3(0.02, 0.05, 0.155))
	a._part(r.torso, a._box(Vector3(0.42, 0.045, 0.03)), strap, Vector3(0, 0.22, 0.155), Vector3(0, 0, -0.7))
	a._part(r.torso, a._sphere(0.055), strap, Vector3(0.15, 0.0, 0.1), Vector3.ZERO, Vector3(1, 1.15, 0.8))
	for i in 5:
		a._part(r.torso, Kit.feather_mesh(0.2, 0.07, 0.014), rag, Vector3(0.075 * (i - 2), -0.03, 0.14 - 0.02 * absf(i - 2)), Vector3(PI - 0.12, 0.25 * (i - 2), 0))
	a._part(r.torso, a._sphere(0.15), iron, Vector3(-0.31, 0.41, 0), Vector3(0, 0, 0.3), Vector3(1.05, 0.75, 1.05))
	a._part(r.torso, a._torus_flat(0.13, 0.17), strap, Vector3(-0.325, 0.36, 0), Vector3(0, 0, 0.35), Vector3(1, 0.8, 1))
	Kit.bone_between(a, r.torso, Vector3(-0.35, 0.47, 0), Vector3(-0.44, 0.6, 0), 0.035, iron)
	for e in a._elbows:
		for q in 3:
			a._part(e, a._cyl(0.062 - 0.004 * q, 0.062 - 0.004 * q, 0.02, 10), strap, Vector3(0, -0.06 - 0.032 * q, 0))
	# fendoir ébréché
	a._part(r.hand_r, a._cyl(0.028, 0.034, 0.5, 8), dark, Vector3(0, 0, 0.1), Vector3(PI / 2, 0, 0))
	a._part(r.hand_r, a._sphere(0.042), iron, Vector3(0, 0, -0.16))
	a._part(r.hand_r, a._cyl(0.045, 0.045, 0.05, 10), iron, Vector3(0, 0, 0.3), Vector3(PI / 2, 0, 0))
	var o := [Vector2(-0.05, 0.28), Vector2(0.06, 0.28), Vector2(0.2, 0.36), Vector2(0.21, 0.46), Vector2(0.17, 0.49), Vector2(0.22, 0.54), Vector2(0.2, 0.7), Vector2(-0.07, 0.66)]
	var q := [Vector2(-0.035, 0.3), Vector2(0.05, 0.3), Vector2(0.13, 0.37), Vector2(0.135, 0.46), Vector2(0.12, 0.49), Vector2(0.14, 0.54), Vector2(0.13, 0.66), Vector2(-0.05, 0.64)]
	a._part(r.hand_r, Kit.forged(o, q, 0.022), iron, Vector3.ZERO, Vector3(PI / 2, 0, 0))

## Cage thoracique : vertèbres, six paires de côtes qui rejoignent le sternum, bassin évasé.
static func ribs(a, torso: Node3D, bone: Material, s: float) -> void:
	for i in 7:
		a._part(torso, a._sphere(0.036 * s), bone, Vector3(0, 0.06 + 0.065 * i, -0.06) * s, Vector3.ZERO, Vector3(1.1, 0.72, 1.1))
	for i in 5:
		var w := 0.125 + 0.016 * i if i < 4 else 0.165
		a._part(torso, a._torus_flat(w * s, (w + 0.026) * s), bone, Vector3(0, 0.18 + 0.066 * i, 0) * s, Vector3(0.14, 0, 0), Vector3(1, 0.95, 0.74))
	a._part(torso, a._capsule(0.026 * s, 0.3 * s), bone, Vector3(0, 0.32, 0.125) * s, Vector3(0.14, 0, 0))
	for k in [-1.0, 1.0]:
		a._part(torso, a._sphere(0.085 * s), bone, Vector3(0.075 * k, 0.02, 0) * s, Vector3(0, 0, 0.5 * k), Vector3(1.0, 0.75, 0.65))
		Kit.bone_between(a, torso, Vector3(0.02 * k, 0.47, 0.09) * s, Vector3(0.22 * k, 0.48, 0.0) * s, 0.03 * s, bone)      # clavicule
		a._part(torso, a._sphere(0.07 * s), bone, Vector3(0.12 * k, 0.4, -0.12) * s, Vector3(0, 0, 0.25 * k), Vector3(0.9, 1.2, 0.3))      # omoplate

static func _bone_man(a, h: float) -> Dictionary:
	var bone: Material = a._mat(Color(0.88, 0.84, 0.72), 0.75, 0.0, true, "wood")
	a._eye_mat = a._emissive(Color(1.0, 0.35, 0.15), 3.0)
	var r := Kit.man(a, {"w": 0.68, "h": h, "skin": bone, "chest": false, "bones": true})
	ribs(a, r.torso, bone, h)
	a._part(r.torso, a._cyl(0.03 * h, 0.034 * h, 0.16 * h, 8), bone, Vector3(0, 0.53, -0.02) * h)
	Kit.skull(a, a._head, 0.17 * h, bone, a._eye_mat)
	r["bone"] = bone
	return r

## SQUELETTE GUERRIER : lame rouillée, targe brisée, casque fendu, course désarticulée.
static func _skeleton(a) -> void:
	a._style = "sword"
	a._height = 1.35
	var r := _bone_man(a, 0.92)
	var rust: Material = a._mat(Color(0.5, 0.32, 0.22), 0.7, 0.5, false, "metal")
	var cloth: Material = a._mat(Color(0.45, 0.1, 0.12), 0.95, 0.0, false, "cloth")
	var leather: Material = a._mat(Color(0.25, 0.16, 0.1), 0.85, 0.0, false, "skin")
	# casque fendu : timbre, rebord, arête, entaille sombre
	a._part(a._head, a._sphere(0.18), rust, Vector3(0, 0.075, -0.02), Vector3(-0.1, 0, 0.1), Vector3(1, 0.82, 1.05))
	a._part(a._head, a._torus_flat(0.165, 0.215), rust, Vector3(0, 0.06, -0.015), Vector3(-0.14, 0, 0.1), Vector3(1, 0.8, 1.05))
	a._part(a._head, a._cyl(0.0, 0.035, 0.14, 8), rust, Vector3(-0.02, 0.26, -0.02), Vector3(-0.1, 0, 0.1))
	a._part(a._head, a._box(Vector3(0.016, 0.12, 0.05)), a._mat(Color(0.05, 0.03, 0.03), 0.9, 0.0, false, ""), Vector3(0.075, 0.15, 0.135), Vector3(-0.5, 0.4, -0.35))
	# ceinture, pagne en lambeaux, baudrier, épaulière à deux lames
	a._part(r.torso, a._cyl(0.125, 0.125, 0.045, 14), leather, Vector3(0, 0.05, 0), Vector3.ZERO, Vector3(1.1, 1, 0.8))
	for i in 4:
		a._part(r.torso, Kit.feather_mesh(0.34 - 0.06 * (i % 2), 0.06, 0.012), cloth, Vector3(0.065 * (i - 1.5), 0.04, 0.105), Vector3(PI - 0.05, 0.15 * (i - 1.5), 0.05 * (i - 1.5)))
		a._part(r.torso, Kit.feather_mesh(0.3 + 0.05 * (i % 2), 0.06, 0.012), cloth, Vector3(0.065 * (i - 1.5), 0.04, -0.1), Vector3(PI + 0.1, -0.15 * (i - 1.5), 0))
	a._part(r.torso, a._box(Vector3(0.36, 0.04, 0.025)), leather, Vector3(0, 0.28, 0.13), Vector3(0.1, 0, 0.8))
	a._part(r.torso, a._sphere(0.12), rust, Vector3(0.24, 0.45, 0), Vector3(0, 0, -0.3), Vector3(1.05, 0.75, 1.1))
	a._part(r.torso, a._cyl(0.11, 0.135, 0.06, 12), rust, Vector3(0.265, 0.385, 0), Vector3(0, 0, -0.3))
	# lame rouillée, ébréchée
	a._part(r.hand_r, a._cyl(0.02, 0.023, 0.17, 8), leather, Vector3(0, 0, -0.03), Vector3(PI / 2, 0, 0))
	a._part(r.hand_r, a._sphere(0.035), rust, Vector3(0, 0, -0.13))
	a._part(r.hand_r, a._box(Vector3(0.2, 0.04, 0.04)), rust, Vector3(0, 0, 0.06))
	var o := [Vector2(-0.04, 0.07), Vector2(0.04, 0.07), Vector2(0.044, 0.28), Vector2(0.018, 0.31), Vector2(0.045, 0.35), Vector2(0.036, 0.58), Vector2(-0.01, 0.72), Vector2(-0.038, 0.5), Vector2(-0.02, 0.45), Vector2(-0.042, 0.42)]
	a._part(r.hand_r, Kit.forged(o, o.map(func(p): return Vector2(p.x * 0.35, 0.08 + p.y * 0.86)), 0.014), rust, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	# targe brisée : planches inégales, cerclage, umbo
	var wood: Material = a._mat(Color(0.4, 0.27, 0.16), 0.9, 0.0, false, "wood")
	var sh: Node3D = a._pivot(r.hand_l, Vector3(-0.03, 0.04, 0.08))
	sh.set_meta("detail", 0.8)
	for i in 5:
		var x := 0.088 * (i - 2)
		var l := sqrt(maxf(0.05 - x * x, 0.004)) * 2.0 - (0.11 if i == 4 else 0.0)
		a._part(sh, a._box(Vector3(0.083, l, 0.04)), wood, Vector3(x, -0.05 if i == 4 else 0.0, 0), Vector3(0, 0, 0.02 * (i % 2)))
	for y in [-0.1, 0.1]:
		a._part(sh, a._box(Vector3(0.38, 0.032, 0.03)), rust, Vector3(-0.01, y, 0.022))
	a._part(sh, a._sphere(0.07), rust, Vector3(0, 0, 0.025), Vector3.ZERO, Vector3(1, 1, 0.7))

## SQUELETTE ARCHER : capuche en lambeaux, arc d'os, yeux bleus.
static func _bone_archer(a) -> void:
	a._style = "bow"
	a._height = 1.35
	var r := _bone_man(a, 0.92)
	a._eye_mat.albedo_color = Color(0.35, 0.8, 1.0)
	a._eye_mat.emission = Color(0.35, 0.8, 1.0)
	var cloth := a._mat(Color(0.2, 0.24, 0.32), 0.95, 0.0, true, "cloth") as StandardMaterial3D
	a._part(a._head, a._sphere(0.2), cloth, Vector3(0, 0.045, -0.07))
	a._part(a._head, a._torus_flat(0.135, 0.205), cloth, Vector3(0, 0.01, 0.05), Vector3(PI / 2 - 0.3, 0, 0), Vector3(1, 1.4, 1.18))
	for i in 8:
		var an := TAU * i / 8.0
		a._part(r.torso, Kit.feather_mesh(0.22 - 0.05 * (i % 2), 0.075, 0.014), cloth, Vector3(sin(an) * 0.17, 0.47, cos(an) * 0.13), Vector3(PI - 0.5, an, 0))
	a._part(a._head, a._prism(Vector3(0.24, 0.26, 0.2)), cloth, Vector3(0, 0.17, -0.15), Vector3(-0.9, 0, 0))
	Kit.cape(a, r.back, cloth, 0.4, 0.6)
	var bow: Node3D = a._pivot(r.hand_l, Vector3(0, 0, 0.04))
	bow.rotation.x = 1.2
	for k in [-1.0, 1.0]:
		Kit.bone_between(a, bow, Vector3(0, 0, 0.08), Vector3(0, 0.3 * k, 0.04), 0.045, r.bone)
		Kit.bone_between(a, bow, Vector3(0, 0.3 * k, 0.04), Vector3(0, 0.52 * k, -0.16), 0.035, r.bone)
	a._part(bow, a._cyl(0.008, 0.008, 1.04, 4), a._mat(Color(0.8, 0.85, 0.9)), Vector3(0, 0, -0.16))

## ŒIL KAMIKAZE : globe veiné, iris incandescent, ailes de chauve-souris, pointes ; s'embrase.
static func _eye(a) -> void:
	a._height = 1.6
	a._body = a._pivot(a, Vector3.ZERO)
	var flesh: Material = a._mat(Color(0.93, 0.86, 0.82), 0.35, 0.0, true)
	var vein: Material = a._mat(Color(0.7, 0.12, 0.14), 0.5, 0.0, true)
	var wingm := a._mat(Color(0.4, 0.08, 0.14), 0.8, 0.0, false, "cloth") as StandardMaterial3D
	var dark: Material = a._mat(Color(0.16, 0.08, 0.1), 0.7)
	var eye: Node3D = a._pivot(a._body, Vector3(0, 1.1, 0))
	a._part(eye, a._sphere(0.34), flesh, Vector3.ZERO)
	a._eye_mat = a._emissive(Color(1.0, 0.32, 0.08), 2.6)
	a._part(eye, a._sphere(0.175), a._eye_mat, Vector3(0, -0.01, 0.235), Vector3.ZERO, Vector3(1, 1, 0.8))
	a._part(eye, a._sphere(0.1), dark, Vector3(0, -0.01, 0.325), Vector3.ZERO, Vector3(0.36, 1.25, 0.62))
	a._part(eye, a._torus_flat(0.15, 0.205), vein, Vector3(0, -0.01, 0.275), Vector3(PI / 2, 0, 0), Vector3(1, 0.8, 1))
	for i in 9:                                      # veines qui rampent depuis l'arrière
		var an := TAU * i / 9.0 + 0.2
		var d := Vector3(sin(an), cos(an), 0)
		var p0 := (d * 0.9 + Vector3(0, 0, 0.32)).normalized() * 0.34
		var p1 := (d * 0.75 + Vector3(0.16 * (i % 3 - 1), 0, 0.62)).normalized() * 0.345
		Kit.bone_between(a, eye, p0, p1, 0.022, vein)
	for i in 7:                                      # paupière lourde, cils d'épines
		var t := 0.36 * (i - 3)
		Kit.bone_between(a, eye, Vector3(sin(t) * 0.33, 0.2 + 0.1 * cos(t), 0.2), Vector3(sin(t) * 0.43, 0.27 + 0.15 * cos(t), 0.33), 0.028, dark)
	a._part(eye, a._capsule(0.06, 0.5), vein, Vector3(0, 0.23, 0.2), Vector3(0, 0, PI / 2))
	a._part(eye, a._sphere(0.36), vein, Vector3(0, 0.04, -0.09), Vector3.ZERO, Vector3(1, 1, 0.85))
	for i in 7:
		var an := TAU * i / 7.0
		a._part(eye, a._cyl(0.0, 0.055, 0.26, 6), dark, Vector3(sin(an) * 0.36, cos(an) * 0.36, -0.1), Vector3(0, 0, -an))
	for k in [-1.0, 1.0]:
		var w: Node3D = a._pivot(eye, Vector3(0.25 * k, 0.12, -0.1))
		Kit.wing(a, w, wingm, dark, k, 0.6)
		a._wings.append(w)
	for i in 3:
		Kit.bone_between(a, eye, Vector3(0.1 * (i - 1), -0.3, -0.1), Vector3(0.16 * (i - 1), -0.62, -0.22), 0.04, vein)

## CHAMPIGNON (slime) : gros chapeau tacheté, gueule, petites pattes ; rebondit.
static func _mushroom(a, s: float) -> void:
	a._style = "hop"
	a._height = 1.15 * s
	a._hop = true
	var flesh: Material = a._mat(Color(0.9, 0.82, 0.66), 0.85, 0.0, true)
	var cap: Material = a._mat(Color(0.78, 0.16, 0.2) if s > 0.8 else Color(0.5, 0.2, 0.66), 0.55, 0.0, true)
	var spot: Material = a._emissive(Color(1.0, 0.92, 0.6), 0.5)
	var dark: Material = a._mat(Color(0.12, 0.05, 0.06))
	a._body = a._pivot(a, Vector3.ZERO)
	for k in [-1.0, 1.0]:
		var hip: Node3D = a._pivot(a._body, Vector3(0.14 * k, 0.16, 0) * s)
		a._part(hip, a._sphere(0.13 * s), flesh, Vector3(0, -0.06, 0.04) * s, Vector3.ZERO, Vector3(1, 0.7, 1.4))
		a._legs.append(hip)
	a._part(a._body, a._cyl(0.2 * s, 0.32 * s, 0.5 * s, 14), flesh, Vector3(0, 0.36, 0) * s)
	a._head = a._pivot(a._body, Vector3(0, 0.6, 0) * s)
	var hat: Node3D = a._pivot(a._head, Vector3(0, 0.05, -0.07) * s)
	hat.rotation.x = -0.36
	a._part(hat, a._sphere(0.47 * s), cap, Vector3(0, 0.08, 0) * s, Vector3.ZERO, Vector3(1, 0.7, 1))
	a._part(hat, a._torus_flat(0.36 * s, 0.5 * s), cap, Vector3(0, 0.03, 0) * s, Vector3.ZERO, Vector3(1, 0.9, 1))
	for i in 9:                                      # bord ourlé, irrégulier
		var an := TAU * i / 9.0 + 0.3
		a._part(hat, a._sphere((0.09 + 0.025 * (i % 3)) * s), cap, Vector3(sin(an) * 0.43, 0.015, cos(an) * 0.43) * s, Vector3.ZERO, Vector3(1.2, 0.7, 1.2))
	a._part(hat, a._cyl(0.43 * s, 0.24 * s, 0.1 * s, 20), flesh, Vector3(0, -0.03, 0) * s)
	for i in 18:
		var an := TAU * i / 18.0
		Kit.bone_between(a, hat, Vector3(sin(an) * 0.2, -0.085, cos(an) * 0.2) * s, Vector3(sin(an) * 0.42, -0.005, cos(an) * 0.42) * s, 0.024 * s, flesh)
	a._part(a._body, a._torus_flat(0.21 * s, 0.31 * s), flesh, Vector3(0, 0.2, 0) * s, Vector3.ZERO, Vector3(1.05, 0.8, 1.05))
	for k in [-1.0, 1.0]:                            # bras courts
		Kit.bone_between(a, a._body, Vector3(0.22 * k, 0.36, 0.06) * s, Vector3(0.38 * k, 0.24, 0.16) * s, 0.075 * s, flesh)
		a._part(a._body, a._sphere(0.065 * s), flesh, Vector3(0.385 * k, 0.235, 0.165) * s)
		a._part(a._body, a._capsule(0.03 * s, 0.14 * s), flesh, Vector3(0.095 * k, 0.505, 0.215) * s, Vector3(0, 0, PI / 2 + 0.4 * k))
	for i in 7:
		var an := TAU * i / 6.0
		var d := Vector3(sin(an) * 0.88, 0.48, cos(an) * 0.88) if i < 6 else Vector3.UP
		a._part(hat, a._sphere((0.095 - 0.02 * (i % 2)) * s), spot, Vector3(d.x * 0.45, 0.08 + d.y * 0.33, d.z * 0.45) * s, Vector3.ZERO, Vector3(1, 0.55, 1))
	a._eye_mat = a._emissive(Color(1.0, 0.9, 0.3), 2.0)
	for k in [-0.09, 0.09]:
		a._part(a._body, a._sphere(0.055 * s), a._eye_mat, Vector3(k, 0.44, 0.23) * s)
	a._part(a._body, a._box(Vector3(0.26, 0.09, 0.06) * s), dark, Vector3(0, 0.28, 0.27) * s)
	for i in 4:
		a._part(a._body, a._cyl(0.03 * s, 0.0, 0.07 * s, 5), flesh, Vector3(-0.09 + 0.06 * i, 0.3, 0.3) * s)

static func _robe(a, robe: Material, trim: Material) -> Dictionary:
	a._hover = true
	var r := Kit.man(a, {"w": 0.85, "h": 0.95, "skin": robe, "top": robe, "leg": robe, "legs": false})
	a._part(a._body, a._cyl(0.22, 0.46, 0.75, 14), robe, Vector3(0, 0.36, 0))
	for i in 8:
		var an := TAU * i / 8.0
		a._part(a._body, a._prism(Vector3(0.26, 0.26, 0.04)), robe, Vector3(sin(an) * 0.42, -0.06, cos(an) * 0.42), Vector3(PI, an, 0))
	a._part(r.torso, a._cyl(0.22, 0.24, 0.07, 14), trim, Vector3(0, 0.03, 0))
	for i in 9:
		var an := TAU * (i + 0.5) / 9.0
		Kit.bone_between(a, a._body, Vector3(sin(an) * 0.43, 0.04, cos(an) * 0.43), Vector3(sin(an) * 0.22, 0.7, cos(an) * 0.22), 0.07, robe)
	# Étole : deux bandes qui partent du col et s'écartent vers le bas, frangées, avec un fermoir losange.
	# Avant, un rectangle de liseré creusé d'un rectangle de robe : un simple cadre posé sur le devant.
	for k in [-1.0, 1.0]:
		a._part(a._body, a._box(Vector3(0.065, 0.66, 0.03)), trim, Vector3(k * 0.075, 0.36, 0.39), Vector3(-0.31, 0, k * 0.07))
		for q in 3:
			a._part(a._body, a._cyl(0.012, 0.0, 0.07, 4), trim, Vector3(k * (0.1 + 0.02 * q) - 0.02, 0.01, 0.5), Vector3(-0.31, 0, 0))
	a._part(a._body, a._box(Vector3(0.09, 0.09, 0.03)), trim, Vector3(0, 0.6, 0.33), Vector3(-0.31, 0, PI / 4))
	a._part(a._body, a._box(Vector3(0.045, 0.045, 0.03)), robe, Vector3(0, 0.6, 0.342), Vector3(-0.31, 0, PI / 4))
	a._part(r.torso, a._torus_flat(0.17, 0.25), robe, Vector3(0, 0.48, 0), Vector3.ZERO, Vector3(1.15, 0.9, 0.9))
	for i in 2:
		a._part(a._elbows[i], a._cyl(0.07, 0.16, 0.24, 14), robe, Vector3(0, -0.12, 0))
		a._part(a._elbows[i], a._torus_flat(0.13, 0.165), trim, Vector3(0, -0.23, 0), Vector3.ZERO, Vector3(1, 0.7, 1))
	return r

## NÉCROMANCIEN : robe noire, crâne de bélier, bâton-crâne, deux crânes verts en orbite.
static func _necro(a) -> void:
	a._style = "staff"
	a._height = 1.75
	var robe: Material = a._mat(Color(0.13, 0.17, 0.16), 0.95, 0.0, true, "cloth")
	var trim: Material = a._mat(Color(0.35, 0.5, 0.3), 0.8, 0.0, false, "cloth")
	var bone: Material = a._mat(Color(0.85, 0.82, 0.7), 0.75, 0.0, false, "wood")
	var glow: Material = a._emissive(Color(0.35, 1.0, 0.45), 2.6)
	a._eye_mat = glow
	var r := _robe(a, robe, trim)
	Kit.skull(a, a._head, 0.18, bone, glow)
	a._part(a._head, a._sphere(0.22), robe, Vector3(0, 0.06, -0.1))
	a._part(a._head, a._torus_flat(0.16, 0.235), robe, Vector3(0, 0.02, 0.0), Vector3(PI / 2 - 0.3, 0, 0), Vector3(1, 1.4, 1.15))
	for k in [-1.0, 1.0]:                            # cornes enroulées, annelées
		for i in 9:
			var an := 0.5 + 0.62 * i
			var q := 0.17 * (1.0 - 0.065 * i)
			a._part(a._head, a._sphere(0.066 * (1.0 - 0.085 * i)), bone, Vector3((0.2 + 0.024 * i) * k, 0.06 + q * sin(an + 0.9), -0.02 - q * cos(an + 0.9)), Vector3.ZERO, Vector3(1.1, 1, 1))
	for i in 4:
		a._part(r.torso, a._box(Vector3(0.3 - 0.03 * i, 0.03, 0.03)), bone, Vector3(0, 0.16 + 0.08 * i, 0.19))
	var st: Node3D = a._pivot(r.hand_r, Vector3.ZERO)
	st.rotation.x = 0.5
	a._part(st, a._cyl(0.03, 0.035, 1.4, 7), bone, Vector3(0, 0.15, 0))
	Kit.skull(a, st, 0.12, bone, glow, Vector3(0, 0.95, 0))
	a._part(st, a._sphere(0.2), a._halo_mat(Color(0.3, 1.0, 0.4)), Vector3(0, 0.95, 0))
	var orb: Node3D = a._pivot(a, Vector3(0, 1.1, 0))
	for k in [0.0, PI]:
		var sk: Node3D = a._pivot(orb, Vector3(sin(k) * 0.75, 0, cos(k) * 0.75))
		sk.rotation.y = k
		Kit.skull(a, sk, 0.11, bone, glow)
	a._orbits.append(orb)

## SORCIER : mitre cornue, robe pourpre, mains enflammées, cercle runique flottant.
static func _sorcerer(a) -> void:
	a._style = "cast"
	a._height = 1.75
	var robe: Material = a._mat(Color(0.4, 0.1, 0.36), 0.9, 0.0, true, "cloth")
	var gold: Material = a._mat(Color(0.85, 0.62, 0.22), 0.4, 0.6, false, "metal")
	var dark: Material = a._mat(Color(0.06, 0.03, 0.07))
	var fire: Material = a._emissive(Color(1.0, 0.4, 0.75), 2.8)
	a._eye_mat = fire
	var r := _robe(a, robe, gold)
	a._part(a._head, a._sphere(0.2), dark, Vector3.ZERO)
	a._part(a._head, a._sphere(0.24), robe, Vector3(0, 0.04, -0.06))
	for k in [-0.07, 0.07]:
		a._part(a._head, a._sphere(0.04), fire, Vector3(k, 0.0, 0.18))
	a._part(a._head, a._prism(Vector3(0.36, 0.5, 0.16)), robe, Vector3(0, 0.4, -0.02))
	a._part(a._head, a._prism(Vector3(0.1, 0.34, 0.18)), gold, Vector3(0, 0.36, -0.01))
	a._part(a._head, a._cyl(0.22, 0.23, 0.06, 14), gold, Vector3(0, 0.15, -0.02))
	for k in [-1.0, 1.0]:
		a._part(r.torso, a._prism(Vector3(0.26, 0.3, 0.2)), robe, Vector3(0.36 * k, 0.56, 0), Vector3(0, 0, -0.5 * k))
	for h in [r.hand_l, r.hand_r]:
		a._part(h, a._sphere(0.1), fire, Vector3(0, -0.03, 0.04))
		a._part(h, a._sphere(0.17), a._halo_mat(Color(1.0, 0.3, 0.7)), Vector3(0, -0.03, 0.04))
	var ring: Node3D = a._pivot(a, Vector3(0, 1.2, -0.4))
	ring.set_meta("spin_z", true)
	a._part(ring, a._torus_flat(0.58, 0.62), fire, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	for i in 6:
		var an := TAU * i / 6.0
		a._part(ring, a._prism(Vector3(0.1, 0.16, 0.03)), fire, Vector3(sin(an) * 0.6, cos(an) * 0.6, 0), Vector3(0, 0, -an))
	a._orbits.append(ring)
