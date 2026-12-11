extends RefCounted
## MONSTRES du NEXT Mode : un modèle 3D original par type d'ennemi (Enemy.Type), silhouettes
## distinctes. Les élites portent une couronne de pointes et un anneau doré au sol.

const Kit := preload("res://scripts/next/NextKit.gd")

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
		var gold: Material = a._emissive(Color(1.0, 0.75, 0.25), 1.6)
		a._rune = a._part(a, a._torus_flat(0.55, 0.62), gold, Vector3(0, 0.03, 0), Vector3.ZERO, Vector3(1, 0.1, 1))
		if a._head != null:
			for i in 5:
				var an := TAU * i / 5.0
				a._part(a._head, a._cyl(0.0, 0.045, 0.2, 5), gold, Vector3(sin(an) * 0.15, 0.26, cos(an) * 0.15))
		a.scale = Vector3.ONE * 1.3

static func _goblin(a) -> void:
	a._style = "club"
	a._height = 1.25
	a._hunch = 0.35
	var skin: Material = a._mat(Color(0.4, 0.62, 0.22), 0.75, 0.0, true)
	var rag: Material = a._mat(Color(0.42, 0.26, 0.15), 0.95, 0.0, true, "cloth")
	var dark: Material = a._mat(Color(0.2, 0.14, 0.1), 0.95, 0.0, true, "wood")
	var iron: Material = a._mat(Color(0.48, 0.42, 0.38), 0.6, 0.5, false, "metal")
	var ivory: Material = a._mat(Color(0.92, 0.88, 0.72), 0.7)
	var r := Kit.man(a, {"w": 0.95, "h": 0.8, "skin": skin, "top": rag, "leg": dark, "boot": skin, "glove": skin, "arm": skin})
	a._part(a._head, a._sphere(0.22), skin, Vector3.ZERO, Vector3.ZERO, Vector3(1.15, 0.9, 1.0))
	for k in [-1.0, 1.0]:
		a._part(a._head, a._cyl(0.0, 0.1, 0.42, 6), skin, Vector3(0.36 * k, 0.07, -0.04), Vector3(0, 0, -1.25 * k), Vector3(1, 1, 0.45))
		a._part(a._head, a._cyl(0.025, 0.0, 0.12, 6), ivory, Vector3(0.08 * k, -0.1, 0.2))
	a._part(a._head, a._cyl(0.0, 0.07, 0.24, 6), skin, Vector3(0, -0.01, 0.26), Vector3(1.9, 0, 0))
	a._eye_mat = a._emissive(Color(1.0, 0.85, 0.15), 2.4)
	for k in [-0.09, 0.09]:
		a._part(a._head, a._sphere(0.05), a._eye_mat, Vector3(k, 0.06, 0.18))
	a._part(a._head, a._cyl(0.16, 0.23, 0.1, 10), iron, Vector3(0, 0.16, -0.01))
	a._part(r.torso, a._sphere(0.16), iron, Vector3(-0.3, 0.4, 0), Vector3.ZERO, Vector3(1, 0.7, 1))
	a._part(r.hand_r, a._cyl(0.03, 0.035, 0.7, 8), dark, Vector3(0, 0, 0.2), Vector3(PI / 2, 0, 0))
	a._part(r.hand_r, a._box(Vector3(0.36, 0.05, 0.26)), iron, Vector3(0.1, 0, 0.46), Vector3(0, 0.35, 0))

static func ribs(a, torso: Node3D, bone: Material, s: float) -> void:
	a._part(torso, a._capsule(0.04 * s, 0.6 * s), bone, Vector3(0, 0.24, -0.06) * s)
	for i in 4:
		a._part(torso, a._torus_flat((0.15 + 0.018 * i) * s, (0.18 + 0.018 * i) * s), bone, Vector3(0, 0.2 + 0.085 * i, 0) * s, Vector3.ZERO, Vector3(1, 0.8, 0.72))
	a._part(torso, a._sphere(0.15 * s), bone, Vector3(0, 0.0, 0) * s, Vector3.ZERO, Vector3(1.1, 0.55, 0.7))

static func _bone_man(a, h: float) -> Dictionary:
	var bone: Material = a._mat(Color(0.88, 0.84, 0.72), 0.75, 0.0, true, "wood")
	a._eye_mat = a._emissive(Color(1.0, 0.35, 0.15), 3.0)
	var r := Kit.man(a, {"w": 0.62, "h": h, "skin": bone, "chest": false})
	ribs(a, r.torso, bone, h)
	for k in [-1.0, 1.0]:
		a._part(r.torso, a._sphere(0.09 * h), bone, Vector3(0.2 * k, 0.46, 0) * h)
	Kit.skull(a, a._head, 0.19 * h, bone, a._eye_mat)
	r["bone"] = bone
	return r

## SQUELETTE GUERRIER : lame rouillée, targe brisée, casque fendu, course désarticulée.
static func _skeleton(a) -> void:
	a._style = "sword"
	a._height = 1.35
	var r := _bone_man(a, 0.92)
	var rust: Material = a._mat(Color(0.5, 0.32, 0.22), 0.7, 0.5, false, "metal")
	var cloth: Material = a._mat(Color(0.45, 0.1, 0.12), 0.95, 0.0, false, "cloth")
	a._part(a._head, a._cyl(0.1, 0.195, 0.14, 10), rust, Vector3(0, 0.13, -0.02), Vector3(-0.1, 0, 0.1))
	a._part(r.torso, a._box(Vector3(0.24, 0.34, 0.04)), cloth, Vector3(0, -0.2, 0.1))
	a._part(r.torso, a._sphere(0.14), rust, Vector3(0.24, 0.46, 0), Vector3.ZERO, Vector3(1, 0.7, 1))
	a._part(r.hand_r, a._box(Vector3(0.07, 0.03, 0.7)), rust, Vector3(0, 0, 0.36))
	a._part(r.hand_r, a._box(Vector3(0.22, 0.05, 0.05)), rust, Vector3(0, 0, 0.05))
	a._part(r.hand_l, a._cyl(0.22, 0.22, 0.05, 7), a._mat(Color(0.35, 0.24, 0.15), 0.9, 0.0, false, "wood"), Vector3(-0.03, 0.04, 0.07), Vector3(PI / 2, 0, 0))

## SQUELETTE ARCHER : capuche en lambeaux, arc d'os, yeux bleus.
static func _bone_archer(a) -> void:
	a._style = "bow"
	a._height = 1.35
	var r := _bone_man(a, 0.92)
	a._eye_mat.albedo_color = Color(0.35, 0.8, 1.0)
	a._eye_mat.emission = Color(0.35, 0.8, 1.0)
	var cloth := a._mat(Color(0.2, 0.24, 0.32), 0.95, 0.0, true, "cloth") as StandardMaterial3D
	a._part(a._head, a._sphere(0.22), cloth, Vector3(0, 0.05, -0.07))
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
	a._part(eye, a._sphere(0.2), a._eye_mat, Vector3(0, 0, 0.2), Vector3.ZERO, Vector3(1, 1, 0.8))
	a._part(eye, a._sphere(0.1), dark, Vector3(0, 0, 0.31), Vector3.ZERO, Vector3(0.45, 1.2, 0.7))
	a._part(eye, a._sphere(0.36), vein, Vector3(0, 0.05, -0.06), Vector3.ZERO, Vector3(1, 1, 0.9))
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
	a._part(a._head, a._sphere(0.5 * s), cap, Vector3(0, 0.08, 0) * s, Vector3.ZERO, Vector3(1, 0.62, 1))
	a._part(a._head, a._cyl(0.48 * s, 0.4 * s, 0.07 * s, 18), flesh, Vector3.ZERO)
	for i in 7:
		var an := TAU * i / 6.0
		var d := Vector3(sin(an) * 0.88, 0.48, cos(an) * 0.88) if i < 6 else Vector3.UP
		a._part(a._head, a._sphere(0.085 * s), spot, Vector3(d.x * 0.48, 0.08 + d.y * 0.3, d.z * 0.48) * s, Vector3.ZERO, Vector3(1, 0.6, 1))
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
	for i in 2:
		a._part(a._elbows[i], a._cyl(0.07, 0.16, 0.24, 10), robe, Vector3(0, -0.12, 0))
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
	a._part(a._head, a._sphere(0.24), robe, Vector3(0, 0.06, -0.09))
	for k in [-1.0, 1.0]:
		Kit.bone_between(a, a._head, Vector3(0.13 * k, 0.12, 0), Vector3(0.38 * k, 0.24, -0.1), 0.075, bone)
		Kit.bone_between(a, a._head, Vector3(0.36 * k, 0.23, -0.1), Vector3(0.42 * k, -0.02, 0.1), 0.055, bone)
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
