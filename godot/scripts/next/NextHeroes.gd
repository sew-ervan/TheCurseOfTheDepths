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

## Visage humain : yeux (globe, iris, sourcil), nez, oreilles, bouche, mâchoire. Les deux points blancs
## lumineux d'avant effaçaient toute expression ; seuls l'assassin et les heaumes gardent des yeux ardents.
static func _face(a, skin: Material, iris := Color(0.25, 0.4, 0.6), brow: Material = null, beard: Material = null) -> void:
	var h: Node3D = a._head
	a._part(h, a._sphere(0.185), skin, Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(0.94, 1.05, 1.0))
	a._part(h, a._sphere(0.125), skin, Vector3(0, -0.09, 0.05), Vector3.ZERO, Vector3(1.05, 0.85, 1.0))
	a._part(h, a._cyl(0.02, 0.042, 0.1, 8), skin, Vector3(0, -0.012, 0.188), Vector3(-0.3, 0, 0))
	a._part(h, a._sphere(0.036), skin, Vector3(0, -0.055, 0.2))
	var white: Material = a._mat(Color(0.93, 0.92, 0.88), 0.35)
	var eye: Material = a._mat(iris, 0.25)
	var dark: Material = a._mat(Color(0.12, 0.05, 0.05), 0.8)
	for k in [-1.0, 1.0]:
		a._part(h, a._sphere(0.04), skin, Vector3(0.18 * k, 0.0, -0.01), Vector3.ZERO, Vector3(0.5, 1.2, 0.9))
		a._part(h, a._sphere(0.04), white, Vector3(0.072 * k, 0.032, 0.153), Vector3.ZERO, Vector3(1.15, 0.85, 0.6))
		a._part(h, a._sphere(0.022), eye, Vector3(0.07 * k, 0.03, 0.172), Vector3.ZERO, Vector3(0.95, 1.1, 0.6))
		if brow != null:
			a._part(h, a._capsule(0.017, 0.095), brow, Vector3(0.074 * k, 0.085, 0.165), Vector3(0, 0, PI / 2 + 0.22 * k))
	a._part(h, a._box(Vector3(0.075, 0.012, 0.02)), dark, Vector3(0, -0.108, 0.17))
	if beard != null:
		a._part(h, a._sphere(0.14), beard, Vector3(0, -0.14, 0.055), Vector3.ZERO, Vector3(1.15, 0.8, 0.95))
		for i in 5:                                     # mèches qui s'affinent
			var x := 0.055 * (i - 2)
			Kit.bone_between(a, h, Vector3(x, -0.17, 0.14 - absf(x) * 0.4), Vector3(x * 0.7, -0.36 + absf(x) * 0.9, 0.19), 0.055, beard)
		for k in [-1.0, 1.0]:
			Kit.bone_between(a, h, Vector3(0.01 * k, -0.08, 0.205), Vector3(0.13 * k, -0.15, 0.15), 0.034, beard)

## Capuche : bourrelet ouvert vers l'avant et le haut (la caméra voit le visage), coiffe, pointe, pèlerine.
static func _hood(a, r: Dictionary, cloth: Material, lining: Material) -> void:
	a._part(a._head, a._sphere(0.235), cloth, Vector3(0, 0.045, -0.07), Vector3.ZERO, Vector3(1.0, 1.05, 0.95))
	a._part(a._head, a._torus_flat(0.155, 0.235), cloth, Vector3(0, 0.025, 0.065), Vector3(PI / 2 - 0.3, 0, 0), Vector3(1.0, 1.5, 1.16))
	a._part(a._head, a._torus_flat(0.15, 0.172), lining, Vector3(0, 0.03, 0.112), Vector3(PI / 2 - 0.3, 0, 0), Vector3(1.0, 1.0, 1.16))
	Kit.bone_between(a, a._head, Vector3(0, 0.2, -0.08), Vector3(0, 0.36, -0.3), 0.13, cloth)
	a._part(r.torso, a._cyl(0.2, 0.34, 0.15, 14), cloth, Vector3(0, 0.47, 0), Vector3.ZERO, Vector3(1.0, 1, 0.82))

## Étoile à cinq branches brodée ou forgée, face vers l'azimut `yaw`.
static func _star(a, p: Node3D, m: Material, at: Vector3, r: float, yaw: float, pitch: float) -> void:
	var o := []
	var q := []
	for i in 10:
		var an := PI * i / 5.0
		var d := Vector2(sin(an), cos(an)) * (r if i % 2 == 0 else r * 0.45)
		o.append(d)
		q.append(d * 0.3)
	a._part(p, Kit.forged(o, q, 0.012), m, at, Vector3(pitch, yaw, 0))

## Lame biseautée, garde à quillons renflés, fusée cerclée, pommeau.
static func _blade(a, p: Node3D, steel: Material, grip: Material, guard: Material, length: float, width: float) -> void:
	var fwd := Vector3(PI / 2, 0, 0)
	a._part(p, a._cyl(0.026, 0.03, 0.22, 10), grip, Vector3(0, 0, -0.04), fwd)
	for z in [-0.1, -0.04, 0.02]:
		a._part(p, a._cyl(0.034, 0.034, 0.016, 10), grip, Vector3(0, 0, z), fwd)
	a._part(p, a._sphere(0.047), guard, Vector3(0, 0, -0.18))
	for k in [-1.0, 1.0]:
		Kit.bone_between(a, p, Vector3(0, 0, 0.08), Vector3(width * 1.9 * k, 0, 0.115), 0.032, guard)
		a._part(p, a._sphere(0.032), guard, Vector3(width * 1.95 * k, 0, 0.117))
	a._part(p, a._sphere(0.045), guard, Vector3(0, 0, 0.085), Vector3.ZERO, Vector3(1.1, 0.8, 0.8))
	a._part(p, Kit.blade_mesh(length + width, width * 0.62, 0.022), steel, Vector3(0, 0, 0.1), fwd)

## Épaulière à trois lames qui se recouvrent, liseré et rivets.
static func _pauldron(a, t: Node3D, k: float, at: Vector3, r: float, plate: Material, trim: Material) -> void:
	var c := Vector3(at.x * k, at.y, at.z)
	a._part(t, a._sphere(r), plate, c, Vector3(0, 0, -0.25 * k), Vector3(1.1, 0.8, 1.12))
	for i in 2:
		var o := c + Vector3((0.035 + 0.02 * i) * k, -0.075 - 0.055 * i, 0)
		a._part(t, a._cyl(r * 0.98, r * (1.08 - 0.06 * i), 0.07, 16), plate, o, Vector3(0, 0, -0.2 * k), Vector3(1.0, 1, 1.06))
	a._part(t, a._torus_flat(r * 0.96, r * 1.12), trim, c + Vector3(0.015 * k, -0.035, 0), Vector3(0, 0, -0.22 * k), Vector3(1.03, 0.7, 1.08))
	for i in 3:
		var an := 0.9 * (i - 1)
		a._part(t, a._sphere(0.017), trim, c + Vector3(sin(an) * r * 0.95 + 0.04 * k, -0.085, cos(an) * r * 1.12))

## Ceinture : boucle et bourses.
static func _belt(a, t: Node3D, y: float, r: float, strap: Material, buckle: Material, bags := true) -> void:
	a._part(t, a._cyl(r, r, 0.075, 18), strap, Vector3(0, y, 0), Vector3.ZERO, Vector3(1, 1, 0.82))
	a._part(t, a._box(Vector3(0.1, 0.09, 0.03)), buckle, Vector3(0, y, r * 0.82 + 0.005))
	if bags:
		for k in [-1.0, 1.0]:
			a._part(t, a._sphere(0.062), strap, Vector3(r * 0.86 * k, y - 0.06, r * 0.5), Vector3.ZERO, Vector3(0.95, 1.1, 0.75))
			a._part(t, a._sphere(0.016), buckle, Vector3(r * 0.9 * k, y - 0.04, r * 0.5 + 0.05))

## GUERRIER : harnois bleu acier, heaume à fente et cimier rouge, tabard, épée longue.
static func _warrior(a, weapon := 0) -> void:
	a._style = "sword"
	var steel: Material = a._mat(Color(0.62, 0.68, 0.8), 0.42, 0.75, true, "metal")
	var blue: Material = a._mat(Color(0.14, 0.27, 0.62), 0.85, 0.0, true, "cloth")
	var dark: Material = a._mat(Color(0.2, 0.22, 0.28), 0.55, 0.6, false, "metal")
	var gold: Material = a._mat(Color(0.9, 0.66, 0.24), 0.38, 0.75, false, "metal")
	var red: Material = a._mat(Color(0.75, 0.1, 0.12), 0.85, 0.0, false, "cloth")
	var leather: Material = a._mat(Color(0.3, 0.18, 0.11), 0.75, 0.0, false, "skin")
	var slit: Material = a._mat(Color(0.03, 0.03, 0.05), 0.9)
	var r := Kit.man(a, {"w": 1.15, "skin": dark, "top": steel, "leg": dark, "boot": steel, "glove": steel, "arm": dark, "cop": steel, "cuff": gold})
	# plastron à arête, gorgerin, braconnière
	a._part(r.torso, a._sphere(0.22), steel, Vector3(0, 0.36, 0.07), Vector3.ZERO, Vector3(1.25, 0.95, 0.75))
	a._part(r.torso, a._cyl(0.13, 0.19, 0.1, 16), steel, Vector3(0, 0.55, 0.0))
	a._part(r.torso, a._torus_flat(0.125, 0.15), gold, Vector3(0, 0.6, 0))
	for k in [-1.0, 1.0]:
		for i in 2:
			a._part(r.torso, a._box(Vector3(0.17, 0.13, 0.035)), steel, Vector3((0.19 + 0.02 * i) * k, -0.02 - 0.09 * i, 0.13 - 0.01 * i), Vector3(-0.2, 0.55 * k, 0.1 * k))
		_pauldron(a, r.torso, k, Vector3(0.37, 0.5, 0), 0.165, steel, gold)
	# tabard : pan galonné frappé d'une croix, en tombé
	a._part(r.torso, a._box(Vector3(0.25, 0.3, 0.035)), blue, Vector3(0, 0.02, 0.215), Vector3(0.04, 0, 0))
	a._part(r.torso, a._box(Vector3(0.29, 0.26, 0.035)), blue, Vector3(0, -0.2, 0.225), Vector3(-0.1, 0, 0))
	a._part(r.torso, a._box(Vector3(0.3, 0.03, 0.045)), gold, Vector3(0, -0.315, 0.24), Vector3(-0.1, 0, 0))
	a._part(r.torso, a._box(Vector3(0.045, 0.17, 0.02)), gold, Vector3(0, -0.12, 0.247), Vector3(-0.08, 0, 0))
	a._part(r.torso, a._box(Vector3(0.13, 0.04, 0.02)), gold, Vector3(0, -0.095, 0.247), Vector3(-0.08, 0, 0))
	a._part(r.torso, a._box(Vector3(0.3, 0.4, 0.04)), blue, Vector3(0, -0.12, -0.19), Vector3(0.08, 0, 0))
	_belt(a, r.torso, 0.1, 0.25, leather, gold)
	# heaume : timbre, visière percée d'ouïes, bandeau doré, fente sombre
	a._part(a._head, a._cyl(0.185, 0.2, 0.3, 18), steel, Vector3(0, -0.01, 0))
	a._part(a._head, a._sphere(0.195), steel, Vector3(0, 0.14, 0), Vector3.ZERO, Vector3(1, 0.85, 1.05))
	a._part(a._head, a._sphere(0.15), steel, Vector3(0, -0.07, 0.09), Vector3.ZERO, Vector3(0.95, 0.8, 0.9))
	a._part(a._head, a._box(Vector3(0.31, 0.052, 0.12)), slit, Vector3(0, 0.072, 0.145))
	a._part(a._head, a._cyl(0.207, 0.207, 0.034, 20), gold, Vector3(0, 0.122, 0.005), Vector3.ZERO, Vector3(1, 1, 1.03))
	a._part(a._head, a._box(Vector3(0.03, 0.2, 0.03)), gold, Vector3(0, -0.05, 0.22))
	for k in [-1.0, 1.0]:
		for i in 3:
			a._part(a._head, a._box(Vector3(0.045, 0.014, 0.03)), slit, Vector3(0.075 * k, -0.03 - 0.035 * i, 0.205 - 0.006 * i), Vector3(0, 0.5 * k, 0))
		a._part(a._head, a._cyl(0.035, 0.035, 0.03, 10), gold, Vector3(0.2 * k, 0.08, 0), Vector3(0, 0, PI / 2))
	a._eye_mat = a._emissive(Color(0.6, 0.85, 1.0), 1.6)
	for k in [-1.0, 1.0]:
		a._part(a._head, a._sphere(0.02), a._eye_mat, Vector3(0.075 * k, 0.072, 0.2), Vector3.ZERO, Vector3(1.5, 0.7, 0.6))
	for i in 9:                                           # cimier : plumet de crins, du front à la nuque
		var an := -0.35 + 0.28 * i
		var o := Vector3(0, 0.13 + 0.17 * cos(an), -0.19 * sin(an))
		Kit.bone_between(a, a._head, o, o + Vector3(0, cos(an - 0.15), -sin(an + 0.5)) * (0.2 - 0.009 * absf(i - 3)), 0.05, red)
	Kit.cape(a, r.back, a._mat(Color(0.12, 0.22, 0.5), 0.9, 0.0, false, "cloth"), 0.5, 0.75)
	_blade(a, r.hand_r, a._mat(Color(0.86, 0.9, 1.0), 0.28, 0.85, false, "metal"), leather, gold, 0.85, 0.085)

## ASSASSIN : silhouette basse et fine, capuche, masque, longue écharpe violette, deux dagues.
static func _assassin(a, weapon := 0) -> void:
	a._style = "dagger"
	var night: Material = a._mat(Color(0.23, 0.2, 0.33), 0.9, 0.0, true, "cloth")
	var dark: Material = a._mat(Color(0.12, 0.11, 0.16), 0.75, 0.0, true, "skin")
	var violet := a._mat(Color(0.55, 0.16, 0.7), 0.85, 0.0, false, "cloth") as StandardMaterial3D
	var skin: Material = a._mat(Color(0.74, 0.58, 0.48), 0.8, 0.0, true)
	var steel: Material = a._mat(Color(0.75, 0.82, 0.88), 0.28, 0.85, false, "metal")
	var r := Kit.man(a, {"w": 0.86, "skin": dark, "top": night, "leg": dark, "boot": dark, "glove": dark, "arm": night, "cuff": violet})
	a._hunch = 0.28
	# visage dans l'ombre : seul le haut dépasse du masque, regard violet
	a._part(a._head, a._sphere(0.175), skin, Vector3(0, 0.02, 0.005), Vector3.ZERO, Vector3(0.95, 1.0, 1.0))
	a._part(a._head, a._sphere(0.172), dark, Vector3(0, -0.06, 0.025), Vector3.ZERO, Vector3(1.0, 0.75, 1.02))
	a._part(a._head, a._cyl(0.02, 0.045, 0.1, 8), dark, Vector3(0, -0.025, 0.185), Vector3(-0.3, 0, 0))
	a._part(a._head, a._box(Vector3(0.29, 0.06, 0.05)), dark, Vector3(0, 0.1, 0.135), Vector3(-0.3, 0, 0))
	a._eye_mat = a._emissive(Color(0.85, 0.3, 1.0), 2.5)
	for k in [-1.0, 1.0]:
		a._part(a._head, a._sphere(0.027), a._eye_mat, Vector3(0.068 * k, 0.043, 0.164), Vector3(0, 0, 0.35 * k), Vector3(1.5, 0.6, 0.5))
	_hood(a, r, night, violet)
	# écharpe enroulée, deux pans dans le dos
	a._part(r.torso, a._torus_flat(0.11, 0.23), violet, Vector3(0, 0.56, 0.01), Vector3(0.12, 0, 0.06), Vector3(1, 0.85, 0.95))
	a._part(r.torso, a._torus_flat(0.13, 0.22), violet, Vector3(0.01, 0.5, 0.02), Vector3(-0.1, 0, -0.1), Vector3(1.05, 0.85, 0.95))
	for sx in [-0.14, 0.14]:
		var tail: Node3D = a._pivot(r.back, Vector3(sx, 0.02, 0))
		Kit.cape(a, tail, violet, 0.15, 0.85)
	# harnais : baudriers croisés, couteaux de jet, basques de la tunique, sangles de bras
	for k in [-1.0, 1.0]:
		a._part(r.torso, a._box(Vector3(0.5, 0.055, 0.03)), dark, Vector3(0, 0.29, 0.185), Vector3(0, 0, 0.62 * k))
		for i in 2:
			a._part(r.torso, Kit.blade_mesh(0.13, 0.022, 0.012), steel, Vector3((0.08 + 0.07 * i) * k, 0.22 + 0.055 * i, 0.215), Vector3(0, 0, PI + 0.5 * k))
		a._part(r.torso, a._box(Vector3(0.19, 0.28, 0.03)), night, Vector3(0.11 * k, -0.1, 0.14), Vector3(-0.16, 0.25 * k, 0.1 * k))
		a._part(r.torso, a._box(Vector3(0.19, 0.3, 0.03)), night, Vector3(0.11 * k, -0.11, -0.13), Vector3(0.16, -0.25 * k, 0.1 * k))
	a._part(r.torso, a._sphere(0.035), steel, Vector3(0, 0.29, 0.205), Vector3.ZERO, Vector3(1, 1, 0.5))
	_belt(a, r.torso, 0.07, 0.185, dark, steel)
	for i in 2:
		for q in 3:
			a._part(a._elbows[i], a._cyl(0.071 - 0.004 * q, 0.071 - 0.004 * q, 0.018, 12), violet if q == 1 else dark, Vector3(0, -0.06 - 0.045 * q, 0))
	for h in [r.hand_r, _off(a, r, weapon, Vector3.ZERO, Vector3(1.9, 0.5, 0), Vector3(-0.1, -0.2, 0.06))]:
		_blade(a, h, steel, dark, violet, 0.42, 0.065)

## MAGE : robe ample à étoiles, grand chapeau pointu plié, barbe blanche, bâton à orbe.
static func _mage(a) -> void:
	a._style = "staff"
	a._robe = true
	var robe: Material = a._mat(Color(0.18, 0.22, 0.68), 0.9, 0.0, true, "cloth")
	var robe2: Material = a._mat(Color(0.13, 0.13, 0.42), 0.9, 0.0, true, "cloth")
	var gold: Material = a._mat(Color(0.95, 0.72, 0.28), 0.4, 0.7, false, "metal")
	var skin: Material = a._mat(Color(0.92, 0.74, 0.62), 0.8, 0.0, true)
	var white: Material = a._mat(Color(0.9, 0.9, 0.94), 0.95, 0.0, false, "")
	var wood: Material = a._mat(Color(0.42, 0.28, 0.16), 0.9, 0.0, false, "wood")
	var leather: Material = a._mat(Color(0.38, 0.22, 0.13), 0.75, 0.0, false, "skin")
	var arc: Material = a._emissive(Color(0.45, 0.75, 1.0), 3.0)
	var r := Kit.man(a, {"w": 0.95, "skin": skin, "top": robe, "leg": robe2, "boot": leather, "glove": skin, "arm": robe})
	# robe : jupe plissée fendue sur une sous-robe, galons
	a._part(r.torso, a._cyl(0.22, 0.42, 0.58, 18), robe, Vector3(0, -0.22, -0.02))
	for i in 11:
		var an := TAU * (i + 0.5) / 11.0
		Kit.bone_between(a, r.torso, Vector3(sin(an) * 0.4, -0.5, cos(an) * 0.4 - 0.02), Vector3(sin(an) * 0.22, 0.02, cos(an) * 0.2 - 0.02), 0.06, robe)
	a._part(r.torso, a._torus_flat(0.4, 0.455), gold, Vector3(0, -0.52, -0.01), Vector3.ZERO, Vector3(1, 0.7, 1))
	for k in [-1.0, 1.0]:
		a._part(r.torso, a._box(Vector3(0.026, 0.58, 0.03)), gold, Vector3(0.085 * k, -0.22, 0.34), Vector3(-0.33, 0, 0.07 * k))
		a._part(r.torso, a._sphere(0.15), robe, Vector3(0.27 * k, 0.47, 0), Vector3.ZERO, Vector3(1.1, 0.75, 1.0))
	a._part(r.torso, a._box(Vector3(0.15, 0.58, 0.05)), robe2, Vector3(0, -0.22, 0.325), Vector3(-0.33, 0, 0))
	for i in 7:
		var ang := TAU * i / 7.0 + 0.45
		_star(a, r.torso, arc, Vector3(sin(ang) * 0.4, -0.33 - 0.07 * (i % 2), cos(ang) * 0.4 - 0.01), 0.05, ang, -0.33)
	a._part(r.torso, a._cyl(0.19, 0.31, 0.13, 16), robe2, Vector3(0, 0.47, 0), Vector3.ZERO, Vector3(1.05, 1, 0.85))      # collet
	a._part(r.torso, a._torus_flat(0.285, 0.315), gold, Vector3(0, 0.41, 0), Vector3.ZERO, Vector3(1.05, 0.7, 0.85))
	_belt(a, r.torso, 0.07, 0.225, leather, gold)
	a._part(r.torso, a._cyl(0.035, 0.035, 0.2, 12), white, Vector3(-0.2, -0.02, 0.17), Vector3(0, 0, 0.5))      # parchemin
	for i in 2:
		a._part(a._elbows[i], a._cyl(0.08, 0.165, 0.2, 16), robe, Vector3(0, -0.1, 0))
		a._part(a._elbows[i], a._torus_flat(0.135, 0.172), gold, Vector3(0, -0.2, 0), Vector3.ZERO, Vector3(1, 0.7, 1))
	_face(a, skin, Color(0.2, 0.5, 0.85), white, white)
	for i in 3:                                              # longue barbe, jusqu'à la ceinture
		Kit.bone_between(a, a._head, Vector3(0.05 * (i - 1), -0.24, 0.17), Vector3(0.025 * (i - 1), -0.52 + 0.05 * absf(i - 1), 0.25), 0.06, white)
	for k in [-1.0, 1.0]:
		a._part(a._head, a._sphere(0.09), white, Vector3(0.15 * k, -0.04, -0.06), Vector3.ZERO, Vector3(0.7, 1.4, 1.0))
	# chapeau : bord relevé devant, ruban, trois plis, étoile au front
	var hat: Node3D = a._pivot(a._head, Vector3(0, 0.135, -0.02))
	hat.rotation.x = -0.3
	hat.set_meta("detail", 0.75)
	a._part(hat, a._cyl(0.36, 0.4, 0.035, 24), robe, Vector3.ZERO)
	a._part(hat, a._torus_flat(0.36, 0.41), robe, Vector3(0, 0.012, 0), Vector3.ZERO, Vector3(1, 0.9, 1))
	a._part(hat, a._cyl(0.135, 0.225, 0.26, 16), robe, Vector3(0, 0.12, 0))
	a._part(hat, a._cyl(0.218, 0.232, 0.06, 18), gold, Vector3(0, 0.045, 0))
	a._part(hat, a._torus_flat(0.1, 0.16), robe, Vector3(0.005, 0.25, -0.005), Vector3(-0.15, 0, -0.1), Vector3(1, 1.2, 1))
	a._part(hat, a._cyl(0.06, 0.135, 0.22, 12), robe, Vector3(0.03, 0.35, -0.04), Vector3(-0.35, 0, -0.18))
	a._part(hat, a._cyl(0.0, 0.065, 0.24, 10), robe, Vector3(0.1, 0.48, -0.14), Vector3(-1.0, 0, -0.5))
	a._part(hat, a._sphere(0.035), gold, Vector3(0.155, 0.53, -0.235))
	_star(a, hat, arc, Vector3(0, 0.15, 0.215), 0.085, 0.0, -0.3)
	var st: Node3D = a._pivot(r.hand_r, Vector3.ZERO)
	st.rotation.x = 0.5
	var pts := [Vector3(0.01, -0.55, 0), Vector3(-0.015, -0.1, 0.01), Vector3(0.012, 0.35, -0.01), Vector3(0, 0.92, 0)]
	for i in 3:                                              # hampe noueuse, ligature de cuir
		a._part(st, a._sphere(0.045), wood, pts[i + 1])
		Kit.bone_between(a, st, pts[i + 1], pts[i], 0.042, wood)
	for i in 4:
		a._part(st, a._cyl(0.04, 0.04, 0.022, 10), leather, Vector3(0, -0.06 + 0.04 * i, 0.005))
	a._part(st, a._cyl(0.055, 0.045, 0.06, 12), gold, Vector3(0, 0.9, 0))
	for k in 4:                                              # griffes qui enserrent l'orbe
		var an := TAU * k / 4.0
		var d := Vector3(sin(an), 0, cos(an))
		Kit.bone_between(a, st, Vector3(0, 0.9, 0), d * 0.15 + Vector3(0, 1.08, 0), 0.034, wood)
		Kit.bone_between(a, st, d * 0.15 + Vector3(0, 1.06, 0), d * 0.1 + Vector3(0, 1.27, 0), 0.026, wood)
	var orb: MeshInstance3D = a._part(st, a._sphere(0.105), arc, Vector3(0, 1.13, 0))
	orb.set_meta("keep", true)
	a._part(st, a._sphere(0.18), a._halo_mat(Color(0.35, 0.6, 1.0)), Vector3(0, 1.13, 0))

## BERSERKER : colosse torse nu, manteau de fourrure, casque cornu, barbe rousse, grande hache.
static func _berserker(a) -> void:
	a._style = "axe"
	var skin: Material = a._mat(Color(0.84, 0.57, 0.43), 0.7, 0.0, true)
	var fur: Material = a._mat(Color(0.36, 0.24, 0.15), 1.0, 0.0, true, "cloth")
	var leather: Material = a._mat(Color(0.3, 0.17, 0.1), 0.75, 0.0, true, "skin")
	var iron: Material = a._mat(Color(0.5, 0.5, 0.54), 0.5, 0.8, false, "metal")
	var edge: Material = a._mat(Color(0.82, 0.85, 0.9), 0.3, 0.9, false, "metal")
	var horn: Material = a._mat(Color(0.86, 0.79, 0.62), 0.55, 0.0, false, "wood")
	var red: Material = a._mat(Color(0.72, 0.24, 0.07), 1.0, 0.0, false, "")       # crins francs : la sculpture en ferait un bloc
	var paint: Material = a._mat(Color(0.7, 0.07, 0.09), 0.9)
	var r := Kit.man(a, {"w": 1.3, "h": 1.05, "skin": skin, "top": skin, "leg": leather, "boot": leather, "glove": skin, "arm": skin, "cuff": fur})
	a._height = 1.7
	a._hunch = 0.12
	a._head.position += Vector3(0, 0.1, 0.05)       # cou de taureau : la barbe passe devant le torse
	a._part(r.torso, a._cyl(0.12, 0.17, 0.2), skin, Vector3(0, 0.62, 0.01))
	# musculature : pectoraux, abdominaux, trapèzes, deltoïdes, biceps
	for k in [-1.0, 1.0]:
		a._part(r.torso, a._sphere(0.16), skin, Vector3(0.135 * k, 0.42, 0.17), Vector3(0, 0, 0.2 * k), Vector3(1.05, 0.75, 0.72))
		a._part(r.torso, a._capsule(0.1, 0.34), skin, Vector3(0.17 * k, 0.56, -0.02), Vector3(0, 0, 1.15 * k))
		for i in 3:
			a._part(r.torso, a._sphere(0.066), skin, Vector3(0.062 * k, 0.3 - 0.085 * i, 0.2 - 0.008 * i), Vector3.ZERO, Vector3(1.0, 0.66, 0.75))
		a._part(r.torso, a._capsule(0.02, 0.3), paint, Vector3(0.155 * k, 0.42, 0.282), Vector3(0.1, 0, 0.45 * k))
		a._part(r.torso, a._capsule(0.018, 0.2), paint, Vector3(0.205 * k, 0.36, 0.258), Vector3(0.1, 0, 0.45 * k))
	for q in [a._arm_l, a._arm_r]:
		a._part(q, a._sphere(0.135), skin, Vector3(0, -0.02, 0), Vector3.ZERO, Vector3(1, 1.05, 1))
		a._part(q, a._sphere(0.105), skin, Vector3(0, -0.16, 0.035), Vector3.ZERO, Vector3(0.95, 1.2, 1))
	# peau de bête : touffes couchées en rangs sur les épaules et le dos
	a._part(r.torso, a._sphere(0.32), fur, Vector3(0, 0.54, -0.15), Vector3.ZERO, Vector3(1.35, 0.7, 0.7))
	for k in [-1.0, 1.0]:
		a._part(r.torso, a._sphere(0.2), fur, Vector3(0.42 * k, 0.58, -0.03), Vector3.ZERO, Vector3(1.1, 0.7, 1.1))
		for j in 3:
			for i in 6:
				var an := -0.3 + 0.6 * i
				var d := Vector3(sin(an) * k, 0, cos(an))
				var o := Vector3(0.4 * k, 0.68 - 0.075 * j, -0.03) + d * (0.09 + 0.055 * j)
				Kit.bone_between(a, r.torso, o, o + d * 0.1 + Vector3(0, -0.085, 0), 0.052, fur)
	for i in 9:
		var an := PI + 0.3 * (i - 4)
		var d := Vector3(sin(an), 0, cos(an))
		for j in 2:
			var o := Vector3(d.x * 0.3, 0.5 - 0.13 * j, -0.08 + d.z * 0.22)
			Kit.bone_between(a, r.torso, o, o + d * 0.1 + Vector3(0, -0.15, 0), 0.07, fur)
	# ceinturon, crâne-trophée, pagne de fourrure
	_belt(a, r.torso, 0.09, 0.29, leather, iron)
	var tro: Node3D = a._pivot(r.torso, Vector3(0, 0.08, 0.27))
	tro.set_meta("detail", 0.6)
	a._part(tro, a._sphere(0.07), horn, Vector3(0, 0.01, 0), Vector3.ZERO, Vector3(1, 0.9, 0.7))
	a._part(tro, a._box(Vector3(0.075, 0.05, 0.05)), horn, Vector3(0, -0.055, 0.005))
	for k in [-1.0, 1.0]:
		a._part(tro, a._sphere(0.021), paint, Vector3(0.028 * k, 0.005, 0.045))
	for i in 12:
		var an := TAU * i / 12.0
		var d := Vector3(sin(an), 0, cos(an) * 0.8)
		Kit.bone_between(a, r.torso, d * 0.25 + Vector3(0, 0.05, 0), d * 0.31 + Vector3(0, -0.2 - 0.05 * (i % 2), 0), 0.085, fur)
	_face(a, skin, Color(0.85, 0.55, 0.1), red, red)
	for k in [-1.0, 1.0]:                                     # peinture de guerre sur les pommettes
		for i in 2:
			a._part(a._head, a._capsule(0.014, 0.085), paint, Vector3(0.115 * k, -0.022 - 0.035 * i, 0.15 - 0.006 * i), Vector3(0, 0.6 * k, PI / 2 + 0.25 * k))
	a._part(a._head, a._sphere(0.19), red, Vector3(0, -0.05, -0.07), Vector3.ZERO, Vector3(1.12, 1.15, 0.9))
	for k in [-1.0, 1.0]:                                     # tresses cerclées de fer
		for i in 3:
			a._part(a._head, a._sphere(0.045 - 0.005 * i), red, Vector3((0.1 - 0.01 * i) * k, -0.3 - 0.06 * i, 0.15 + 0.02 * i))
		a._part(a._head, a._cyl(0.033, 0.033, 0.03, 10), iron, Vector3(0.078 * k, -0.45, 0.195))
	# casque : calotte, bandeau riveté, nasal, cornes annelées recourbées
	a._part(a._head, a._sphere(0.205), iron, Vector3(0, 0.12, -0.01), Vector3.ZERO, Vector3(1, 0.9, 1.04))
	a._part(a._head, a._cyl(0.212, 0.216, 0.055, 20), leather, Vector3(0, 0.125, -0.01), Vector3.ZERO, Vector3(1, 1, 1.04))
	a._part(a._head, a._box(Vector3(0.045, 0.15, 0.03)), iron, Vector3(0, 0.06, 0.208), Vector3(-0.1, 0, 0))
	a._part(a._head, a._box(Vector3(0.05, 0.035, 0.36)), iron, Vector3(0, 0.3, -0.01))
	for i in 8:
		var an := TAU * (i + 0.5) / 8.0
		a._part(a._head, a._sphere(0.018), edge, Vector3(sin(an) * 0.216, 0.127, cos(an) * 0.224 - 0.01))
	for k in [-1.0, 1.0]:
		var pts := [Vector3(0.17, 0.17, -0.01), Vector3(0.31, 0.19, 0.01), Vector3(0.4, 0.29, 0.05), Vector3(0.42, 0.42, 0.1), Vector3(0.37, 0.53, 0.15)]
		for i in 4:
			var p0 := Vector3(pts[i].x * k, pts[i].y, pts[i].z)
			var p1 := Vector3(pts[i + 1].x * k, pts[i + 1].y, pts[i + 1].z)
			var w: float = [0.075, 0.062, 0.05, 0.036][i]
			Kit.bone_between(a, a._head, p0, p1 + (p1 - p0) * 0.35, w, horn)
			a._part(a._head, a._sphere(w * 0.95), horn, p0)
		a._part(a._head, a._cyl(0.085, 0.085, 0.04, 12), iron, Vector3(0.195 * k, 0.172, -0.01), Vector3(0, 0, PI / 2))
	# grande hache double : fers en croissant biseautés, hampe ligaturée
	var ax: Node3D = r.hand_r
	var fwd := Vector3(PI / 2, 0, 0)
	a._part(ax, a._cyl(0.035, 0.04, 1.35, 10), a._mat(Color(0.4, 0.26, 0.15), 0.85, 0.0, false, "wood"), Vector3(0, 0, 0.3), fwd)
	for i in 6:
		a._part(ax, a._cyl(0.047, 0.047, 0.026, 10), leather, Vector3(0, 0, -0.14 + 0.055 * i), fwd)
	a._part(ax, a._sphere(0.06), iron, Vector3(0, 0, -0.38))
	a._part(ax, a._box(Vector3(0.15, 0.12, 0.24)), iron, Vector3(0, 0, 0.86))
	var o := [Vector2(0.04, -0.1), Vector2(0.17, -0.12), Vector2(0.33, -0.36), Vector2(0.44, -0.2), Vector2(0.48, 0), Vector2(0.44, 0.2), Vector2(0.33, 0.36), Vector2(0.17, 0.12), Vector2(0.04, 0.1)]
	var q := [Vector2(0.04, -0.07), Vector2(0.18, -0.08), Vector2(0.31, -0.26), Vector2(0.36, -0.15), Vector2(0.385, 0), Vector2(0.36, 0.15), Vector2(0.31, 0.26), Vector2(0.18, 0.08), Vector2(0.04, 0.07)]
	for k in [0.0, PI]:
		a._part(ax, Kit.forged(o, q, 0.03), edge, Vector3(0, 0, 0.86), Vector3(PI / 2, 0, k))
		a._part(ax, a._cyl(0.06, 0.06, 0.075, 12), iron, Vector3(0.2 * cos(k), 0, 0.86))
	a._part(ax, Kit.blade_mesh(0.24, 0.05, 0.03), edge, Vector3(0, 0, 0.97), fwd)

## RÔDEUR : cape à capuche verte, plume, carquois, arc long.
static func _ranger(a, weapon := 0) -> void:
	a._style = "bow"
	var green: Material = a._mat(Color(0.24, 0.47, 0.22), 0.9, 0.0, true, "cloth")
	var green2 := a._mat(Color(0.12, 0.3, 0.15), 0.95, 0.0, false, "cloth") as StandardMaterial3D
	var leather: Material = a._mat(Color(0.46, 0.29, 0.16), 0.75, 0.0, true, "skin")
	var dark: Material = a._mat(Color(0.27, 0.19, 0.13), 0.85, 0.0, true, "skin")
	var wood: Material = a._mat(Color(0.48, 0.3, 0.15), 0.7, 0.0, false, "wood")
	var skin: Material = a._mat(Color(0.9, 0.7, 0.56), 0.8, 0.0, true)
	var hair: Material = a._mat(Color(0.42, 0.22, 0.1), 0.9, 0.0, false, "")
	var brass: Material = a._mat(Color(0.8, 0.58, 0.26), 0.4, 0.7, false, "metal")
	var feather: Material = a._mat(Color(0.9, 0.3, 0.2), 0.9, 0.0, false, "cloth")
	var r := Kit.man(a, {"w": 0.95, "skin": skin, "top": green, "leg": dark, "boot": leather, "glove": leather, "arm": green, "cuff": dark})
	_face(a, skin, Color(0.2, 0.5, 0.2), hair)
	for i in 9:                                              # mèches balayées sur le front
		var x := 0.032 * (i - 4)
		Kit.bone_between(a, a._head, Vector3(x * 0.8 - 0.03, 0.205, 0.07), Vector3(x + 0.025, 0.115 - 0.022 * (i % 2) - 0.1 * absf(x), 0.178 - absf(x) * 0.35), 0.034, hair)
	_hood(a, r, green2, leather)
	a._part(a._head, Kit.feather_mesh(0.34, 0.05), a._mat(Color(0.55, 0.85, 0.4), 0.85, 0.0, false, "cloth"), Vector3(0.2, 0.1, -0.04), Vector3(-0.5, 0.5, -0.5))
	# pèlerine en feuilles, agrafe
	for i in 9:
		var an := TAU * i / 9.0
		a._part(r.torso, Kit.feather_mesh(0.2, 0.085, 0.02), green2, Vector3(sin(an) * 0.28, 0.45, cos(an) * 0.22), Vector3(PI - 0.45, an, 0))
	a._part(r.torso, a._sphere(0.036), brass, Vector3(0, 0.46, 0.235), Vector3.ZERO, Vector3(1.2, 1.2, 0.6))
	# jaque de cuir lacée, baudrier, jupe de tunique dentelée
	a._part(r.torso, a._cyl(0.235, 0.2, 0.24, 16), leather, Vector3(0, 0.24, 0), Vector3.ZERO, Vector3(1, 1, 0.76))
	for i in 3:
		a._part(r.torso, a._box(Vector3(0.1, 0.014, 0.014)), dark, Vector3(0, 0.18 + 0.06 * i, 0.178 + 0.006 * i), Vector3(0, 0, 0.4 if i % 2 == 0 else -0.4))
	a._part(r.torso, a._box(Vector3(0.5, 0.06, 0.035)), dark, Vector3(0, 0.3, 0.19), Vector3(0, 0, -0.75))
	a._part(r.torso, a._cyl(0.2, 0.28, 0.22, 16), green, Vector3(0, -0.03, 0), Vector3.ZERO, Vector3(1, 1, 0.82))
	for i in 10:
		var an := TAU * i / 10.0
		a._part(r.torso, Kit.feather_mesh(0.2, 0.1, 0.018), green, Vector3(sin(an) * 0.25, -0.08, cos(an) * 0.21), Vector3(PI - 0.2, an, 0))
	_belt(a, r.torso, 0.08, 0.225, dark, brass)
	for i in 2:                                              # brassards lacés
		for k in 3:
			a._part(a._elbows[i], a._cyl(0.077 - 0.005 * k, 0.077 - 0.005 * k, 0.015, 12), dark, Vector3(0, -0.07 - 0.04 * k, 0))
	Kit.cape(a, r.back, green2, 0.5, 0.85)
	var q: Node3D = a._pivot(r.torso, Vector3(0.14, 0.4, -0.27))
	q.rotation.z = -0.4
	a._part(q, a._cyl(0.095, 0.075, 0.5, 14), leather, Vector3.ZERO)
	for y in [-0.2, 0.02, 0.23]:
		a._part(q, a._cyl(0.1 if y > 0.0 else 0.09, 0.1 if y > 0.0 else 0.09, 0.03, 14), dark, Vector3(0, y, 0))
	for i in 6:
		var o := Vector3(sin(i * 1.05) * 0.055, 0.33 + 0.03 * (i % 2), cos(i * 1.05) * 0.055)
		a._part(q, a._cyl(0.011, 0.011, 0.22, 6), wood, o)
		for z in 2:
			a._part(q, Kit.feather_mesh(0.12, 0.034, 0.006), feather, o + Vector3(0, 0.02, 0), Vector3(0, i * 1.1 + z * PI / 2, 0))
	var bow: Node3D = _off(a, r, weapon, Vector3(0, 0, 0.04), Vector3(0, PI, 0.7), Vector3(0, 0, -0.1))
	if weapon <= 0:
		bow.rotation.x = 1.2
	var pts := [Vector3(0, 0, 0.1), Vector3(0, 0.2, 0.085), Vector3(0, 0.4, 0.0), Vector3(0, 0.56, -0.13), Vector3(0, 0.66, -0.2), Vector3(0, 0.74, -0.18)]
	for k in [-1.0, 1.0]:                                     # branches galbées, pointes recourbées, ligatures
		for i in 5:
			Kit.bone_between(a, bow, pts[i] * Vector3(1, k, 1), pts[i + 1] * Vector3(1, k, 1) * 1.02, 0.046 - 0.005 * i, wood)
		a._part(bow, a._cyl(0.043, 0.043, 0.05, 10), brass, Vector3(0, 0.12 * k, 0.095))
		a._part(bow, a._sphere(0.022), brass, Vector3(0, 0.66 * k, -0.2))
	a._part(bow, a._cyl(0.042, 0.042, 0.18, 10), dark, Vector3(0, 0, 0.1))
	a._part(bow, a._cyl(0.007, 0.007, 1.32, 4), a._mat(Color(0.9, 0.9, 0.85)), Vector3(0, 0, -0.2))

## PALADIN : plates blanches et or, heaume ailé, auréole, pavois au soleil, marteau de lumière.
static func _paladin(a, weapon := 0, shield := 0) -> void:
	a._style = "hammer"
	var white: Material = a._mat(Color(0.86, 0.84, 0.79), 0.48, 0.45, true, "metal")
	var gold: Material = a._mat(Color(1.0, 0.75, 0.28), 0.35, 0.75, false, "metal")
	gold.emission_enabled = true
	gold.emission = Color(0.5, 0.34, 0.08)
	gold.emission_energy_multiplier = 0.25
	var dark: Material = a._mat(Color(0.42, 0.36, 0.3), 0.6, 0.5, true, "metal")
	var red: Material = a._mat(Color(0.72, 0.11, 0.13), 0.85, 0.0, false, "cloth")
	var slit: Material = a._mat(Color(0.05, 0.04, 0.04), 0.9)
	var light: Material = a._emissive(Color(1.0, 0.9, 0.5), 2.4)
	var fwd := Vector3(PI / 2, 0, 0)
	var r := Kit.man(a, {"w": 1.25, "h": 1.03, "skin": dark, "top": white, "leg": dark, "boot": white, "glove": white, "arm": dark, "cop": white, "cuff": gold})
	a._height = 1.65
	a._part(r.torso, a._sphere(0.24), white, Vector3(0, 0.37, 0.07), Vector3.ZERO, Vector3(1.25, 0.95, 0.72))
	a._part(r.torso, a._cyl(0.14, 0.21, 0.11, 18), white, Vector3(0, 0.56, 0))
	a._part(r.torso, a._torus_flat(0.135, 0.165), gold, Vector3(0, 0.615, 0))
	# tabard rouge brodé
	a._part(r.torso, a._box(Vector3(0.24, 0.42, 0.035)), red, Vector3(0, 0.1, 0.245), Vector3(0.05, 0, 0))
	a._part(r.torso, a._box(Vector3(0.28, 0.3, 0.035)), red, Vector3(0, -0.22, 0.245), Vector3(-0.1, 0, 0))
	a._part(r.torso, a._box(Vector3(0.29, 0.03, 0.045)), gold, Vector3(0, -0.36, 0.26), Vector3(-0.1, 0, 0))
	a._part(r.torso, a._box(Vector3(0.045, 0.28, 0.022)), gold, Vector3(0, 0.12, 0.27), Vector3(0.05, 0, 0))
	a._part(r.torso, a._box(Vector3(0.17, 0.045, 0.022)), gold, Vector3(0, 0.18, 0.272), Vector3(0.05, 0, 0))
	for k in [-1.0, 1.0]:
		for i in 2:
			a._part(r.torso, a._box(Vector3(0.19, 0.14, 0.04)), white, Vector3((0.21 + 0.02 * i) * k, -0.02 - 0.1 * i, 0.14 - 0.01 * i), Vector3(-0.2, 0.55 * k, 0.1 * k))
		_pauldron(a, r.torso, k, Vector3(0.42, 0.53, 0), 0.2, white, gold)
	_belt(a, r.torso, 0.06, 0.275, dark, gold, false)
	# heaume : timbre à pointe, fente en T cernée d'or, ailes de pennes en éventail
	a._part(a._head, a._cyl(0.19, 0.205, 0.32, 18), white, Vector3(0, -0.01, 0))
	a._part(a._head, a._sphere(0.2), white, Vector3(0, 0.15, 0), Vector3.ZERO, Vector3(1, 0.95, 1.04))
	a._part(a._head, a._cyl(0.0, 0.07, 0.16, 12), gold, Vector3(0, 0.38, 0))
	a._part(a._head, a._box(Vector3(0.29, 0.055, 0.1)), slit, Vector3(0, 0.072, 0.152))
	a._part(a._head, a._box(Vector3(0.05, 0.2, 0.05)), slit, Vector3(0, -0.04, 0.192))
	a._part(a._head, a._cyl(0.212, 0.212, 0.036, 20), gold, Vector3(0, 0.124, 0.003), Vector3.ZERO, Vector3(1, 1, 1.03))
	for k in [-1.0, 1.0]:
		a._part(a._head, a._box(Vector3(0.022, 0.19, 0.03)), gold, Vector3(0.037 * k, -0.06, 0.207))
		a._part(a._head, a._box(Vector3(0.12, 0.022, 0.03)), gold, Vector3(0.1 * k, 0.034, 0.195), Vector3(0, 0.45 * k, 0))
		a._part(a._head, a._cyl(0.055, 0.055, 0.04, 14), gold, Vector3(0.2 * k, 0.1, -0.01), Vector3(0, 0, PI / 2))
		for i in 5:
			a._part(a._head, Kit.feather_mesh(0.4 - 0.05 * i, 0.048, 0.016), gold if i % 2 == 0 else white, Vector3((0.215 + 0.008 * i) * k, 0.1, -0.02), _swept(k, 0.35 + 0.32 * i))
	a._eye_mat = light
	for sx in [-0.078, 0.078]:
		a._part(a._head, a._sphere(0.022), light, Vector3(sx, 0.072, 0.2), Vector3.ZERO, Vector3(1.5, 0.75, 0.6))
	var hp: Node3D = a._pivot(a._head, Vector3(0, 0.1, -0.24))
	a._part(hp, a._torus_flat(0.315, 0.34), light, Vector3.ZERO, fwd)
	Kit.cape(a, r.back, a._mat(Color(0.8, 0.76, 0.66), 0.9, 0.0, false, "cloth"), 0.55, 0.8)
	# marteau : tête à pans, frettes dorées, faces de frappe, cœur de lumière
	var leather: Material = a._mat(Color(0.34, 0.2, 0.13), 0.75, 0.0, false, "skin")
	var flat8 := Vector3(PI / 8, 0, PI / 2)
	a._part(r.hand_r, a._cyl(0.035, 0.04, 0.95, 10), dark, Vector3(0, 0, 0.26), fwd)
	for i in 5:
		a._part(r.hand_r, a._cyl(0.048, 0.048, 0.026, 10), leather, Vector3(0, 0, -0.1 + 0.055 * i), fwd)
	a._part(r.hand_r, a._sphere(0.06), gold, Vector3(0, 0, -0.22))
	a._part(r.hand_r, a._cyl(0.15, 0.15, 0.4, 8), white, Vector3(0, 0, 0.75), flat8)
	for k in [-1.0, 1.0]:
		a._part(r.hand_r, a._cyl(0.175, 0.175, 0.045, 8), gold, Vector3(0.15 * k, 0, 0.75), flat8)
		a._part(r.hand_r, a._cyl(0.165, 0.165, 0.09, 8), white, Vector3(0.225 * k, 0, 0.75), flat8)
		a._part(r.hand_r, a._box(Vector3(0.14, 0.02, 0.09)), light, Vector3(0, 0.145 * k, 0.75))
	a._part(r.hand_r, a._cyl(0.0, 0.05, 0.14, 8), gold, Vector3(0, 0, 0.96), fwd)
	if shield > 0:                    # un vrai bouclier remplace le pavois de cérémonie
		return
	a._shield_arm = weapon <= 0       # sinon le pavois est dans le dos
	var sh: Node3D = _off(a, r, weapon, Vector3(-0.1, 0.06, 0.1), Vector3(0, PI, 0))
	# pavois en écu : champ bombé, orle doré, soleil aux rayons alternés
	var so := [Vector2(-0.25, 0.38), Vector2(0, 0.43), Vector2(0.25, 0.38), Vector2(0.26, 0.0), Vector2(0.19, -0.33), Vector2(0, -0.6), Vector2(-0.19, -0.33), Vector2(-0.26, 0.0)]
	a._part(sh, Kit.forged(so, so.map(func(p): return p * 0.9), 0.03), gold, Vector3.ZERO)
	a._part(sh, Kit.forged(so.map(func(p): return p * 0.88), so.map(func(p): return p * 0.5), 0.062), white, Vector3(0, 0, 0.005))
	a._part(sh, a._cyl(0.1, 0.12, 0.05, 20), gold, Vector3(0, 0.04, 0.07), fwd)
	a._part(sh, a._sphere(0.05), light, Vector3(0, 0.04, 0.085), Vector3.ZERO, Vector3(1, 1, 0.5))
	for i in 12:
		var an := TAU * i / 12.0
		a._part(sh, Kit.blade_mesh(0.13 if i % 2 == 0 else 0.08, 0.022, 0.014), gold, Vector3(sin(an) * 0.11, 0.04 + cos(an) * 0.11, 0.062), Vector3(0, 0, -an))

## Angles d'une penne plaquée sur le flanc du heaume (plat vers l'extérieur), couchée vers l'arrière.
static func _swept(k: float, back: float) -> Vector3:
	return (Basis(Vector3.BACK, -0.22 * k) * Basis(Vector3.RIGHT, -back) * Basis(Vector3.UP, PI / 2)).get_euler()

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
	a._shield_arm = true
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
