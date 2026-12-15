extends RefCounted
## LES SEPT BOSS du NEXT Mode : sept modèles 3D originaux et distincts (aucun modèle recoloré),
## chacun avec la matière et les éléments de SON biome. Animations : NextActor (style d'attaque,
## pose de garde, rugissement de phase, désespoir, agonie). Aura de phase : NextActor._set_phase.

const Kit := preload("res://scripts/next/NextKit.gd")
const Foes := preload("res://scripts/next/NextFoes.gd")

static func build(a, w: int) -> void:
	match w:
		1: _lich(a)
		2: _demon(a)
		3: _golem(a)
		4: _aetherax(a)
		5: _creator(a)
		6: _shadow(a)
		_: _goblin(a)
	a._aura_col = [Color(0.95, 0.75, 0.25), Color(0.4, 0.85, 1.0), Color(1.0, 0.4, 0.1), Color(0.45, 1.0, 0.6),
		Color(0.6, 0.45, 1.0), Color(1.0, 0.85, 0.4), Color(0.6, 0.2, 1.0)][clampi(w, 0, 6)]

## 1 — ROI GOBELIN (cavernes) : obèse, manteau de fourrure à crânes, couronne tordue, massue géante.
static func _goblin(a) -> void:
	a._style = "slam"
	a._height = 3.0
	var skin: Material = a._mat(Color(0.38, 0.6, 0.22), 0.7, 0.0, true)
	var belly: Material = a._mat(Color(0.62, 0.72, 0.36), 0.7, 0.0, true)
	var leather: Material = a._mat(Color(0.34, 0.2, 0.11), 0.9, 0.0, true, "wood")
	var fur: Material = a._mat(Color(0.3, 0.2, 0.15), 1.0, 0.0, false, "cloth")
	var red := a._mat(Color(0.62, 0.08, 0.1), 0.9, 0.0, false, "cloth") as StandardMaterial3D
	var gold := a._mat(Color(1.0, 0.76, 0.26), 0.3, 0.6, false, "metal") as StandardMaterial3D
	gold.emission_enabled = true
	gold.emission = Color(0.5, 0.33, 0.06)
	gold.emission_energy_multiplier = 0.4
	var iron: Material = a._mat(Color(0.46, 0.46, 0.52), 0.4, 0.7, false, "metal")
	var ivory: Material = a._mat(Color(0.93, 0.88, 0.74), 0.6, 0.0, false, "wood")
	a._eye_mat = a._emissive(Color(1.0, 0.8, 0.15), 3.0)
	var r := Kit.man(a, {"w": 1.75, "h": 1.65, "skin": skin, "top": leather, "leg": leather, "boot": leather, "glove": skin, "arm": skin})
	a._part(r.torso, a._sphere(0.66), belly, Vector3(0, 0.3, 0.14), Vector3.ZERO, Vector3(1.1, 0.95, 0.9))
	a._part(r.torso, a._sphere(0.62), leather, Vector3(0, 0.42, -0.08), Vector3.ZERO, Vector3(1.25, 0.95, 0.85))
	a._part(r.torso, a._torus_flat(0.58, 0.7), leather, Vector3(0, 0.02, 0.06), Vector3.ZERO, Vector3(1.05, 0.9, 0.95))
	a._part(r.torso, a._cyl(0.2, 0.2, 0.1, 12), gold, Vector3(0, 0.02, 0.72), Vector3(PI / 2, 0, 0))
	for k in [-1.0, 1.0]:
		var sk: Node3D = a._pivot(r.torso, Vector3(0.4 * k, 0.0, 0.6))
		Kit.skull(a, sk, 0.13, ivory, a._eye_mat)
		a._part(r.torso, a._sphere(0.36), fur, Vector3(0.66 * k, 0.86, -0.05), Vector3.ZERO, Vector3(1.15, 0.75, 1.1))
		for i in 4:
			a._part(r.torso, a._cyl(0.0, 0.09, 0.34, 6), fur, Vector3((0.55 + 0.13 * i) * k, 1.06 - 0.1 * i, 0.2 - 0.14 * i), Vector3(0.2, 0, -0.5 * k))
		var sh: Node3D = a._pivot(r.torso, Vector3(0.72 * k, 1.0, 0.18))
		Kit.skull(a, sh, 0.17, ivory, a._eye_mat)
	Kit.cape(a, r.back, red, 1.3, 1.5)
	a._head.position.y += 0.16
	a._part(a._head, a._sphere(0.42), skin, Vector3.ZERO, Vector3.ZERO, Vector3(1.12, 0.92, 1.0))
	a._part(a._head, a._sphere(0.3), skin, Vector3(0, -0.2, 0.14), Vector3.ZERO, Vector3(1.3, 0.75, 1.0))
	for k in [-1.0, 1.0]:
		a._part(a._head, a._cyl(0.0, 0.18, 0.8, 8), skin, Vector3(0.68 * k, 0.1, -0.06), Vector3(0, 0, -1.2 * k), Vector3(1, 1, 0.4))
		a._part(a._head, a._torus_flat(0.07, 0.1), gold, Vector3(0.72 * k, -0.06, 0), Vector3(PI / 2, 0, 0))
		a._part(a._head, a._sphere(0.085), a._eye_mat, Vector3(0.17 * k, 0.08, 0.36))
		a._part(a._head, a._box(Vector3(0.24, 0.07, 0.1)), skin, Vector3(0.17 * k, 0.19, 0.37), Vector3(0, 0, 0.35 * k))
		a._part(a._head, a._cyl(0.0, 0.06, 0.28, 6), ivory, Vector3(0.22 * k, -0.16, 0.38), Vector3(0.2, 0, -0.15 * k))
	a._part(a._head, a._sphere(0.14), skin, Vector3(0, -0.02, 0.44), Vector3.ZERO, Vector3(0.9, 0.8, 1.3))
	var crown: Node3D = a._pivot(a._head, Vector3(0, 0.36, 0))
	crown.rotation.z = 0.14
	a._part(crown, a._cyl(0.36, 0.32, 0.18, 16), gold, Vector3.ZERO)
	var gem: Material = a._emissive(Color(0.95, 0.1, 0.18), 2.0)
	for i in 7:
		var an := TAU * i / 7.0
		a._part(crown, a._cyl(0.0, 0.07, 0.32, 5), gold, Vector3(sin(an) * 0.33, 0.22, cos(an) * 0.33))
		a._part(crown, a._sphere(0.055), gem, Vector3(sin(an) * 0.36, 0.0, cos(an) * 0.36))
	var wp: Node3D = r.hand_r
	a._part(wp, a._cyl(0.14, 0.07, 1.3, 10), leather, Vector3(0, 0, 0.5), Vector3(PI / 2, 0, 0))
	a._part(wp, a._cyl(0.32, 0.22, 0.75, 10), leather, Vector3(0, 0, 1.3), Vector3(PI / 2, 0, 0))
	for z in [1.02, 1.35, 1.62]:
		a._part(wp, a._cyl(0.31, 0.31, 0.07, 12), iron, Vector3(0, 0, z), Vector3(PI / 2, 0, 0))
	for i in 12:
		var an := TAU * i / 6.0
		a._part(wp, a._cyl(0.0, 0.07, 0.26, 6), iron, Vector3(sin(an) * 0.38, cos(an) * 0.38, 1.18 if i < 6 else 1.5), Vector3(0, 0, -an))
	a._dome = a._make_dome(Color(1.0, 0.85, 0.35), 1.9, 1.5)

## 2 — ROI LICHE (cryptes gelées) : squelette royal flottant, robe de givre, couronne de stalactites,
## crânes en orbite, bâton de glace.
static func _lich(a) -> void:
	a._style = "staff"
	a._height = 3.3
	a._hover = true
	var robe: Material = a._mat(Color(0.18, 0.2, 0.38), 0.9, 0.0, true, "cloth")
	var robe2 := a._mat(Color(0.1, 0.1, 0.22), 0.95, 0.0, true, "cloth") as StandardMaterial3D
	var bone: Material = a._mat(Color(0.86, 0.87, 0.82), 0.6, 0.0, true, "wood")
	var iron: Material = a._mat(Color(0.25, 0.28, 0.36), 0.35, 0.75, false, "metal")
	var ice: Material = a._emissive(Color(0.5, 0.85, 1.0), 1.1)
	var frost: Material = a._emissive(Color(0.45, 0.9, 1.0), 3.0)
	a._eye_mat = a._emissive(Color(0.5, 0.95, 1.0), 4.0)
	var r := Kit.man(a, {"w": 0.95, "h": 1.75, "skin": bone, "chest": false, "legs": false})
	a._part(a._body, a._cyl(0.4, 0.95, 1.4, 18), robe, Vector3(0, 0.75, 0))
	for i in 11:
		var an := TAU * i / 11.0
		a._part(a._body, a._prism(Vector3(0.42, 0.7, 0.05)), robe2 if i % 2 == 0 else robe, Vector3(sin(an) * 0.88, -0.05, cos(an) * 0.88), Vector3(PI, an, 0))
	a._part(a._body, a._box(Vector3(0.36, 1.5, 0.06)), robe2, Vector3(0, 0.75, 0.68), Vector3(-0.38, 0, 0))
	for i in 12:                                     # plis lourds, galon et runes de givre
		var an := TAU * (i + 0.5) / 12.0
		Kit.bone_between(a, a._body, Vector3(sin(an) * 0.9, 0.1, cos(an) * 0.9), Vector3(sin(an) * 0.4, 1.42, cos(an) * 0.4), 0.14, robe)
	for k in [-1.0, 1.0]:
		a._part(a._body, a._box(Vector3(0.04, 1.5, 0.05)), iron, Vector3(0.19 * k, 0.75, 0.72), Vector3(-0.38, 0, 0))
	for i in 4:
		a._part(a._body, Kit.forged([Vector2(0, 0.1), Vector2(0.06, 0), Vector2(0, -0.1), Vector2(-0.06, 0)], [Vector2(0, 0.04), Vector2(0.02, 0), Vector2(0, -0.04), Vector2(-0.02, 0)], 0.03), frost, Vector3(0, 0.3 + 0.28 * i, 0.9 - 0.113 * i), Vector3(-0.38, 0, 0))
	Foes.ribs(a, r.torso, bone, 1.75)
	a._part(r.torso, a._sphere(0.2), frost, Vector3(0, 0.55, 0))
	a._part(r.torso, a._torus_flat(0.34, 0.46), iron, Vector3(0, 0.02, 0))
	for k in [-1.0, 1.0]:
		a._part(r.torso, a._sphere(0.3), iron, Vector3(0.56 * k, 0.88, 0), Vector3.ZERO, Vector3(1.2, 0.7, 1.1))
		for i in 3:                                  # lames cannelées, liseré de givre
			a._part(r.torso, a._cyl(0.3 + 0.03 * i, 0.35 + 0.03 * i, 0.11, 16), iron, Vector3((0.58 + 0.035 * i) * k, 0.82 - 0.09 * i, 0), Vector3(0, 0, -0.22 * k), Vector3(1.05, 1, 1))
		a._part(r.torso, a._torus_flat(0.36, 0.4), frost, Vector3(0.67 * k, 0.61, 0), Vector3(0, 0, -0.22 * k), Vector3(1.05, 0.5, 1))
		for i in 4:
			a._part(r.torso, a._cyl(0.0, 0.09, 0.4 + 0.14 * i, 5), ice, Vector3((0.44 + 0.13 * i) * k, 1.1 - 0.04 * i, 0.05 - 0.08 * i), Vector3(0, 0, (-0.25 - 0.25 * i) * k))
	Kit.cape(a, r.back, robe2, 1.15, 1.75)
	a._cloths[-1].position.z = -0.2
	a._cloths[-1].set_meta("lean", 0.36)
	a._head.position.y += 0.08
	Kit.skull(a, a._head, 0.33, bone, a._eye_mat)
	a._part(a._head, a._cyl(0.34, 0.33, 0.12, 16), iron, Vector3(0, 0.22, 0))
	for i in 9:
		var an := TAU * i / 9.0
		a._part(a._head, a._cyl(0.0, 0.065, 0.62 if i % 2 == 0 else 0.36, 5), ice, Vector3(sin(an) * 0.32, 0.5 if i % 2 == 0 else 0.4, cos(an) * 0.32), Vector3(cos(an) * 0.2, 0, -sin(an) * 0.2))
	for i in 2:
		a._part(a._elbows[i], a._cyl(0.14, 0.34, 0.45, 12), robe, Vector3(0, -0.1, 0))
	var st: Node3D = a._pivot(r.hand_r, Vector3.ZERO)
	st.rotation.x = 0.5
	a._part(st, a._cyl(0.05, 0.06, 3.0, 8), iron, Vector3(0, 0.3, 0))
	for i in 5:
		var an := TAU * i / 5.0
		a._part(st, a._cyl(0.0, 0.075, 0.6, 5), ice, Vector3(sin(an) * 0.2, 1.95, cos(an) * 0.2), Vector3(cos(an) * 0.45, 0, -sin(an) * 0.45))
	a._part(st, a._sphere(0.18), frost, Vector3(0, 1.9, 0))
	a._part(st, a._sphere(0.34), a._halo_mat(Color(0.4, 0.8, 1.0)), Vector3(0, 1.9, 0))
	var ring: Node3D = a._pivot(a, Vector3(0, 1.9, 0))
	for i in 4:
		var an := TAU * i / 4.0
		var sk: Node3D = a._pivot(ring, Vector3(sin(an) * 1.65, 0.25 * sin(an * 2.0), cos(an) * 1.65))
		sk.rotation.y = an
		Kit.skull(a, sk, 0.18, bone, a._eye_mat)
	a._orbits.append(ring)
	a._rune = a._rune_disc(1.45, Color(0.35, 0.75, 1.0))
	a._dome = a._make_dome(Color(0.5, 0.8, 1.0), 2.0, 1.8)

## 3 — REINE DÉMONIAQUE (enfers) : grandes ailes membraneuses, cornes de bélier, couronne de flammes,
## armure d'obsidienne, jupe de braises, trident.
static func _demon(a) -> void:
	a._style = "spear"
	a._height = 3.3
	var skin: Material = a._mat(Color(0.78, 0.18, 0.14), 0.5, 0.0, true)
	var obs: Material = a._mat(Color(0.1, 0.06, 0.08), 0.25, 0.4, true, "metal")
	var horn: Material = a._mat(Color(0.16, 0.12, 0.11), 0.5, 0.2, false, "wood")
	var gold: Material = a._mat(Color(1.0, 0.7, 0.25), 0.3, 0.6, false, "metal")
	var wingm := a._mat(Color(0.5, 0.06, 0.08), 0.75, 0.0, false, "cloth") as StandardMaterial3D
	wingm.emission_enabled = true
	wingm.emission = Color(0.4, 0.04, 0.02)
	wingm.emission_energy_multiplier = 0.5
	var fire: Material = a._emissive(Color(1.0, 0.5, 0.1), 3.4)
	var ember: Material = a._emissive(Color(1.0, 0.28, 0.04), 1.6)
	a._eye_mat = a._emissive(Color(1.0, 0.8, 0.2), 4.0)
	var r := Kit.man(a, {"w": 0.95, "h": 1.75, "skin": skin, "top": obs, "leg": obs, "boot": obs, "glove": obs, "arm": skin})
	for i in 9:
		var an := TAU * i / 9.0
		if absf(sin(an)) < 0.4 and cos(an) > 0.0:
			continue
		var pan: Node3D = a._pivot(a._body, Vector3(sin(an) * 0.3, 1.1, cos(an) * 0.26))
		pan.rotation.y = an
		a._part(pan, a._prism(Vector3(0.36, 1.2, 0.05)), obs, Vector3(0, -0.5, 0.16), Vector3(PI - 0.2, 0, 0))
		a._part(pan, a._prism(Vector3(0.2, 0.7, 0.06)), ember, Vector3(0, -0.62, 0.19), Vector3(PI - 0.2, 0, 0))
	for k in [-1.0, 1.0]:
		a._part(r.torso, a._sphere(0.2), obs, Vector3(0.16 * k, 0.72, 0.2), Vector3.ZERO, Vector3(1, 0.9, 0.8))
		a._part(r.torso, a._prism(Vector3(0.4, 0.5, 0.36)), obs, Vector3(0.6 * k, 0.92, 0), Vector3(0, 0, -0.6 * k))
		a._part(r.torso, a._cyl(0.0, 0.09, 0.45, 6), gold, Vector3(0.78 * k, 1.12, 0), Vector3(0, 0, -0.7 * k))
		var w: Node3D = a._pivot(r.torso, Vector3(0.2 * k, 0.75, -0.28))
		Kit.wing(a, w, wingm, horn, k, 2.1)
		a._wings.append(w)
	a._part(r.torso, a._prism(Vector3(0.22, 0.3, 0.06)), fire, Vector3(0, 0.6, 0.33), Vector3(0, 0, PI))
	for k in [-1.0, 1.0]:                            # cuirasse : liserés d'or, côtes, griffes aux gants
		Kit.bone_between(a, r.torso, Vector3(0.02 * k, 0.42, 0.34), Vector3(0.36 * k, 0.86, 0.22), 0.035, gold)
		for i in 3:
			Kit.bone_between(a, r.torso, Vector3(0.05 * k, 0.4 - 0.1 * i, 0.24 - 0.01 * i), Vector3(0.28 * k, 0.5 - 0.1 * i, 0.12), 0.045, obs)
	for e in a._elbows:
		a._part(e, a._cyl(0.17, 0.12, 0.1, 12), gold, Vector3(0, -0.12, 0))
		Kit.bone_between(a, e, Vector3(0, -0.05, -0.08), Vector3(0, 0.2, -0.3), 0.07, obs)
	a._part(r.torso, a._cyl(0.36, 0.38, 0.12, 14), gold, Vector3(0, 0.06, 0), Vector3.ZERO, Vector3(1, 1, 0.8))
	a._head.position.y += 0.06
	a._part(a._head, a._sphere(0.26), skin, Vector3.ZERO, Vector3.ZERO, Vector3(0.9, 1.1, 1.0))
	# visage : menton fin, pommettes, nez, arcades, lèvres sombres, oreilles effilées
	var lips: Material = a._mat(Color(0.2, 0.02, 0.05), 0.5, 0.0, false, "")
	a._part(a._head, a._sphere(0.13), skin, Vector3(0, -0.2, 0.09), Vector3.ZERO, Vector3(0.95, 0.9, 1.0))
	Kit.bone_between(a, a._head, Vector3(0, 0.06, 0.24), Vector3(0, -0.045, 0.3), 0.034, skin)
	a._part(a._head, a._capsule(0.02, 0.12), lips, Vector3(0, -0.13, 0.225), Vector3(0, 0, PI / 2))
	for k in [-1.0, 1.0]:
		a._part(a._head, a._sphere(0.07), skin, Vector3(0.14 * k, -0.04, 0.17), Vector3(0, 0, 0.4 * k), Vector3(1.2, 0.7, 0.8))
		a._part(a._head, a._capsule(0.026, 0.17), skin, Vector3(0.1 * k, 0.115, 0.215), Vector3(0, 0, PI / 2 + 0.42 * k))
		a._part(a._head, a._cyl(0.0, 0.06, 0.34, 6), skin, Vector3(0.33 * k, 0.07, -0.05), Vector3(0, 0, -1.0 * k), Vector3(1, 1, 0.4))
	var hair: Material = a._mat(Color(0.07, 0.03, 0.05), 0.7, 0.0, false, "cloth")
	a._part(a._head, a._sphere(0.28), hair, Vector3(0, 0.06, -0.09))
	a._part(a._head, a._cyl(0.2, 0.05, 1.0, 10), hair, Vector3(0, -0.36, -0.24), Vector3(0.15, 0, 0))
	for k in [-1.0, 1.0]:
		a._part(a._head, a._sphere(0.046), a._eye_mat, Vector3(0.1 * k, 0.045, 0.222), Vector3(0, 0, 0.35 * k), Vector3(1.3, 0.62, 0.6))
		for i in 3:                                  # longues mèches qui encadrent le visage
			Kit.bone_between(a, a._head, Vector3((0.2 + 0.02 * i) * k, 0.12 - 0.04 * i, 0.06 - 0.08 * i), Vector3((0.27 + 0.05 * i) * k, -0.55 - 0.1 * i, 0.12 - 0.12 * i), 0.075, hair)
		Kit.bone_between(a, a._head, Vector3(0.16 * k, 0.18, 0), Vector3(0.5 * k, 0.34, -0.14), 0.12, horn)
		Kit.bone_between(a, a._head, Vector3(0.48 * k, 0.33, -0.14), Vector3(0.62 * k, 0.72, -0.1), 0.085, horn)
		Kit.bone_between(a, a._head, Vector3(0.62 * k, 0.7, -0.1), Vector3(0.42 * k, 1.02, 0.1), 0.055, horn)
	a._part(a._head, a._cyl(0.27, 0.26, 0.09, 14), gold, Vector3(0, 0.2, -0.02))
	for i in 5:
		a._part(a._head, a._cyl(0.0, 0.06, 0.36 - 0.07 * absf(i - 2), 6), fire, Vector3(0.1 * (i - 2), 0.38, 0.18 - 0.05 * absf(i - 2)))
	var tail := Vector3(0, 1.1, -0.3)
	for i in 5:
		var nx := tail + Vector3(sin(i * 1.4) * 0.22, -0.28 + 0.1 * i, -0.34)
		Kit.bone_between(a, a._body, tail, nx, 0.12 - 0.015 * i, skin)
		tail = nx
	a._part(a._body, a._prism(Vector3(0.36, 0.4, 0.06)), obs, tail, Vector3(-PI / 2, 0, 0))
	var tr: Node3D = a._pivot(r.hand_r, Vector3.ZERO)
	a._part(tr, a._cyl(0.045, 0.045, 2.7, 8), horn, Vector3(0, 0, 0.5), Vector3(PI / 2, 0, 0))
	a._part(tr, a._box(Vector3(0.62, 0.08, 0.1)), gold, Vector3(0, 0, 1.8))
	for k in [-0.28, 0.0, 0.28]:
		a._part(tr, a._cyl(0.0, 0.075, 0.75 if k == 0.0 else 0.52, 4), fire, Vector3(k, 0, 2.2 if k == 0.0 else 2.08), Vector3(PI / 2, 0, 0))
	a._dome = a._make_dome(Color(1.0, 0.4, 0.25), 2.0, 1.7)

## 4 — ROI GOLEM (ruines moussues) : montagne de blocs, cœur et fissures de lave, cristaux, mousse,
## rochers en lévitation, poings démesurés.
static func _golem(a) -> void:
	a._style = "slam"
	a._height = 3.8
	a._heavy = true
	var stone: Material = a._mat(Color(0.5, 0.48, 0.42), 0.95, 0.0, true, "stone")
	var dark: Material = a._mat(Color(0.34, 0.33, 0.3), 0.95, 0.0, true, "stone")
	var moss: Material = a._mat(Color(0.26, 0.46, 0.16), 1.0, 0.0, false, "cloth")
	var crystal: Material = a._emissive(Color(0.35, 1.0, 0.65), 1.8)
	a._crack_mat = a._emissive(Color(1.0, 0.55, 0.15), 1.4)
	a._eye_mat = a._emissive(Color(1.0, 0.7, 0.2), 4.0)
	a._body = a._pivot(a, Vector3.ZERO)
	for k in [-1.0, 1.0]:
		var hip: Node3D = a._pivot(a._body, Vector3(0.58 * k, 1.1, 0))
		a._part(hip, a._box(Vector3(0.62, 0.6, 0.66)), dark, Vector3(0, -0.22, 0), Vector3(0, 0.2 * k, 0.05 * k))
		var knee: Node3D = a._pivot(hip, Vector3(0, -0.5, 0))
		a._part(knee, a._box(Vector3(0.72, 0.5, 0.75)), stone, Vector3(0, -0.2, 0.02), Vector3(0, -0.15 * k, 0))
		a._part(knee, a._box(Vector3(0.82, 0.22, 1.0)), dark, Vector3(0, -0.49, 0.1))
		a._part(knee, a._box(Vector3(0.5, 0.1, 0.5)), moss, Vector3(0.12 * k, -0.36, 0.3))
		a._legs.append(hip)
		a._knees.append(knee)
	var t: Node3D = a._pivot(a._body, Vector3(0, 1.3, 0))
	a._torso = t
	a._part(t, a._box(Vector3(1.2, 0.5, 0.9)), dark, Vector3(0, 0.0, 0))
	a._part(t, a._box(Vector3(1.75, 0.85, 1.1)), stone, Vector3(0, 0.6, 0), Vector3(0.06, 0, 0))
	a._part(t, a._box(Vector3(2.1, 0.6, 1.2)), stone, Vector3(0, 1.12, -0.06), Vector3(0.15, 0, 0.02))
	a._part(t, a._box(Vector3(1.6, 0.16, 1.1)), moss, Vector3(-0.1, 1.46, -0.12), Vector3(0.15, 0, 0.02))
	a._part(t, a._cyl(0.36, 0.36, 0.12, 8), dark, Vector3(0, 0.68, 0.56), Vector3(PI / 2, 0, 0))
	a._part(t, a._sphere(0.26), a._crack_mat, Vector3(0, 0.68, 0.56), Vector3.ZERO, Vector3(1, 1, 0.5))
	for c in [[-0.45, 0.9, 0.7], [0.5, 0.92, -0.6], [-0.5, 0.45, -0.5], [0.48, 0.42, 0.8], [0.0, 1.12, 1.57]]:
		a._part(t, a._box(Vector3(0.6, 0.06, 0.03)), a._crack_mat, Vector3(c[0], c[1], 0.6), Vector3(0, 0, c[2]))
	for k in [-1.0, 1.0]:
		for i in 4:
			a._part(t, a._cyl(0.0, 0.17, 0.6 + 0.25 * (i % 2), 5), crystal, Vector3((0.65 + 0.16 * i) * k, 1.66 - 0.06 * i, -0.3 + 0.1 * i), Vector3(-0.3, 0, -0.35 * k))
		var sh: Node3D = a._pivot(t, Vector3(1.2 * k, 1.1, 0))
		a._part(sh, a._box(Vector3(0.75, 0.7, 0.8)), stone, Vector3.ZERO, Vector3(0.2, 0.3 * k, 0.1))
		a._part(sh, a._box(Vector3(0.48, 0.6, 0.52)), dark, Vector3(0, -0.5, 0))
		var el: Node3D = a._pivot(sh, Vector3(0, -0.75, 0))
		a._part(el, a._box(Vector3(0.66, 0.75, 0.7)), stone, Vector3(0, -0.32, 0), Vector3(0, 0.2, 0))
		a._part(el, a._box(Vector3(0.86, 0.66, 0.86)), dark, Vector3(0, -0.92, 0.05), Vector3(0, -0.15, 0))
		a._part(el, a._box(Vector3(0.7, 0.06, 0.04)), a._crack_mat, Vector3(0, -0.6, 0.4), Vector3(0, 0, 0.4 * k))
		for i in 3:
			a._part(el, a._box(Vector3(0.22, 0.2, 0.2)), stone, Vector3(-0.28 + 0.28 * i, -1.1, 0.46))
		a._elbows.append(el)
		if k < 0.0:
			a._arm_l = sh
		else:
			a._arm_r = sh
	a._head = a._pivot(t, Vector3(0, 1.42, 0.45))
	a._part(a._head, a._box(Vector3(0.75, 0.52, 0.62)), dark, Vector3.ZERO)
	a._part(a._head, a._box(Vector3(0.85, 0.18, 0.7)), stone, Vector3(0, 0.22, 0.02))
	a._part(a._head, a._box(Vector3(0.6, 0.16, 0.5)), stone, Vector3(0, -0.28, 0.12))
	for k in [-1.0, 1.0]:
		a._part(a._head, a._box(Vector3(0.18, 0.08, 0.06)), a._eye_mat, Vector3(0.19 * k, 0.04, 0.32))
	for i in 7:
		a._part(a._head, a._cyl(0.0, 0.09, 0.34 + 0.2 * (1.0 - absf(i - 3) / 3.0), 5), crystal, Vector3(-0.36 + 0.12 * i, 0.46, 0), Vector3(0, 0, -0.1 * (i - 3)))
	var ring: Node3D = a._pivot(a, Vector3(0, 1.2, 0))
	for i in 5:
		var an := TAU * i / 5.0
		a._part(ring, a._box(Vector3.ONE * (0.2 + 0.07 * (i % 3))), stone, Vector3(sin(an) * 2.1, 0.5 * sin(an * 2.0), cos(an) * 2.1), Vector3(an, an * 2.0, 0))
	a._orbits.append(ring)
	a._dome = a._make_dome(Color(1.0, 0.75, 0.35), 2.5, 2.0)

## 5 — AETHERAX L'INFINI (abysse stellaire) : serpent-nébuleuse dressé, crête de cristaux, quatre
## bras d'étoiles, anneaux gyroscopiques.
static func _aetherax(a) -> void:
	a._style = "cast"
	a._height = 3.9
	a._hover = true
	var void_m := a._mat(Color(0.42, 0.3, 0.75), 0.6, 0.1, true) as StandardMaterial3D
	void_m.emission_enabled = true
	void_m.emission = Color(0.28, 0.14, 0.6)
	void_m.emission_energy_multiplier = 0.6
	var dark: Material = a._mat(Color(0.17, 0.12, 0.36), 0.5, 0.3, true, "metal")
	var star: Material = a._emissive(Color(0.9, 0.92, 1.0), 3.0)
	var orb: Material = a._emissive(Color(0.35, 0.8, 1.0), 3.2)
	var shard: Material = a._emissive(Color(0.65, 0.4, 1.0), 1.5)
	a._eye_mat = a._emissive(Color(0.55, 1.0, 1.0), 4.0)
	a._body = a._pivot(a, Vector3.ZERO)
	# Queue lovée au sol puis colonne cabrée.
	for i in 16:
		var an := i * 0.52
		var rr := 1.0 - 0.035 * i
		var c := Vector3(sin(an) * rr, 0.15 + 0.02 * i, cos(an) * rr)
		for j in 2:                                  # corps continu, sans effet de chapelet
			var an2 := (i + 0.5 * j) * 0.52
			var r2 := 1.0 - 0.035 * (i + 0.5 * j)
			a._part(a._body, a._sphere(0.15 + 0.015 * (i + 0.5 * j)), void_m, Vector3(sin(an2) * r2, 0.15 + 0.02 * (i + 0.5 * j), cos(an2) * r2))
		a._part(a._body, a._cyl(0.1 + 0.012 * i, 0.19 + 0.016 * i, 0.12, 10), dark, c + Vector3(0, 0.085 + 0.009 * i, 0), Vector3(-0.25, an, 0), Vector3(0.95, 1, 1.15))
		if i % 3 == 1:
			a._part(a._body, a._cyl(0.0, 0.06, 0.24, 4), shard, c + Vector3(0, 0.24 + 0.014 * i, 0), Vector3(0, an, 0.35))
	var t: Node3D = a._pivot(a._body, Vector3(0, 0.6, 0))
	a._torso = t
	for i in 9:
		var f := i / 8.0
		var p := Vector3(sin(f * PI * 1.6) * 0.2, f * 2.1, -0.25 + 0.35 * f)
		a._part(t, a._sphere(lerpf(0.5, 0.31, f)), void_m, p, Vector3.ZERO, Vector3(1.0, 0.85, 0.92))
		# plaque dorsale en tuile et écaille ventrale
		a._part(t, a._cyl(lerpf(0.42, 0.25, f), lerpf(0.56, 0.35, f), 0.17, 14), dark, p + Vector3(0, 0.04, -0.075), Vector3(-0.16, 0, 0), Vector3(1.0, 1, 0.9))
		a._part(t, a._sphere(lerpf(0.3, 0.19, f)), dark, p + Vector3(0, 0, lerpf(0.28, 0.17, f)), Vector3(0.3, 0, 0), Vector3(1.15, 0.5, 0.8))
		a._part(t, a._cyl(0.0, 0.11, 0.5 - 0.02 * i, 4), shard, p + Vector3(0, 0.1, -lerpf(0.5, 0.34, f)), Vector3(-1.1, 0, 0))
		if i > 1:
			a._part(t, a._capsule(0.022, lerpf(0.36, 0.22, f)), orb, p + Vector3(0, 0.075, lerpf(0.475, 0.3, f)), Vector3(0, 0, PI / 2))
	a._head = a._pivot(t, Vector3(-0.2, 2.4, 0.2))
	a._part(a._head, a._sphere(0.36), void_m, Vector3.ZERO, Vector3.ZERO, Vector3(0.95, 0.8, 1.25))
	a._part(a._head, a._cyl(0.08, 0.28, 0.5, 8), void_m, Vector3(0, -0.06, 0.42), Vector3(PI / 2, 0, 0))
	# gueule de dragon : mufle, mâchoire entrouverte, crocs, arcades, collerette
	a._part(a._head, a._sphere(0.15), void_m, Vector3(0, -0.03, 0.6), Vector3.ZERO, Vector3(1.15, 0.7, 1.0))
	a._part(a._head, a._capsule(0.085, 0.6), void_m, Vector3(0, -0.26, 0.34), Vector3(PI / 2 + 0.3, 0, 0), Vector3(1.5, 1, 0.8))
	a._part(a._head, a._box(Vector3(0.24, 0.07, 0.36)), orb, Vector3(0, -0.165, 0.4), Vector3(0.15, 0, 0))
	for k in [-1.0, 1.0]:
		a._part(a._head, a._sphere(0.028), dark, Vector3(0.07 * k, 0.04, 0.7))
		for i in 4:
			a._part(a._head, a._cyl(0.028, 0.0, 0.12 + 0.03 * (i % 2), 5), star, Vector3(0.13 * k, -0.17, 0.62 - 0.11 * i))
		Kit.bone_between(a, a._head, Vector3(0.1 * k, 0.17, 0.42), Vector3(0.3 * k, 0.24, 0.06), 0.085, dark)
		for i in 3:
			Kit.bone_between(a, a._head, Vector3(0.25 * k, 0.02 - 0.12 * i, -0.05), Vector3((0.62 - 0.06 * i) * k, 0.12 - 0.22 * i, -0.4), 0.075, dark)
	for k in [-1.0, 1.0]:
		a._part(a._head, a._sphere(0.085), a._eye_mat, Vector3(0.21 * k, 0.1, 0.28), Vector3.ZERO, Vector3(0.7, 0.8, 1.4))
		a._part(a._head, a._sphere(0.05), a._eye_mat, Vector3(0.28 * k, 0.14, 0.08))
		for i in 3:
			a._part(a._head, a._cyl(0.0, 0.085, 0.6 - 0.1 * i, 5), shard, Vector3((0.14 + 0.12 * i) * k, 0.38 - 0.06 * i, -0.2), Vector3(-0.8, 0, -0.35 * k))
		# Bras de poussière d'étoiles : épaule -> coude -> serres.
		for j in 2:
			var sh: Node3D = a._pivot(t, Vector3(0.36 * k, 1.75 - 0.6 * j, 0.1))
			Kit.bone_between(a, sh, Vector3.ZERO, Vector3(0.5 * k, -0.4, 0.2), 0.14, void_m)
			Kit.bone_between(a, sh, Vector3(0.5 * k, -0.4, 0.2), Vector3(0.68 * k, -0.2, 0.75), 0.1, dark)
			for c in 3:
				Kit.bone_between(a, sh, Vector3(0.68 * k, -0.2, 0.75), Vector3(0.68 * k + 0.12 * (c - 1), -0.28, 1.02), 0.05, orb)
			if j == 0:
				if k < 0.0:
					a._arm_l = sh
				else:
					a._arm_r = sh
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 40:
		var an := rng.randf() * TAU
		var h := rng.randf_range(0.2, 3.4)
		a._part(a._body, a._sphere(rng.randf_range(0.014, 0.034)), star, Vector3(sin(an) * rng.randf_range(0.5, 1.0), h, cos(an) * rng.randf_range(0.5, 1.0)))
	for i in 2:
		var ring: Node3D = a._pivot(a, Vector3(0, 2.0, 0))
		ring.rotation = Vector3(0.45 - 0.9 * i, 0, 0.3)
		a._part(ring, a._torus_flat(1.75 + 0.25 * i, 1.82 + 0.25 * i), shard, Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.5, 1))
		for j in 3:
			var an := TAU * j / 3.0
			a._part(ring, a._sphere(0.18 - 0.04 * i), orb, Vector3(sin(an), 0, cos(an)) * (1.79 + 0.25 * i))
		a._orbits.append(ring)
	a._rune = a._rune_disc(1.35, Color(0.5, 0.35, 1.0), 1.0)
	a._dome = a._make_dome(Color(0.6, 0.5, 1.0), 2.4, 2.0)

## 6 — LE CRÉATEUR (sanctuaire céleste) : statue d'or sans visage, six ailes de lumière, auréole
## rayonnante, toge, main tenant un monde.
static func _creator(a) -> void:
	a._style = "cast"
	a._height = 3.8
	a._hover = true
	var gold := a._mat(Color(0.96, 0.8, 0.4), 0.22, 0.55, true, "metal") as StandardMaterial3D
	gold.emission_enabled = true
	gold.emission = Color(0.5, 0.36, 0.1)
	gold.emission_energy_multiplier = 0.45
	var white: Material = a._mat(Color(0.95, 0.92, 0.84), 0.6, 0.0, true, "cloth")
	var halo: Material = a._emissive(Color(1.0, 0.88, 0.45), 2.6)
	var feather: Material = a._emissive(Color(1.0, 0.94, 0.75), 0.9)
	a._eye_mat = a._emissive(Color(1.0, 0.97, 0.8), 1.4)
	var r := Kit.man(a, {"w": 1.1, "h": 1.85, "skin": gold, "top": gold, "leg": white, "legs": false, "arm": gold, "glove": gold})
	a._part(a._body, a._cyl(0.38, 0.8, 1.3, 20), white, Vector3(0, 0.7, 0))
	for i in 14:
		var an := TAU * i / 14.0
		a._part(a._body, a._capsule(0.09, 1.3), white, Vector3(sin(an) * 0.64, 0.6, cos(an) * 0.64), Vector3(-cos(an) * 0.28, 0, sin(an) * 0.28))
	a._part(a._body, a._torus_flat(0.72, 0.82), gold, Vector3(0, 0.08, 0))
	for i in 4:                                      # étole drapée : quatre plis en écharpe
		Kit.bone_between(a, r.torso, Vector3(-0.3 - 0.08 * i, 1.0 - 0.05 * i, 0.12), Vector3(0.2 - 0.1 * i, 0.5, 0.44), 0.1, white)
		Kit.bone_between(a, r.torso, Vector3(0.46 - 0.08 * i, 0.04, 0.28), Vector3(0.2 - 0.1 * i, 0.54, 0.44), 0.1, white)
	for k in [-1.0, 1.0]:                            # statue antique : pectoraux, abdomen, deltoïdes, bracelets
		a._part(r.torso, a._sphere(0.3), gold, Vector3(0.24 * k, 0.74, 0.26), Vector3(0, 0, 0.15 * k), Vector3(1.0, 0.72, 0.62))
		for i in 3:
			a._part(r.torso, a._sphere(0.095), gold, Vector3(0.1 * k, 0.46 - 0.14 * i, 0.31 - 0.03 * i), Vector3.ZERO, Vector3(1.1, 0.75, 0.75))
	for q in [a._arm_l, a._arm_r]:
		a._part(q, a._sphere(0.22), gold, Vector3(0, -0.02, 0), Vector3.ZERO, Vector3(1, 1.1, 1))
		a._part(q, a._sphere(0.16), gold, Vector3(0, -0.28, 0.06), Vector3.ZERO, Vector3(0.95, 1.3, 1))
		a._part(q, a._torus_flat(0.15, 0.2), white, Vector3(0, -0.2, 0.01))
	for e in a._elbows:
		a._part(e, a._cyl(0.18, 0.14, 0.2, 16), white, Vector3(0, -0.22, 0))
		a._part(e, a._torus_flat(0.14, 0.19), halo, Vector3(0, -0.15, 0), Vector3.ZERO, Vector3(1, 0.6, 1))
	a._part(r.torso, a._cyl(0.22, 0.6, 0.14, 24), white, Vector3(0, 1.0, 0.03), Vector3(0.06, 0, 0), Vector3(1, 1, 0.76))      # collier large
	for i in 9:
		var an := 0.28 * (i - 4)
		a._part(r.torso, a._cyl(0.02, 0.045, 0.16, 6), gold, Vector3(sin(an) * 0.6, 0.9, cos(an) * 0.49), Vector3(PI - 0.35, an, 0))
	a._part(r.torso, a._cyl(0.2, 0.2, 0.06, 20), halo, Vector3(0, 0.66, 0.5), Vector3(PI / 2, 0, 0))
	a._head.position.y += 0.06
	a._part(a._head, a._sphere(0.32), gold, Vector3.ZERO, Vector3.ZERO, Vector3(0.88, 1.15, 0.95))
	a._part(a._head, a._box(Vector3(0.022, 0.42, 0.02)), a._eye_mat, Vector3(0, 0.0, 0.312))
	for k in [-1.0, 1.0]:                            # masque lisse, sans yeux ni bouche : seuls des galbes
		a._part(a._head, a._sphere(0.14), gold, Vector3(0.11 * k, -0.06, 0.17), Vector3(0, 0, 0.3 * k), Vector3(0.9, 1.3, 0.9))
		Kit.bone_between(a, a._head, Vector3(0.03 * k, 0.09, 0.3), Vector3(0.25 * k, 0.17, 0.16), 0.045, gold)
		a._part(a._head, a._torus_flat(0.06, 0.1), white, Vector3(0.28 * k, 0.0, 0.0), Vector3(0, 0, PI / 2))
	for i in 7:
		a._part(a._head, a._cyl(0.0, 0.05, 0.34, 5), gold, Vector3(-0.24 + 0.08 * i, 0.4 - 0.02 * absf(i - 3), 0.05), Vector3(0, 0, -0.14 * (i - 3)))
	var hp: Node3D = a._pivot(a._head, Vector3(0, 0.1, -0.3))
	hp.set_meta("spin_z", true)
	for q in [[0.62, 0.7], [0.86, 0.9]]:
		a._part(hp, a._torus_flat(q[0], q[1]), halo, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	for i in 16:
		var an := TAU * i / 16.0
		a._part(hp, a._cyl(0.0, 0.045, 0.6 if i % 2 == 0 else 0.34, 4), halo, Vector3(sin(an), cos(an), 0) * 1.14, Vector3(0, 0, -an))
	a._orbits.append(hp)
	for k in [-1.0, 1.0]:
		for j in 3:
			var w: Node3D = a._pivot(r.torso, Vector3(0.18 * k, 0.8 - 0.22 * j, -0.3))
			w.set_meta("rest", (0.55 - 0.5 * j) * k)
			for f in 7:
				var l := (1.9 - 0.3 * j) * (1.0 - 0.09 * f)
				a._part(w, a._sphere(0.5), feather, Vector3((l * 0.55 + 0.1) * k, -0.11 * f, -0.02 * f), Vector3(0, 0, (0.28 - 0.11 * f) * k), Vector3(l, 0.13, 0.05))
			a._wings.append(w)
	var world: Node3D = a._pivot(r.hand_l, Vector3(0, -0.1, 0.35))
	a._part(world, a._sphere(0.26), a._mat(Color(0.15, 0.35, 0.65), 0.4, 0.1, false, "stone"), Vector3.ZERO)
	a._part(world, a._torus_flat(0.36, 0.39), halo, Vector3.ZERO, Vector3(0.4, 0, 0.3))
	a._part(r.hand_r, a._sphere(0.2), halo, Vector3(0, -0.05, 0.2))
	a._part(r.hand_r, a._sphere(0.34), a._halo_mat(Color(1.0, 0.85, 0.4)), Vector3(0, -0.05, 0.2))
	a._rune = a._rune_disc(1.56, Color(1.0, 0.8, 0.35), 1.2)
	a._dome = a._make_dome(Color(1.0, 0.9, 0.5), 2.4, 2.0)

## 7 — L'OMBRE PRIMORDIALE (le néant) : linceul de nuit dévorant, gueule verticale et yeux multiples,
## tentacules, griffes démesurées, soleil noir dans le dos, bois d'ombre.
static func _shadow(a) -> void:
	a._style = "claw"
	a._height = 4.4
	a._hover = true
	var night: Material = a._mat(Color(0.19, 0.13, 0.29), 0.85, 0.0, true, "cloth")
	var night2 := a._mat(Color(0.33, 0.17, 0.5), 0.8, 0.0, true, "cloth") as StandardMaterial3D
	var claw: Material = a._mat(Color(0.5, 0.45, 0.58), 0.3, 0.3, false, "metal")
	var glow: Material = a._emissive(Color(0.7, 0.2, 1.0), 2.6)
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0.0, 0.0, 0.005)
	a._eye_mat = a._emissive(Color(1.0, 0.3, 0.75), 4.0)
	a._crack_mat = a._emissive(Color(0.6, 0.15, 1.0), 1.2)
	var r := Kit.man(a, {"w": 1.25, "h": 2.1, "skin": night, "top": night, "leg": night, "legs": false, "arm": night2, "glove": night})
	a._hunch = 0.22
	a._part(a._body, a._cyl(0.5, 1.15, 1.6, 18), night, Vector3(0, 0.8, 0))
	for i in 13:     # linceul déchiqueté
		var an := TAU * i / 13.0
		a._part(a._body, a._prism(Vector3(0.6, 1.0 + 0.4 * (i % 2), 0.06)), night2 if i % 2 == 0 else night, Vector3(sin(an) * 1.02, -0.02, cos(an) * 1.02), Vector3(PI - 0.12, an, 0))
	for i in 6:      # tentacules rampants
		var an := TAU * i / 6.0 + 0.4
		var pv: Node3D = a._pivot(a._body, Vector3(sin(an) * 0.8, 0.2, cos(an) * 0.8))
		var p := Vector3.ZERO
		for j in 5:
			var d := Vector3(sin(an + j * 0.25), 0.1 - 0.06 * j + (0.16 if j > 2 else 0.0), cos(an + j * 0.25)) * 0.38
			Kit.bone_between(a, pv, p, p + d, 0.16 - 0.025 * j, night2)
			p += d
	# Torse fendu par une gueule verticale.
	a._part(r.torso, a._sphere(0.5), a._crack_mat, Vector3(0, 0.52, 0.3), Vector3.ZERO, Vector3(0.42, 1.15, 0.5))
	for i in 6:
		for k in [-1.0, 1.0]:
			a._part(r.torso, a._cyl(0.0, 0.06, 0.34 - 0.05 * absf(i - 2.5), 5), claw, Vector3((0.23 - 0.03 * absf(i - 2.5)) * k, 0.1 + 0.17 * i, 0.46), Vector3(0.3, 0, 1.35 * k))
	for k in [-1.0, 1.0]:
		for i in 4:
			a._part(r.torso, a._cyl(0.0, 0.16, 0.8 - 0.1 * i, 5), night2, Vector3((0.6 + 0.17 * i) * k, 1.15 - 0.1 * i, -0.1), Vector3(-0.3, 0, (-0.35 - 0.25 * i) * k))
	a._head.position.y += 0.05
	a._part(a._head, a._sphere(0.36), night, Vector3.ZERO, Vector3.ZERO, Vector3(0.85, 1.2, 1.0))
	for e in [[0.11, 0.1, 0.08], [0.2, 0.24, 0.05], [0.07, 0.3, 0.045], [0.19, -0.04, 0.045]]:
		for k in [-1.0, 1.0]:
			a._part(a._head, a._sphere(e[2]), a._eye_mat, Vector3(e[0] * k, e[1], 0.33 - absf(e[1]) * 0.25), Vector3.ZERO, Vector3(1.4, 0.8, 0.8))
	for k in [-1.0, 1.0]:      # bois d'ombre
		Kit.bone_between(a, a._head, Vector3(0.16 * k, 0.3, -0.05), Vector3(0.5 * k, 0.75, -0.1), 0.11, night2)
		Kit.bone_between(a, a._head, Vector3(0.5 * k, 0.74, -0.1), Vector3(0.45 * k, 1.3, -0.05), 0.08, night2)
		Kit.bone_between(a, a._head, Vector3(0.48 * k, 0.8, -0.1), Vector3(0.92 * k, 1.05, 0.0), 0.07, night2)
		Kit.bone_between(a, a._head, Vector3(0.34 * k, 0.52, -0.08), Vector3(0.3 * k, 0.95, 0.12), 0.06, night2)
	for h in [r.hand_l, r.hand_r]:     # griffes
		for i in 4:
			Kit.bone_between(a, h, Vector3(0.07 * (i - 1.5), 0, 0.05), Vector3(0.16 * (i - 1.5), -0.28, 0.42), 0.07, night2)
			Kit.bone_between(a, h, Vector3(0.16 * (i - 1.5), -0.28, 0.42), Vector3(0.13 * (i - 1.5), -0.72, 0.6), 0.05, claw)
	var sun: Node3D = a._pivot(a, Vector3(0, 2.6, -0.75))
	sun.set_meta("spin_z", true)
	a._part(sun, a._cyl(1.15, 1.15, 0.04, 40), black, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	a._part(sun, a._torus_flat(1.14, 1.24), glow, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	for i in 14:
		var an := TAU * i / 14.0
		a._part(sun, a._cyl(0.0, 0.1, 0.75 if i % 2 == 0 else 0.4, 4), night2 if i % 2 == 0 else glow, Vector3(sin(an), cos(an), 0) * 1.5, Vector3(0, 0, -an))
	a._orbits.append(sun)
	Kit.cape(a, r.back, night2, 1.5, 2.2)
	a._rune = a._rune_disc(1.87, Color(0.7, 0.2, 1.0))
	a._dome = a._make_dome(Color(0.6, 0.2, 1.0), 2.7, 2.2)

## FORMES ÉVOLUÉES (monde 4 et plus) : ce qui change sur le modèle à chaque transformation.
static func evolve(a, w: int, form: int) -> void:
	var t: Node3D = a._torso if a._torso != null else a._body
	var h: float = a._height
	var tint := [Color(0.35, 0.12, 0.08), Color(1.0, 0.45, 0.1)]          # [chair, lueur]
	match w:
		3: tint = [Color(0.16, 0.12, 0.12), Color(1.0, 0.42, 0.08)]
		4: tint = [Color(0.75, 0.35, 0.6), Color(1.0, 0.6, 0.26)]
		5: tint = [Color(1.0, 0.62, 0.95), Color(1.0, 0.4, 0.9)] if form == 2 else [Color(0.22, 0.08, 0.1), Color(1.0, 0.22, 0.14)]
		6: tint = [Color(0.12, 0.04, 0.2), Color(0.8, 0.35, 1.0)] if form == 2 else [Color(0.04, 0.01, 0.03), Color(1.0, 0.12, 0.3)]
		7: tint = [Color(0.4, 0.05, 0.25), Color(1.0, 0.25, 0.6)] if form == 2 else [Color(0.07, 0.01, 0.02), Color(1.0, 0.16, 0.12)]
	var flesh: Color = tint[0]
	var glowc: Color = tint[1]
	a._recolor(func(m: StandardMaterial3D):
		var lit := m.emission_enabled and m.emission_energy_multiplier >= 1.0
		# 0,28 par forme (cumulé : ~48 % en forme 3) : à 0,6 la forme 3 effaçait 84 % des couleurs d'origine et
		# tous les boss viraient au même brun (gobelin sans vert, golem sans mousse) ; la corruption se lit par la
		# lueur et les pièces ajoutées, pas en noyant les matières (CHANTIER.md, direction artistique, règle 4).
		m.albedo_color = Kit.tinted(m.albedo_color, flesh, 0.28)
		if lit:
			m.emission = m.emission.lerp(glowc, 0.8)
			m.emission_energy_multiplier *= 0.7 if w == 4 else 1.25      # la supernova a déjà dix foyers
		else:
			m.emission_enabled = true
			m.emission = glowc
			m.emission_energy_multiplier = 0.025)      # plus fort, la lueur noie le modelé
	a.tint_halos(glowc, 0.6)
	a._aura_col = glowc
	if a._aura:
		a._aura.color = glowc
	var lava: Material = a._emissive(glowc, 1.4 if w == 4 else 2.6)      # au-delà, Aetherax sature au blanc
	var hard: Material = a._mat(flesh.darkened(0.2), 0.4, 0.4, true, "metal")
	match w:
		3:     # GOLEM : la carapace éclate, pics de lave dans le dos, poings en fusion, course penchée
			a._hunch = 0.3
			a._heavy = false
			for i in 9:
				var k := -1.0 if i % 2 == 0 else 1.0
				a._part(t, a._cyl(0.0, 0.2, 1.1 + 0.15 * (i % 3), 5), lava if i % 3 == 0 else hard, Vector3(0.22 * k * (1 + i % 4), 1.2 - 0.14 * i + 0.3, -0.75), Vector3(-1.1, 0, -0.25 * k))
			for el in a._elbows:
				a._part(el, a._sphere(0.62), a._halo_mat(glowc), Vector3(0, -0.92, 0.05))
				for i in 3:
					a._part(el, a._cyl(0.0, 0.12, 0.5, 5), lava, Vector3(-0.28 + 0.28 * i, -0.9, 0.62), Vector3(PI / 2, 0, 0))
			_crown(a, a._head, lava, 0.42, 7, 0.55, 0.3)
		4:     # AETHERAX : supernova — cœur stellaire, quatre ailes de lumière, troisième anneau
			a._part(t, a._sphere(0.27), lava, Vector3(0, 1.05, 0.42))        # enchâssé : le torse reste visible
			for i in 8:                  # rayons de l'étoile, dans le plan du torse
				var an := TAU * i / 8.0
				a._part(t, a._cyl(0.0, 0.07, 0.42 if i % 2 == 0 else 0.26, 4), lava, Vector3(sin(an) * 0.4, 1.05 + cos(an) * 0.4, 0.42), Vector3(0, 0, -an))
			for k in [-1.0, 1.0]:
				for j in 2:
					_light_wing(a, t, Vector3(0.3 * k, 1.5 - 0.6 * j, -0.3), k, 2.0 - 0.5 * j, lava, 0.35 - 0.6 * j)
			_orbit_ring(a, 2.0, 2.5, lava, 6, 0.9)
			_crown(a, a._head, lava, 0.34, 8, 0.6, 0.25)
		5:
			if form == 2:   # CRÉATEUR, forme finale : seconde auréole, éclats de monde en orbite
				_orbit_ring(a, 2.0, 2.2, lava, 8, 0.35)
				_crown(a, a._head, lava, 0.3, 9, 0.5, 0.3)
			else:           # dieu déchu : le masque se fend, ailes noires, il pose pied, courbé
				a._hunch = 0.35
				a._hover = false
				for k in [-1.0, 1.0]:
					for j in 3:
						_light_wing(a, t, Vector3(0.25 * k, 1.1 - 0.35 * j, -0.35), k, 2.4 - 0.5 * j, hard, 0.6 - 0.7 * j)
					a._part(a._head, a._cyl(0.0, 0.1, 0.8, 5), hard, Vector3(0.22 * k, 0.4, 0), Vector3(-0.3, 0, -0.5 * k))
				a._part(a._head, a._box(Vector3(0.05, 0.5, 0.1)), lava, Vector3(0.04, 0.02, 0.26), Vector3(0, 0, 0.2))
				a._part(t, a._sphere(0.3), lava, Vector3(0, 0.6, 0.35))
		6:
			if form == 2:   # OMBRE : éclipse — ailes de nuit, disque ardent
				for k in [-1.0, 1.0]:
					for j in 2:
						_light_wing(a, t, Vector3(0.35 * k, 1.1 - 0.4 * j, -0.35), k, 2.6 - 0.7 * j, hard, 0.45 - 0.8 * j)
				_crown(a, a._head, lava, 0.3, 6, 0.7, 0.25)
			else:           # fin de toute lumière : quatre bras d'ombre, yeux partout, cœur rouge
				a._hunch = 0.42
				for k in [-1.0, 1.0]:
					for j in 2:
						var arm: Node3D = a._pivot(t, Vector3(0.55 * k, 0.9 - 0.4 * j, -0.2))
						Kit.bone_between(a, arm, Vector3.ZERO, Vector3(1.0 * k, 0.5 - 0.5 * j, 0.2), 0.16, hard)
						Kit.bone_between(a, arm, Vector3(1.0 * k, 0.5 - 0.5 * j, 0.2), Vector3(1.5 * k, 0.1 - 0.6 * j, 0.9), 0.11, hard)
						for c in 3:
							Kit.bone_between(a, arm, Vector3(1.5 * k, 0.1 - 0.6 * j, 0.9), Vector3((1.5 + 0.18 * (c - 1)) * k, -0.35 - 0.6 * j, 1.35), 0.07, lava)
						a._capes.append(arm)
				for i in 8:
					a._part(t, a._sphere(0.07), a._eye_mat, Vector3(sin(i * 2.4) * 0.4, 0.15 + 0.12 * i, 0.42))
				_orbit_ring(a, 2.2, 2.6, lava, 10, 1.1)
		_:
			if form == 2:   # REFLET : cornes, éclats de miroir en orbite
				for k in [-1.0, 1.0]:
					a._part(a._head, a._cyl(0.0, 0.07, 0.5, 6), hard, Vector3(0.16 * k, 0.26, 0), Vector3(-0.4, 0, -0.5 * k))
				_orbit_ring(a, h * 0.6, 1.0, lava, 7, 0.25)
			else:           # ce que tu deviendras : ailes brisées, couronne de ronces, dos voûté, en lévitation
				a._hunch = 0.3
				a._hover = true
				for k in [-1.0, 1.0]:
					for j in 3:
						_light_wing(a, t, Vector3(0.14 * k, 0.5 - 0.14 * j, -0.2), k, 1.5 - 0.3 * j, hard if j % 2 == 0 else lava, 0.75 - 0.6 * j)
				_crown(a, a._head, lava, 0.22, 8, 0.4, 0.2)
				a._part(t, a._sphere(0.13), lava, Vector3(0, 0.3, 0.22))
				_orbit_ring(a, h * 0.9, 1.4, lava, 9, 0.6)
	if a._rune:
		a._rune.scale *= Vector3(1.25, 1.0, 1.25)
	Kit.bake(a)                    # pièces ajoutées : fusionnées, et sculptées pour la matière solide

static func _crown(a, head: Node3D, m: Material, r: float, n: int, len: float, y: float) -> void:
	for i in n:
		var an := TAU * i / n
		a._part(head, a._cyl(0.0, 0.07 * len / 0.5, len * (1.0 if i % 2 == 0 else 0.65), 5), m, Vector3(sin(an) * r, y + len * 0.4, cos(an) * r), Vector3(cos(an) * 0.3, 0, -sin(an) * 0.3))

## Aile de lames : cinq plumes rayonnantes sur un pivot qui bat (NextActor._wings).
static func _light_wing(a, parent: Node3D, at: Vector3, k: float, span: float, m: Material, lift: float) -> void:
	var w: Node3D = a._pivot(parent, at)
	for i in 5:
		var an := lift + 0.5 - 0.26 * i
		var l := span * (1.0 - 0.11 * i)
		a._part(w, a._prism(Vector3(0.2, l, 0.05)), m, Vector3(cos(an) * k, sin(an), -0.12) * l * 0.5, Vector3(0, 0, k * (an - PI * 0.5)))
	if k < 0.0:                    # gauches d'abord : NextActor déduit le côté de l'ordre
		a._wings.insert(0, w)
	else:
		a._wings.append(w)

static func _orbit_ring(a, y: float, r: float, m: Material, n: int, tilt: float) -> void:
	var ring: Node3D = a._pivot(a, Vector3(0, y, 0))
	ring.rotation = Vector3(tilt, 0, tilt * 0.5)
	for i in n:
		var an := TAU * i / n
		a._part(ring, a._cyl(0.0, 0.13, 0.55, 4), m, Vector3(sin(an), 0, cos(an)) * r, Vector3(an, 0, an * 2.0))
	a._orbits.append(ring)
