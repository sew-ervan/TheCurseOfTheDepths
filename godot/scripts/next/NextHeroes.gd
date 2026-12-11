extends RefCounted
## LES SIX HÉROS du NEXT Mode : modèles 3D originaux, une silhouette par classe (reconnaissable en
## vue de 3/4 sans couleur) + arme. `style` pilote les animations d'attaque (NextActor).

const Kit := preload("res://scripts/next/NextKit.gd")
const ARS := preload("res://scripts/Arsenal.gd")

static func build(a, cls: int, weapon := 0, shield := 0) -> void:
	a._height = 1.55
	match cls:
		1: _assassin(a, weapon)
		2: _mage(a)
		3: _berserker(a)
		4: _ranger(a, weapon)
		5: _paladin(a, weapon, shield)
		_: _warrior(a, weapon)
	if weapon > 0:
		if ARS.is_melee(weapon):
			_great_weapon(a, weapon)
		else:
			_found_weapon(a, weapon)
	if shield > 0:
		_shield(a, shield)

## Main gauche libre : avec une arme trouvée, le bouclier / l'arc / la seconde dague passent dans le dos.
static func _off(a, r: Dictionary, weapon: int, pos: Vector3, back_rot := Vector3.ZERO, back_pos := Vector3.ZERO) -> Node3D:
	if weapon <= 0:
		return a._pivot(r.hand_l, pos)
	var p: Node3D = a._pivot(r.torso, Vector3(0, 0.25, -0.36) + back_pos)
	p.rotation = back_rot
	return p

static func _face(a, skin: Material, beard: Material = null) -> void:
	a._part(a._head, a._sphere(0.19), skin, Vector3.ZERO, Vector3.ZERO, Vector3(0.95, 1.05, 1.0))
	a._eye_mat = a._emissive(Color(0.95, 0.95, 1.0), 0.6)
	for sx in [-0.07, 0.07]:
		a._part(a._head, a._sphere(0.032), a._eye_mat, Vector3(sx, 0.02, 0.17))
	if beard != null:
		a._part(a._head, a._cyl(0.15, 0.03, 0.26, 8), beard, Vector3(0, -0.17, 0.11), Vector3(-0.2, 0, 0))

static func _blade(a, p: Node3D, steel: Material, grip: Material, guard: Material, length: float, width: float) -> void:
	a._part(p, a._cyl(0.028, 0.028, 0.22, 8), grip, Vector3(0, 0, -0.04), Vector3(PI / 2, 0, 0))
	a._part(p, a._sphere(0.045), guard, Vector3(0, 0, -0.17))
	a._part(p, a._box(Vector3(width * 3.4, 0.05, 0.06)), guard, Vector3(0, 0, 0.08))
	a._part(p, a._box(Vector3(width, 0.03, length)), steel, Vector3(0, 0, 0.1 + length * 0.5))
	a._part(p, a._prism(Vector3(width, width * 1.6, 0.03)), steel, Vector3(0, 0, 0.1 + length + width * 0.75), Vector3(PI / 2, 0, 0))

## GUERRIER : harnois bleu acier, heaume à cimier rouge, écu et épée longue.
static func _warrior(a, weapon := 0) -> void:
	a._style = "sword"
	var steel: Material = a._mat(Color(0.62, 0.68, 0.8), 0.35, 0.65, true, "metal")
	var blue: Material = a._mat(Color(0.16, 0.3, 0.66), 0.8, 0.0, true, "cloth")
	var dark: Material = a._mat(Color(0.2, 0.22, 0.28), 0.5, 0.5, false, "metal")
	var gold: Material = a._mat(Color(0.9, 0.68, 0.26), 0.35, 0.6, false, "metal")
	var red: Material = a._mat(Color(0.75, 0.1, 0.12), 0.85, 0.0, false, "cloth")
	var r := Kit.man(a, {"w": 1.15, "skin": steel, "top": steel, "leg": dark, "boot": steel, "glove": steel, "arm": dark})
	a._part(r.torso, a._box(Vector3(0.3, 0.62, 0.05)), blue, Vector3(0, 0.1, 0.2))
	a._part(r.torso, a._box(Vector3(0.3, 0.4, 0.05)), blue, Vector3(0, -0.08, -0.19))
	a._part(r.torso, a._cyl(0.25, 0.25, 0.08, 14), gold, Vector3(0, 0.07, 0), Vector3.ZERO, Vector3(1, 1, 0.8))
	for sx in [-1.0, 1.0]:
		a._part(r.torso, a._sphere(0.17), steel, Vector3(0.38 * sx, 0.5, 0), Vector3.ZERO, Vector3(1.1, 0.8, 1.1))
		a._part(r.torso, a._torus_flat(0.14, 0.18), gold, Vector3(0.38 * sx, 0.45, 0), Vector3.ZERO, Vector3(1.1, 0.5, 1.1))
	a._part(a._head, a._cyl(0.2, 0.22, 0.34, 14), steel, Vector3(0, 0.03, 0))
	a._part(a._head, a._sphere(0.2), steel, Vector3(0, 0.2, 0), Vector3.ZERO, Vector3(1, 0.7, 1))
	a._part(a._head, a._box(Vector3(0.3, 0.045, 0.1)), dark, Vector3(0, 0.07, 0.17))
	a._eye_mat = a._emissive(Color(0.6, 0.85, 1.0), 1.6)
	for sx in [-0.07, 0.07]:
		a._part(a._head, a._box(Vector3(0.06, 0.025, 0.03)), a._eye_mat, Vector3(sx, 0.07, 0.215))
	for i in 5:
		a._part(a._head, a._box(Vector3(0.06, 0.2 - 0.02 * absf(i - 1), 0.1)), red, Vector3(0, 0.38 - 0.035 * i * i * 0.3, 0.14 - 0.1 * i), Vector3(-0.3 + 0.2 * i, 0, 0))
	Kit.cape(a, r.back, a._mat(Color(0.12, 0.22, 0.5), 0.9, 0.0, false, "cloth"), 0.5, 0.75)
	_blade(a, r.hand_r, a._mat(Color(0.86, 0.9, 1.0), 0.2, 0.7, false, "metal"), dark, gold, 0.85, 0.085)

## ASSASSIN : silhouette basse et fine, capuche, masque, longue écharpe violette, deux dagues.
static func _assassin(a, weapon := 0) -> void:
	a._style = "dagger"
	var night: Material = a._mat(Color(0.2, 0.18, 0.28), 0.9, 0.0, true, "cloth")
	var dark: Material = a._mat(Color(0.11, 0.1, 0.15), 0.9, 0.0, true, "cloth")
	var violet := a._mat(Color(0.55, 0.16, 0.7), 0.85, 0.0, false, "cloth") as StandardMaterial3D
	var skin: Material = a._mat(Color(0.8, 0.65, 0.55), 0.8, 0.0, true)
	var steel: Material = a._mat(Color(0.75, 0.82, 0.88), 0.2, 0.8, false, "metal")
	var r := Kit.man(a, {"w": 0.86, "skin": dark, "top": night, "leg": dark, "boot": dark, "glove": dark, "arm": night})
	a._hunch = 0.28
	_face(a, skin)
	a._eye_mat.emission = Color(0.85, 0.3, 1.0)
	a._eye_mat.emission_energy_multiplier = 2.5
	a._part(a._head, a._cyl(0.2, 0.16, 0.16, 12), dark, Vector3(0, -0.09, 0.03))
	a._part(a._head, a._sphere(0.235), night, Vector3(0, 0.05, -0.045), Vector3.ZERO, Vector3(1, 1.05, 1.0))
	a._part(a._head, a._prism(Vector3(0.22, 0.36, 0.2)), night, Vector3(0, 0.22, -0.16), Vector3(-0.9, 0, 0))
	a._part(r.torso, a._cyl(0.22, 0.25, 0.12, 12), violet, Vector3(0, 0.52, 0), Vector3.ZERO, Vector3(1, 1, 0.85))
	for sx in [-0.14, 0.14]:
		var tail: Node3D = a._pivot(r.back, Vector3(sx, 0.02, 0))
		Kit.cape(a, tail, violet, 0.15, 0.85)
	for k in [-1.0, 1.0]:
		a._part(r.torso, a._box(Vector3(0.5, 0.06, 0.03)), dark, Vector3(0, 0.28, 0.19), Vector3(0, 0, 0.6 * k))
		a._part(r.torso, a._box(Vector3(0.07, 0.16, 0.05)), steel, Vector3(0.13 * k, 0.05, 0.16), Vector3(0, 0, 0.3 * k))
	for h in [r.hand_r, _off(a, r, weapon, Vector3.ZERO, Vector3(1.9, 0.5, 0), Vector3(-0.1, -0.2, 0.06))]:
		_blade(a, h, steel, dark, violet, 0.42, 0.065)

## MAGE : robe ample à étoiles, grand chapeau pointu plié, barbe blanche, bâton à orbe.
static func _mage(a) -> void:
	a._style = "staff"
	var robe: Material = a._mat(Color(0.2, 0.24, 0.72), 0.85, 0.0, true, "cloth")
	var robe2: Material = a._mat(Color(0.13, 0.13, 0.42), 0.9, 0.0, true, "cloth")
	var gold: Material = a._mat(Color(0.95, 0.75, 0.3), 0.4, 0.5, false, "metal")
	var skin: Material = a._mat(Color(0.92, 0.76, 0.64), 0.8, 0.0, true)
	var white: Material = a._mat(Color(0.92, 0.92, 0.95), 0.95, 0.0, false, "cloth")
	var wood: Material = a._mat(Color(0.42, 0.28, 0.16), 0.9, 0.0, false, "wood")
	var arc: Material = a._emissive(Color(0.45, 0.75, 1.0), 3.0)
	var r := Kit.man(a, {"w": 0.95, "skin": skin, "top": robe, "leg": robe2, "boot": robe2, "glove": skin, "arm": robe})
	a._part(r.torso, a._cyl(0.22, 0.44, 0.62, 16), robe, Vector3(0, -0.24, 0))
	a._part(r.torso, a._torus_flat(0.4, 0.46), gold, Vector3(0, -0.54, 0), Vector3.ZERO, Vector3(1, 0.5, 1))
	a._part(r.torso, a._box(Vector3(0.13, 0.95, 0.05)), robe2, Vector3(0, 0.0, 0.26), Vector3(-0.16, 0, 0))
	a._part(r.torso, a._cyl(0.24, 0.24, 0.07, 14), gold, Vector3(0, 0.08, 0))
	for i in 6:
		var ang := TAU * i / 6.0 + 0.3
		a._part(r.torso, a._sphere(0.028), arc, Vector3(sin(ang) * 0.36, -0.3 - 0.06 * (i % 2), cos(ang) * 0.36))
	for i in 2:
		a._part(a._elbows[i], a._cyl(0.08, 0.17, 0.26, 12), robe, Vector3(0, -0.12, 0))
	_face(a, skin, white)
	a._part(a._head, a._cyl(0.1, 0.1, 0.05, 8), white, Vector3(0, -0.06, 0.16), Vector3.ZERO, Vector3(1.2, 1, 0.6))
	a._part(a._head, a._cyl(0.42, 0.44, 0.04, 20), robe, Vector3(0, 0.12, 0), Vector3(-0.08, 0, 0))
	a._part(a._head, a._cyl(0.13, 0.24, 0.3, 14), robe, Vector3(0, 0.28, 0))
	a._part(a._head, a._cyl(0.235, 0.245, 0.06, 14), gold, Vector3(0, 0.16, 0))
	a._part(a._head, a._cyl(0.05, 0.13, 0.22, 10), robe, Vector3(0.03, 0.5, -0.05), Vector3(-0.45, 0, -0.2))
	a._part(a._head, a._cyl(0.0, 0.055, 0.2, 8), robe, Vector3(0.1, 0.62, -0.17), Vector3(-1.2, 0, -0.5))
	a._part(a._head, a._sphere(0.045), arc, Vector3(0.14, 0.65, -0.26))
	var st: Node3D = a._pivot(r.hand_r, Vector3.ZERO)
	st.rotation.x = 0.5
	a._part(st, a._cyl(0.03, 0.04, 1.5, 8), wood, Vector3(0, 0.2, 0))
	for k in 3:
		var an := TAU * k / 3.0
		Kit.bone_between(a, st, Vector3(0, 0.9, 0), Vector3(sin(an) * 0.13, 1.14, cos(an) * 0.13), 0.03, wood)
	var orb: MeshInstance3D = a._part(st, a._sphere(0.11), arc, Vector3(0, 1.15, 0))
	orb.set_meta("keep", true)
	a._part(st, a._sphere(0.19), a._halo_mat(Color(0.35, 0.6, 1.0)), Vector3(0, 1.15, 0))

## BERSERKER : colosse torse nu, manteau de fourrure, casque cornu, barbe rousse, grande hache.
static func _berserker(a) -> void:
	a._style = "axe"
	var skin: Material = a._mat(Color(0.85, 0.6, 0.46), 0.75, 0.0, true)
	var fur: Material = a._mat(Color(0.34, 0.22, 0.14), 1.0, 0.0, true, "cloth")
	var leather: Material = a._mat(Color(0.3, 0.17, 0.1), 0.9, 0.0, true, "wood")
	var iron: Material = a._mat(Color(0.5, 0.5, 0.54), 0.4, 0.7, false, "metal")
	var horn: Material = a._mat(Color(0.88, 0.82, 0.68), 0.7, 0.0, false, "wood")
	var red: Material = a._mat(Color(0.75, 0.22, 0.08), 1.0, 0.0, false, "cloth")
	var paint: Material = a._mat(Color(0.75, 0.08, 0.1), 0.9)
	var r := Kit.man(a, {"w": 1.4, "h": 1.05, "skin": skin, "top": skin, "leg": leather, "boot": fur, "glove": leather, "arm": skin})
	a._height = 1.7
	a._hunch = 0.12
	for k in [-1.0, 1.0]:
		a._part(r.torso, a._sphere(0.15), skin, Vector3(0.15 * k, 0.42, 0.16), Vector3.ZERO, Vector3(1.1, 0.8, 0.6))
		a._part(r.torso, a._box(Vector3(0.05, 0.34, 0.03)), paint, Vector3(0.14 * k, 0.4, 0.26), Vector3(0.1, 0, 0.4 * k))
		a._part(r.torso, a._sphere(0.23), fur, Vector3(0.42 * k, 0.56, -0.02), Vector3.ZERO, Vector3(1.1, 0.75, 1.1))
		for i in 3:
			a._part(r.torso, a._cyl(0.0, 0.06, 0.2, 6), fur, Vector3((0.4 + 0.1 * i) * k, 0.66 - 0.06 * i, 0.08 - 0.12 * i), Vector3(0, 0, -0.7 * k))
	a._part(r.torso, a._sphere(0.34), fur, Vector3(0, 0.52, -0.16), Vector3.ZERO, Vector3(1.2, 0.8, 0.7))
	a._part(r.torso, a._cyl(0.29, 0.29, 0.12, 14), leather, Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1, 1, 0.8))
	a._part(r.torso, a._box(Vector3(0.16, 0.14, 0.05)), iron, Vector3(0, 0.1, 0.23))
	a._part(r.torso, a._box(Vector3(0.34, 0.36, 0.05)), fur, Vector3(0, -0.1, 0.2))
	_face(a, skin, red)
	a._part(a._head, a._box(Vector3(0.3, 0.06, 0.02)), paint, Vector3(0, 0.0, 0.185))
	a._part(a._head, a._sphere(0.2), red, Vector3(0, -0.02, -0.07), Vector3.ZERO, Vector3(1.1, 1.0, 0.9))
	a._part(a._head, a._cyl(0.14, 0.215, 0.16, 12), iron, Vector3(0, 0.14, 0))
	a._part(a._head, a._sphere(0.14), iron, Vector3(0, 0.22, 0), Vector3.ZERO, Vector3(1, 0.6, 1))
	for k in [-1.0, 1.0]:
		Kit.bone_between(a, a._head, Vector3(0.17 * k, 0.14, 0), Vector3(0.36 * k, 0.22, 0.02), 0.07, horn)
		Kit.bone_between(a, a._head, Vector3(0.34 * k, 0.2, 0.02), Vector3(0.42 * k, 0.45, 0.06), 0.05, horn)
	var ax: Node3D = r.hand_r
	a._part(ax, a._cyl(0.035, 0.04, 1.35, 8), leather, Vector3(0, 0, 0.3), Vector3(PI / 2, 0, 0))
	for k in [-1.0, 1.0]:
		a._part(ax, a._cyl(0.32, 0.32, 0.05, 3), iron, Vector3(0.2 * k, 0, 0.86), Vector3(0, PI / 2 * k, 0), Vector3(1.0, 1, 0.75))
		a._part(ax, a._cyl(0.33, 0.33, 0.025, 20), a._mat(Color(0.85, 0.87, 0.92), 0.2, 0.8, false, "metal"), Vector3(0.16 * k, 0, 0.86), Vector3.ZERO, Vector3(0.75, 1, 0.95))
	a._part(ax, a._cyl(0.0, 0.07, 0.22, 8), iron, Vector3(0, 0, 1.06), Vector3(PI / 2, 0, 0))

## RÔDEUR : cape à capuche verte, carquois, arc long.
static func _ranger(a, weapon := 0) -> void:
	a._style = "bow"
	var green: Material = a._mat(Color(0.2, 0.46, 0.22), 0.9, 0.0, true, "cloth")
	var green2 := a._mat(Color(0.12, 0.3, 0.15), 0.95, 0.0, false, "cloth") as StandardMaterial3D
	var leather: Material = a._mat(Color(0.46, 0.3, 0.17), 0.9, 0.0, true, "wood")
	var dark: Material = a._mat(Color(0.25, 0.18, 0.12), 0.9, 0.0, true, "wood")
	var skin: Material = a._mat(Color(0.9, 0.72, 0.58), 0.8, 0.0, true)
	var feather: Material = a._mat(Color(0.9, 0.3, 0.2), 0.9)
	var r := Kit.man(a, {"w": 0.95, "skin": skin, "top": green, "leg": dark, "boot": leather, "glove": leather, "arm": green})
	_face(a, skin)
	a._part(a._head, a._sphere(0.23), green2, Vector3(0, 0.06, -0.05), Vector3.ZERO, Vector3(1, 1.0, 1.0))
	a._part(a._head, a._prism(Vector3(0.28, 0.32, 0.22)), green2, Vector3(0, 0.2, -0.14), Vector3(-1.0, 0, 0))
	a._part(a._head, a._prism(Vector3(0.34, 0.12, 0.16)), green2, Vector3(0, 0.2, 0.13))
	a._part(r.torso, a._box(Vector3(0.46, 0.07, 0.04)), leather, Vector3(0, 0.3, 0.19), Vector3(0, 0, -0.75))
	a._part(r.torso, a._cyl(0.25, 0.25, 0.07, 14), leather, Vector3(0, 0.08, 0), Vector3.ZERO, Vector3(1, 1, 0.8))
	a._part(r.torso, a._cyl(0.24, 0.34, 0.3, 12), green, Vector3(0, -0.06, 0), Vector3.ZERO, Vector3(1, 1, 0.8))
	Kit.cape(a, r.back, green2, 0.5, 0.85)
	var q: Node3D = a._pivot(r.torso, Vector3(0.14, 0.4, -0.27))
	q.rotation.z = -0.4
	a._part(q, a._cyl(0.1, 0.08, 0.5, 10), leather, Vector3.ZERO)
	for i in 5:
		var o := Vector3(sin(i * 1.3) * 0.05, 0.33 + 0.03 * (i % 2), cos(i * 1.3) * 0.05)
		a._part(q, a._cyl(0.012, 0.012, 0.2, 5), dark, o)
		a._part(q, a._prism(Vector3(0.07, 0.1, 0.02)), feather, o + Vector3(0, 0.1, 0), Vector3(0, i * 1.1, 0))
	var bow: Node3D = _off(a, r, weapon, Vector3(0, 0, 0.04), Vector3(0, PI, 0.7), Vector3(0, 0, -0.1))
	if weapon <= 0:
		bow.rotation.x = 1.2
	var pts := [Vector3(0, -0.62, -0.2), Vector3(0, -0.36, 0.02), Vector3(0, 0, 0.1), Vector3(0, 0.36, 0.02), Vector3(0, 0.62, -0.2)]
	for i in 4:
		a._part(bow, a._capsule(0.032, pts[i].distance_to(pts[i + 1]) + 0.05), leather, (pts[i] + pts[i + 1]) * 0.5, Vector3(atan2(pts[i + 1].z - pts[i].z, pts[i + 1].y - pts[i].y), 0, 0))
	a._part(bow, a._cyl(0.008, 0.008, 1.24, 4), a._mat(Color(0.9, 0.9, 0.85)), Vector3(0, 0, -0.2))

## PALADIN : plates blanches et or, heaume ailé, auréole, pavois au soleil, marteau de lumière.
static func _paladin(a, weapon := 0, shield := 0) -> void:
	a._style = "hammer"
	var white: Material = a._mat(Color(0.88, 0.86, 0.8), 0.4, 0.45, true, "metal")
	var gold: Material = a._mat(Color(1.0, 0.78, 0.3), 0.3, 0.6, false, "metal")
	gold.emission_enabled = true
	gold.emission = Color(0.5, 0.34, 0.08)
	gold.emission_energy_multiplier = 0.35
	var dark: Material = a._mat(Color(0.42, 0.36, 0.3), 0.6, 0.3, true, "metal")
	var light: Material = a._emissive(Color(1.0, 0.9, 0.5), 2.4)
	var r := Kit.man(a, {"w": 1.25, "h": 1.03, "skin": white, "top": white, "leg": dark, "boot": white, "glove": white, "arm": dark})
	a._height = 1.65
	a._part(r.torso, a._box(Vector3(0.26, 0.66, 0.05)), a._mat(Color(0.75, 0.12, 0.14), 0.85, 0.0, false, "cloth"), Vector3(0, 0.02, 0.23))
	a._part(r.torso, a._box(Vector3(0.05, 0.3, 0.02)), gold, Vector3(0, 0.1, 0.265))
	a._part(r.torso, a._box(Vector3(0.18, 0.05, 0.02)), gold, Vector3(0, 0.15, 0.265))
	for k in [-1.0, 1.0]:
		a._part(r.torso, a._sphere(0.21), white, Vector3(0.43 * k, 0.53, 0), Vector3.ZERO, Vector3(1.1, 0.75, 1.1))
		a._part(r.torso, a._torus_flat(0.17, 0.22), gold, Vector3(0.43 * k, 0.48, 0), Vector3.ZERO, Vector3(1.1, 0.5, 1.1))
	a._part(a._head, a._cyl(0.2, 0.21, 0.36, 14), white, Vector3(0, 0.03, 0))
	a._part(a._head, a._cyl(0.06, 0.2, 0.16, 14), white, Vector3(0, 0.28, 0))
	a._part(a._head, a._box(Vector3(0.05, 0.36, 0.06)), gold, Vector3(0, 0.06, 0.19))
	a._part(a._head, a._box(Vector3(0.3, 0.05, 0.06)), gold, Vector3(0, 0.12, 0.18))
	a._eye_mat = light
	for sx in [-0.085, 0.085]:
		a._part(a._head, a._box(Vector3(0.08, 0.03, 0.03)), light, Vector3(sx, 0.07, 0.2))
	for k in [-1.0, 1.0]:
		for i in 3:
			a._part(a._head, a._box(Vector3(0.04, 0.34 - 0.07 * i, 0.12)), gold, Vector3((0.23 + 0.02 * i) * k, 0.24 - 0.06 * i, -0.06 - 0.1 * i), Vector3(-0.5, 0, -0.25 * k))
	var hp: Node3D = a._pivot(a._head, Vector3(0, 0.1, -0.24))
	a._part(hp, a._torus_flat(0.3, 0.335), light, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	Kit.cape(a, r.back, a._mat(Color(0.8, 0.76, 0.66), 0.9, 0.0, false, "cloth"), 0.55, 0.8)
	a._part(r.hand_r, a._cyl(0.035, 0.04, 0.95, 8), dark, Vector3(0, 0, 0.26), Vector3(PI / 2, 0, 0))
	a._part(r.hand_r, a._box(Vector3(0.5, 0.26, 0.26)), white, Vector3(0, 0, 0.75))
	for k in [-1.0, 1.0]:
		a._part(r.hand_r, a._box(Vector3(0.05, 0.3, 0.3)), gold, Vector3(0.24 * k, 0, 0.75))
	a._part(r.hand_r, a._box(Vector3(0.2, 0.28, 0.1)), light, Vector3(0, 0, 0.75))
	if shield > 0:                    # un vrai bouclier remplace le pavois de cérémonie
		return
	var sh: Node3D = _off(a, r, weapon, Vector3(-0.1, 0.06, 0.1), Vector3(0, PI, 0))
	a._part(sh, a._box(Vector3(0.5, 0.75, 0.06)), white, Vector3.ZERO)
	a._part(sh, a._prism(Vector3(0.5, 0.22, 0.06)), white, Vector3(0, -0.48, 0), Vector3(0, 0, PI))
	a._part(sh, a._cyl(0.14, 0.14, 0.05, 18), gold, Vector3(0, 0.05, 0.04), Vector3(PI / 2, 0, 0))
	for i in 8:
		var an := TAU * i / 8.0
		a._part(sh, a._box(Vector3(0.035, 0.12, 0.03)), gold, Vector3(sin(an) * 0.21, 0.05 + cos(an) * 0.21, 0.04), Vector3(0, 0, -an))

## ARME TROUVÉE, tenue en main gauche (1 tromblon, 2 sceptre laser, 3 boomerang, 4 perceur) ; elle
## pointe vers +Z. L'arme de classe reste dans la main droite pour la mêlée.
static func _found_weapon(a, w: int) -> void:
	if a._hand_l == null:
		return
	var n: Node3D = a._pivot(a._hand_l, Vector3.ZERO)
	if w == 3:
		n.scale = Vector3.ONE * 0.65
	a._offhand = n
	a._wpn = w
	var fwd := Vector3(PI / 2, 0, 0)          # cylindre couché vers l'avant
	var wood: Material = a._mat(Color(0.4, 0.24, 0.13), 0.8, 0.0, false, "wood")
	var iron: Material = a._mat(Color(0.48, 0.5, 0.55), 0.35, 0.7, false, "metal")
	var brass: Material = a._mat(Color(0.86, 0.62, 0.26), 0.35, 0.65, false, "metal")
	var dark: Material = a._mat(Color(0.2, 0.18, 0.24), 0.5, 0.4, false, "metal")
	match w:
		7:   # ARC DU NÉANT : branches d'os noir barbelées, corde et cœur de vide
			var voi: Material = a._emissive(Color(0.7, 0.35, 1.0), 2.4)
			var pts := [Vector3(0, -0.78, -0.34), Vector3(0, -0.5, 0.02), Vector3(0, -0.14, 0.1), Vector3(0, 0.14, 0.1), Vector3(0, 0.5, 0.02), Vector3(0, 0.78, -0.34)]
			n.rotation.x = PI / 2          # l'arc reste vertical quand le bras se tend
			for i in 5:
				Kit.bone_between(a, n, pts[i], pts[i + 1], 0.05 if i != 2 else 0.065, dark)
			for k in [-1.0, 1.0]:
				a._part(n, a._cyl(0.0, 0.05, 0.3, 5), dark, Vector3(0, 0.52 * k, 0.14), Vector3(PI / 2, 0, 0))
				a._part(n, a._cyl(0.0, 0.04, 0.22, 5), voi, Vector3(0, 0.8 * k, -0.4), Vector3(0.9 * k if k > 0.0 else PI + 0.9 * -k, 0, 0))
				Kit.bone_between(a, n, Vector3(0, 0.78 * k, -0.34), Vector3(0, 0, -0.34), 0.012, voi)
			a._part(n, a._sphere(0.085), voi, Vector3(0, 0, 0.17))
			a._part(n, a._torus_flat(0.13, 0.15), voi, Vector3(0, 0, 0.17), Vector3(0, 0, PI / 2))
		8:   # SCEPTRE STELLAIRE : hampe de nuit, étoile d'or à huit branches, planètes en orbite
			var star: Material = a._emissive(Color(1.0, 0.88, 0.45), 2.6)
			var night: Material = a._mat(Color(0.16, 0.17, 0.36), 0.5, 0.4, false, "metal")
			a._part(n, a._cyl(0.034, 0.045, 1.0, 8), night, Vector3(0, 0, 0.14), fwd)
			a._part(n, a._sphere(0.07), brass, Vector3(0, 0, -0.38))
			for z in [0.02, 0.5]:
				a._part(n, a._cyl(0.058, 0.058, 0.06, 10), brass, Vector3(0, 0, z), fwd)
			a._part(n, a._sphere(0.1), star, Vector3(0, 0, 0.8))
			for k in 8:
				var an := TAU * k / 8.0
				a._part(n, a._cyl(0.0, 0.045, 0.28 if k % 2 == 0 else 0.17, 4), star, Vector3(sin(an), cos(an), 0) * (0.2 if k % 2 == 0 else 0.15) + Vector3(0, 0, 0.8), Vector3(0, 0, -an))
			var orb: Node3D = a._pivot(n, Vector3(0, 0, 0.8))
			orb.rotation.x = PI / 2 - 0.4
			orb.set_meta("fast", true)
			a._part(orb, a._torus_flat(0.34, 0.352), brass, Vector3.ZERO)
			for k in 3:
				a._part(orb, a._sphere(0.045), a._emissive([Color(0.5, 0.8, 1.0), Color(1.0, 0.5, 0.4), Color(0.6, 1.0, 0.7)][k], 2.0), Vector3(sin(TAU * k / 3.0), 0, cos(TAU * k / 3.0)) * 0.345)
			a._orbits.append(orb)
		1:   # TROMBLON : crosse galbée, canon cerclé de laiton, gueule évasée encore rouge
			a._part(n, a._box(Vector3(0.09, 0.2, 0.13)), wood, Vector3(0, -0.13, -0.3), Vector3(0.5, 0, 0))
			a._part(n, a._box(Vector3(0.08, 0.1, 0.3)), wood, Vector3(0, -0.02, -0.12), Vector3(0.25, 0, 0))
			a._part(n, a._box(Vector3(0.09, 0.07, 0.36)), wood, Vector3(0, 0.0, 0.14))
			a._part(n, a._cyl(0.055, 0.065, 0.62, 12), iron, Vector3(0, 0.06, 0.28), fwd)
			a._part(n, a._cyl(0.17, 0.06, 0.24, 16), brass, Vector3(0, 0.06, 0.66), fwd)
			for z in [0.06, 0.3, 0.5]:
				a._part(n, a._cyl(0.075, 0.075, 0.035, 12), brass, Vector3(0, 0.06, z), fwd)
			a._part(n, a._box(Vector3(0.03, 0.11, 0.05)), dark, Vector3(0.03, 0.14, -0.04), Vector3(-0.5, 0, 0))
			a._part(n, a._cyl(0.14, 0.06, 0.02, 14), a._emissive(Color(1.0, 0.4, 0.1), 1.8), Vector3(0, 0.06, 0.765), fwd)
		2:   # SCEPTRE LASER : hampe sombre, griffes dorées autour d'un cristal rouge, anneaux flottants
			a._part(n, a._cyl(0.032, 0.04, 0.85, 8), dark, Vector3(0, 0, 0.12), fwd)
			a._part(n, a._sphere(0.06), brass, Vector3(0, 0, -0.32))
			for z in [0.0, 0.42]:
				a._part(n, a._cyl(0.05, 0.05, 0.05, 10), brass, Vector3(0, 0, z), fwd)
			for k in 4:
				var an := TAU * k / 4.0
				var d := Vector3(sin(an), cos(an), 0)
				Kit.bone_between(a, n, d * 0.04 + Vector3(0, 0, 0.5), d * 0.13 + Vector3(0, 0, 0.62), 0.028, brass)
				Kit.bone_between(a, n, d * 0.13 + Vector3(0, 0, 0.62), d * 0.06 + Vector3(0, 0, 0.82), 0.024, brass)
			var gem: Material = a._emissive(Color(1.0, 0.2, 0.32), 2.8)
			a._part(n, a._cyl(0.0, 0.085, 0.2, 6), gem, Vector3(0, 0, 0.78), fwd)
			a._part(n, a._cyl(0.085, 0.0, 0.13, 6), gem, Vector3(0, 0, 0.615), fwd)
			a._part(n, a._torus_flat(0.17, 0.195), a._emissive(Color(1.0, 0.35, 0.45), 1.6), Vector3(0, 0, 0.68), fwd)
		3:   # BOOMERANG : deux pales de bois galbées, tranchant d'acier, rune au coude
			for k in [-1.0, 1.0]:
				a._part(n, a._box(Vector3(0.15, 0.05, 0.34)), wood, Vector3(0.13 * k, 0, 0.22), Vector3(0, 0.6 * k, 0))
				a._part(n, a._box(Vector3(0.11, 0.045, 0.26)), wood, Vector3(0.32 * k, 0, 0.42), Vector3(0, 0.9 * k, 0))
				a._part(n, a._prism(Vector3(0.12, 0.2, 0.05)), iron, Vector3(0.48 * k, 0, 0.53), Vector3(PI / 2, 1.05 * k, 0))
				a._part(n, a._box(Vector3(0.025, 0.06, 0.42)), iron, Vector3(0.17 * k, 0, 0.35), Vector3(0, 0.75 * k, 0))
			a._part(n, a._cyl(0.06, 0.06, 0.07, 10), brass, Vector3(0, 0, 0.1))
			a._part(n, a._sphere(0.035), a._emissive(Color(1.0, 0.8, 0.4), 2.0), Vector3(0, 0.04, 0.1))
		_:   # PERCEUR : harpon de guerre, pointe torsadée d'énergie, ailerons
			a._part(n, a._cyl(0.03, 0.036, 1.1, 8), wood, Vector3(0, 0, 0.1), fwd)
			a._part(n, a._cyl(0.05, 0.05, 0.22, 10), dark, Vector3(0, 0, 0.0), fwd)
			a._part(n, a._cyl(0.06, 0.045, 0.16, 10), iron, Vector3(0, 0, 0.64), fwd)
			for k in 3:
				var an := TAU * k / 3.0
				var d := Vector3(sin(an), cos(an), 0)
				Kit.bone_between(a, n, d * 0.05 + Vector3(0, 0, 0.66), d * 0.15 + Vector3(0, 0, 0.54), 0.026, iron)
				a._part(n, a._box(Vector3(0.015, 0.12, 0.2)), iron, d * 0.06 + Vector3(0, 0, -0.42), Vector3(0, 0, -an))
			var tip: Material = a._emissive(Color(0.35, 1.0, 0.8), 2.2)
			a._part(n, a._cyl(0.0, 0.075, 0.42, 4), tip, Vector3(0, 0, 0.92), fwd)
			a._part(n, a._torus_flat(0.075, 0.095), tip, Vector3(0, 0, 0.74), fwd)


## ARMES DE MÊLÉE NG+ (5 Faucheuse d'âmes, 6 Marteau du Séisme, 9 Lame de la Malédiction) : elles
## REMPLACENT l'arme de classe dans la main droite et imposent leur propre enchaînement de coups.
static func _great_weapon(a, w: int) -> void:
	var h: Node3D = a._weapon
	if h == null:
		return
	for c in h.get_children():
		h.remove_child(c)
		c.free()
	a._wpn = w
	var fwd := Vector3(PI / 2, 0, 0)
	var dark: Material = a._mat(Color(0.16, 0.13, 0.18), 0.5, 0.4, false, "metal")
	var steel: Material = a._mat(Color(0.72, 0.78, 0.84), 0.2, 0.8, false, "metal")
	match w:
		5:
			a._style = "reaper"
			var soul: Material = a._emissive(Color(0.45, 1.0, 0.75), 2.2)
			var bone: Material = a._mat(Color(0.82, 0.78, 0.66), 0.8, 0.0, false, "wood")
			a._part(h, a._cyl(0.034, 0.042, 1.75, 8), dark, Vector3(0, 0, 0.3), fwd)
			a._part(h, a._cyl(0.0, 0.05, 0.22, 6), bone, Vector3(0, 0, -0.66), Vector3(-PI / 2, 0, 0))
			Kit.skull(a, h, 0.12, bone, soul, Vector3(0, 0.02, 1.1))
			# lame courbe : segments qui s'affinent, fil luisant au creux
			var prev := Vector3(0, 0, 1.16)
			for i in 6:
				var f := (i + 1) / 6.0
				var nx := Vector3(-1.02 * f, 0, 1.16 + 0.2 * sin(f * PI * 0.75) - 0.42 * f * f)
				var d := nx - prev
				var wd := 0.24 * (1.0 - 0.82 * f)
				a._part(h, a._box(Vector3(d.length() + 0.04, 0.035, wd + 0.03)), steel, (prev + nx) * 0.5, Vector3(0, atan2(-d.z, d.x), 0))
				a._part(h, a._box(Vector3(d.length() + 0.04, 0.02, 0.03)), soul, (prev + nx) * 0.5 - Vector3(0, 0, wd * 0.5 + 0.02), Vector3(0, atan2(-d.z, d.x), 0))
				prev = nx
		6:
			a._style = "quake"
			var rock: Material = a._mat(Color(0.46, 0.4, 0.34), 0.95, 0.0, false, "stone")
			var lava: Material = a._emissive(Color(1.0, 0.55, 0.15), 2.4)
			var brass: Material = a._mat(Color(0.86, 0.62, 0.26), 0.35, 0.65, false, "metal")
			a._part(h, a._cyl(0.045, 0.055, 1.25, 8), dark, Vector3(0, 0, 0.3), fwd)
			a._part(h, a._sphere(0.09), brass, Vector3(0, 0, -0.34))
			a._part(h, a._box(Vector3(0.82, 0.42, 0.42)), rock, Vector3(0, 0, 0.98))
			for k in [-1.0, 1.0]:
				a._part(h, a._box(Vector3(0.1, 0.5, 0.5)), brass, Vector3(0.36 * k, 0, 0.98))
				a._part(h, a._box(Vector3(0.06, 0.32, 0.32)), rock, Vector3(0.45 * k, 0, 0.98))
				a._part(h, a._box(Vector3(0.46, 0.035, 0.02)), lava, Vector3(0, 0.1 * k, 1.2), Vector3(0, 0, 0.5 * k))
				a._part(h, a._box(Vector3(0.02, 0.1, 0.3)), lava, Vector3(0.485 * k, 0, 0.98))
			a._part(h, a._box(Vector3(0.5, 0.02, 0.04)), lava, Vector3(0, 0.215, 0.98), Vector3(0, 0.5, 0))
		_:
			a._style = "cursed"
			var curse: Material = a._emissive(Color(1.0, 0.15, 0.3), 2.4)
			var black: Material = a._mat(Color(0.1, 0.06, 0.09), 0.35, 0.7, false, "metal")
			a._part(h, a._cyl(0.032, 0.032, 0.34, 8), dark, Vector3(0, 0, -0.06), fwd)
			a._part(h, a._sphere(0.06), curse, Vector3(0, 0, -0.26))
			for k in [-1.0, 1.0]:                  # garde en ailes de chauve-souris
				Kit.bone_between(a, h, Vector3(0, 0, 0.12), Vector3(0.26 * k, 0, 0.2), 0.04, black)
				a._part(h, a._cyl(0.0, 0.05, 0.26, 5), black, Vector3(0.28 * k, 0, 0.1), Vector3(-PI / 2, 0, 0.0))
			for i in 4:                            # lame flamboyante, ondulée
				a._part(h, a._box(Vector3(0.17 - 0.02 * i, 0.04, 0.34)), black, Vector3(0.03 * (1 if i % 2 == 0 else -1), 0, 0.32 + 0.28 * i), Vector3(0, 0.2 * (1 if i % 2 == 0 else -1), 0))
			a._part(h, a._prism(Vector3(0.13, 0.32, 0.04)), black, Vector3(0, 0, 1.44), fwd)
			a._part(h, a._box(Vector3(0.035, 0.055, 1.1)), curse, Vector3(0, 0, 0.74))
			a._part(h, a._sphere(0.06), curse, Vector3(0, 0.0, 0.14))

## BOUCLIER équipé, sanglé à l'avant-bras gauche. NextActor l'amène devant le corps pendant la garde.
## Repère du bouclier : face tournée vers +Z.
static func _shield(a, id: int) -> void:
	if a._elbows.is_empty() or not ARS.SHIELDS.has(id):
		return
	var n: Node3D = a._pivot(a._elbows[0], Vector3.ZERO)
	a._shield = n
	a._shield_id = id
	n.transform = a.SHIELD_CARRY
	var col: Color = ARS.SHIELDS[id].col
	var main: Material = a._mat(col, 0.5, 0.35, false, "metal")
	var steel: Material = a._mat(Color(0.68, 0.72, 0.8), 0.3, 0.7, false, "metal")
	var gold: Material = a._mat(Color(0.95, 0.74, 0.3), 0.3, 0.6, false, "metal")
	var flat := Vector3(PI / 2, 0, 0)
	match id:
		1:   # écu du garde : forme de blason, croix et umbo d'or
			a._part(n, a._box(Vector3(0.56, 0.5, 0.06)), main, Vector3(0, 0.1, 0))
			a._part(n, a._prism(Vector3(0.56, 0.36, 0.06)), main, Vector3(0, -0.33, 0), Vector3(0, 0, PI))
			a._part(n, a._box(Vector3(0.62, 0.06, 0.09)), steel, Vector3(0, 0.36, 0))
			for k in [-1.0, 1.0]:
				a._part(n, a._box(Vector3(0.05, 0.52, 0.09)), steel, Vector3(0.28 * k, 0.1, 0))
				a._part(n, a._box(Vector3(0.05, 0.46, 0.09)), steel, Vector3(0.14 * k, -0.34, 0), Vector3(0, 0, -0.66 * k))
			a._part(n, a._box(Vector3(0.07, 0.72, 0.04)), gold, Vector3(0, -0.02, 0.04))
			a._part(n, a._box(Vector3(0.46, 0.07, 0.04)), gold, Vector3(0, 0.12, 0.04))
			a._part(n, a._sphere(0.1), steel, Vector3(0, 0.12, 0.05), Vector3.ZERO, Vector3(1, 1, 0.6))
		2:   # fer noir : rondache lourde, rivets et pointe
			a._part(n, a._cyl(0.42, 0.42, 0.07, 20), main, Vector3.ZERO, flat)
			a._part(n, a._torus_flat(0.37, 0.45), steel, Vector3(0, 0, 0.02), flat)
			for i in 8:
				a._part(n, a._sphere(0.035), steel, Vector3(sin(TAU * i / 8.0), cos(TAU * i / 8.0), 0) * 0.31 + Vector3(0, 0, 0.04))
			a._part(n, a._cyl(0.0, 0.11, 0.26, 8), steel, Vector3(0, 0, 0.15), flat)
		3:   # égide sacrée : ovale d'or, soleil lumineux
			a._part(n, a._cyl(0.36, 0.36, 0.06, 24), main, Vector3.ZERO, flat, Vector3(1, 1, 1.3))
			a._part(n, a._torus_flat(0.32, 0.39), gold, Vector3(0, 0, 0.02), flat, Vector3(1, 1, 1.3))
			a._part(n, a._sphere(0.11), a._emissive(Color(1.0, 0.9, 0.5), 2.0), Vector3(0, 0, 0.05), Vector3.ZERO, Vector3(1, 1, 0.5))
			for i in 10:
				var an := TAU * i / 10.0
				a._part(n, a._box(Vector3(0.03, 0.14, 0.03)), gold, Vector3(sin(an) * 0.2, cos(an) * 0.24, 0.04), Vector3(0, 0, -an))
		4:   # pavois : mur rectangulaire bombé, algues de bronze, gemme
			for k in [-1.0, 0.0, 1.0]:
				a._part(n, a._box(Vector3(0.28, 1.15, 0.08)), main, Vector3(0.24 * k, -0.04, -0.05 * absf(k)), Vector3(0, 0.35 * k, 0))
			for y in [0.5, 0.0, -0.58]:
				a._part(n, a._box(Vector3(0.74, 0.07, 0.1)), gold, Vector3(0, y, 0.02))
			a._part(n, a._sphere(0.12), a._emissive(Color(0.3, 1.0, 0.8), 1.8), Vector3(0, 0.25, 0.06), Vector3.ZERO, Vector3(1, 1.4, 0.5))
		5:   # miroir du Néant : disque poli cerné d'éclats flottants
			a._part(n, a._cyl(0.36, 0.36, 0.05, 28), a._mat(Color(0.75, 0.7, 0.95), 0.05, 1.0, false, "metal"), Vector3.ZERO, flat)
			a._part(n, a._torus_flat(0.34, 0.4), a._emissive(Color(0.65, 0.4, 1.0), 1.8), Vector3(0, 0, 0.02), flat)
			for i in 6:
				var an := TAU * i / 6.0
				a._part(n, a._prism(Vector3(0.12, 0.24, 0.05)), main, Vector3(sin(an), cos(an), 0) * 0.5, Vector3(0, 0, -an))
			a._part(n, a._torus_flat(0.14, 0.17), a._emissive(Color(0.85, 0.7, 1.0), 1.6), Vector3(0, 0, 0.04), flat)
		_:   # rempart maudit : écu hérissé, œil écarlate
			var curse: Material = a._emissive(Color(1.0, 0.15, 0.25), 2.2)
			var black: Material = a._mat(Color(0.12, 0.07, 0.1), 0.4, 0.6, false, "metal")
			a._part(n, a._box(Vector3(0.62, 0.56, 0.08)), main, Vector3(0, 0.1, 0))
			a._part(n, a._prism(Vector3(0.62, 0.5, 0.08)), main, Vector3(0, -0.43, 0), Vector3(0, 0, PI))
			for k in [-1.0, 1.0]:
				a._part(n, a._box(Vector3(0.08, 0.6, 0.12)), black, Vector3(0.31 * k, 0.1, 0))
				for i in 3:
					a._part(n, a._cyl(0.0, 0.06, 0.28, 5), black, Vector3(0.4 * k, 0.34 - 0.3 * i, 0), Vector3(0, 0, -1.2 * k))
				a._part(n, a._cyl(0.0, 0.08, 0.36, 5), black, Vector3(0.24 * k, 0.52, 0), Vector3(0, 0, -0.3 * k))
			a._part(n, a._sphere(0.14), curse, Vector3(0, 0.08, 0.05), Vector3.ZERO, Vector3(1.3, 0.7, 0.5))
			a._part(n, a._box(Vector3(0.04, 0.2, 0.06)), black, Vector3(0, 0.08, 0.09))
