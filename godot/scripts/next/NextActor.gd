extends Node3D
## Acteur 3D du NEXT Mode : modèle low-poly PROCÉDURAL original (primitives Godot, aucun asset
## externe) + animation procédurale pilotée UNIQUEMENT par l'instantané du pont (NextBridge).
## Un acteur ne décide rien : il interprète l'état de la simulation 2D (position, PV, garde,
## désespoir, attaque…) pour l'afficher. Supprimer NEXT ne change donc rien au jeu.

const Bridge := preload("res://scripts/next/NextBridge.gd")

var kind := ""
var key := ""
var alive := true

# Rig (pivots animés)
var _body: Node3D
var _legs: Array = []
var _arm_l: Node3D
var _arm_r: Node3D
var _head: Node3D
var _weapon: Node3D
var _dome: MeshInstance3D
var _mats: Array = []           # matériaux « chair » (flash de coup / teinte de désespoir)
var _base_cols: Array = []
var _eye_mat: StandardMaterial3D
var _hover := false             # créature flottante (pas de jambes : lévitation)
var _rune: MeshInstance3D = null
var _wings: Array = []          # pivots d'ailes (battement)
var _orbits: Array = []         # pivots en rotation continue (orbes d'Aetherax, auréole du Créateur)
var _final := false             # Créateur : seconde forme déjà appliquée
var _spin: Node3D = null         # projectile : pivot de rotation propre
var _spin_axis := Vector3.ZERO  # vitesse angulaire (rad/s) par axe
var _heavy := false             # démarche lourde (golem)
var _crack_mat: StandardMaterial3D = null   # fissures lumineuses (s'embrasent en désespoir)

var _t := 0.0
var _prev_pos := Vector3.INF
var _speed := 0.0
var _yaw := 0.0
var _last_hp := 1.0
var _last_hpv := -1
var _flash := 0.0
var _atk := 0.0                 # 0..1 cycle d'attaque en cours
var _guard_w := 0.0             # poids de la pose de garde (lissé)
var _desp_w := 0.0
var _intro_w := 0.0
var _height := 1.0
var _fade := 1.0

# ------------------------------------------------------------------ construction
static func create(snap_ent: Dictionary) -> Node3D:
	var a = load("res://scripts/next/NextActor.gd").new()
	a.kind = snap_ent.kind
	a.key = snap_ent.key
	match a.kind:
		"boss":
			if bool(snap_ent.get("reflection", false)):
				a._build_reflection(int(snap_ent.get("rcls", 0)))
				return a
			match int(snap_ent.get("world", 0)):
				1: a._build_lich_king()
				2: a._build_demon_queen()
				3: a._build_golem_king()
				4: a._build_aetherax()
				5: a._build_creator()
				6: a._build_shadow()
				_: a._build_goblin_king()
		"player":
			a._build_hero(int(snap_ent.get("cls", 0)))
		"enemy":
			a._build_minion(int(snap_ent.get("type", 0)))
		"proj":
			a._build_projectile(snap_ent)
	return a

func _mat(col: Color, rough := 0.8, metal := 0.0, flesh := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if flesh:
		_mats.append(m)
		_base_cols.append(col)
	return m

func _emissive(col: Color, energy := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m

func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi

func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.position = pos
	parent.add_child(p)
	return p

func _sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new(); m.radius = r; m.height = r * 2.0; m.radial_segments = 16; m.rings = 8
	return m

func _capsule(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new(); m.radius = r; m.height = h; m.radial_segments = 12; m.rings = 4
	return m

func _cyl(rt: float, rb: float, h: float, seg := 12) -> CylinderMesh:
	var m := CylinderMesh.new(); m.top_radius = rt; m.bottom_radius = rb; m.height = h; m.radial_segments = seg
	return m

func _box(s: Vector3) -> BoxMesh:
	var m := BoxMesh.new(); m.size = s
	return m

func _prism(s: Vector3) -> PrismMesh:
	var m := PrismMesh.new(); m.size = s
	return m

## LE ROI GOBELIN (boss du monde 1) — prototype Phase 0 du NEXT Mode.
## Silhouette lisible de loin : gros ventre, oreilles en pointe, couronne d'or à gemmes, cape
## rouge, massue cloutée dans la main droite (c'est elle qui « porte » les attaques).
func _build_goblin_king() -> void:
	_height = 2.7
	var skin := _mat(Color(0.36, 0.58, 0.24), 0.75, 0.0, true)
	var skin_dk := _mat(Color(0.26, 0.42, 0.17), 0.8, 0.0, true)
	var leather := _mat(Color(0.36, 0.22, 0.12), 0.9)
	var gold := _mat(Color(0.95, 0.75, 0.25), 0.35, 0.45)
	gold.emission_enabled = true
	gold.emission = Color(0.6, 0.42, 0.1)
	gold.emission_energy_multiplier = 0.35   # or lisible même sans reflets d'environnement
	var cloth := _mat(Color(0.62, 0.1, 0.12), 0.85)
	var wood := _mat(Color(0.42, 0.28, 0.16), 0.9)
	var iron := _mat(Color(0.55, 0.56, 0.66), 0.4, 0.5)
	var ivory := _mat(Color(0.92, 0.9, 0.8), 0.6)
	_eye_mat = _emissive(Color(1.0, 0.85, 0.2), 2.5)
	_body = _pivot(self, Vector3.ZERO)
	# Jambes (pivots aux hanches)
	for sx in [-0.32, 0.32]:
		var hip := _pivot(_body, Vector3(sx, 0.75, 0))
		_part(hip, _capsule(0.2, 0.8), skin_dk, Vector3(0, -0.38, 0))
		_part(hip, _box(Vector3(0.34, 0.14, 0.5)), leather, Vector3(0, -0.74, 0.08))
		_legs.append(hip)
	# Torse / ventre
	var torso := _pivot(_body, Vector3(0, 1.35, 0))
	_part(torso, _sphere(0.62), skin, Vector3.ZERO, Vector3.ZERO, Vector3(1.05, 0.95, 0.85))
	_part(torso, _cyl(0.6, 0.6, 0.14, 16), leather, Vector3(0, -0.3, 0))           # ceinture
	_part(torso, _box(Vector3(0.22, 0.18, 0.06)), gold, Vector3(0, -0.3, 0.6))     # boucle
	_part(torso, _box(Vector3(1.15, 1.25, 0.06)), cloth, Vector3(0, -0.05, -0.5), Vector3(0.12, 0, 0))   # cape
	_part(torso, _sphere(0.2), gold, Vector3(-0.55, 0.42, 0), Vector3.ZERO, Vector3(1, 0.6, 1))  # épaulettes
	_part(torso, _sphere(0.2), gold, Vector3(0.55, 0.42, 0), Vector3.ZERO, Vector3(1, 0.6, 1))
	# Tête
	_head = _pivot(torso, Vector3(0, 0.78, 0.05))
	_part(_head, _sphere(0.42), skin, Vector3.ZERO, Vector3.ZERO, Vector3(1.1, 0.95, 1.0))
	_part(_head, _prism(Vector3(0.5, 0.18, 0.12)), skin_dk, Vector3(-0.55, 0.08, 0), Vector3(0, 0, PI * 0.5))   # oreilles
	_part(_head, _prism(Vector3(0.5, 0.18, 0.12)), skin_dk, Vector3(0.55, 0.08, 0), Vector3(0, 0, -PI * 0.5))
	_part(_head, _sphere(0.07), _eye_mat, Vector3(-0.16, 0.06, 0.38))
	_part(_head, _sphere(0.07), _eye_mat, Vector3(0.16, 0.06, 0.38))
	_part(_head, _sphere(0.11), skin_dk, Vector3(0, -0.04, 0.44), Vector3.ZERO, Vector3(0.8, 0.7, 1.2))  # nez
	for tx in [-0.13, 0.13]:
		_part(_head, _prism(Vector3(0.07, 0.13, 0.05)), ivory, Vector3(tx, -0.22, 0.36), Vector3(PI, 0, 0))  # crocs
	# Couronne : anneau + 5 pointes + gemmes rouges lumineuses
	var crown := _pivot(_head, Vector3(0, 0.36, 0))
	_part(crown, _cyl(0.33, 0.35, 0.14, 16), gold, Vector3.ZERO)
	var gem := _emissive(Color(0.95, 0.15, 0.2), 1.6)
	for i in 5:
		var ang := TAU * float(i) / 5.0
		var p := Vector3(sin(ang) * 0.3, 0.16, cos(ang) * 0.3)
		_part(crown, _prism(Vector3(0.12, 0.22, 0.06)), gold, p, Vector3(0, ang, 0))
		_part(crown, _sphere(0.045), gem, Vector3(sin(ang) * 0.34, 0.0, cos(ang) * 0.34))
	# Bras (pivots aux épaules) ; massue cloutée à droite
	_arm_l = _pivot(torso, Vector3(-0.68, 0.3, 0))
	_part(_arm_l, _capsule(0.16, 0.85), skin, Vector3(0, -0.38, 0))
	_part(_arm_l, _sphere(0.17), skin_dk, Vector3(0, -0.82, 0))
	_arm_r = _pivot(torso, Vector3(0.68, 0.3, 0))
	_part(_arm_r, _capsule(0.16, 0.85), skin, Vector3(0, -0.38, 0))
	_part(_arm_r, _sphere(0.17), skin_dk, Vector3(0, -0.82, 0))
	_weapon = _pivot(_arm_r, Vector3(0, -0.85, 0.1))
	_part(_weapon, _cyl(0.06, 0.08, 1.0), wood, Vector3(0, 0, 0.45), Vector3(PI * 0.5, 0, 0))
	_part(_weapon, _sphere(0.24), wood, Vector3(0, 0, 1.0))
	for i in 6:
		var a2 := TAU * float(i) / 6.0
		_part(_weapon, _prism(Vector3(0.08, 0.16, 0.08)), iron,
			Vector3(sin(a2) * 0.24, cos(a2) * 0.24, 1.0), Vector3(0, 0, -a2))
	# Dôme de GARDE (miroir du halo 2D : dégâts réduits tant qu'il brille)
	var dm := StandardMaterial3D.new()
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(1.0, 0.85, 0.35, 0.0)
	dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_dome = _part(self, _sphere(1.7), dm, Vector3(0, 1.4, 0))
	_dome.visible = false

## LE ROI LICHE (boss du monde 2) — NEXT Phase 1. Silhouette FLOTTANTE opposée à celle du
## Gobelin : grand, maigre, robe en lambeaux, crâne aux orbites glacées, couronne de fer noir à
## gemmes bleues, bâton à orbe (porte les attaques), cercle runique lumineux au sol.
func _build_lich_king() -> void:
	_height = 3.0
	_hover = true
	var robe := _mat(Color(0.2, 0.14, 0.3), 0.85, 0.0, true)
	var robe_dk := _mat(Color(0.12, 0.08, 0.18), 0.9, 0.0, true)
	var bone := _mat(Color(0.86, 0.84, 0.74), 0.6, 0.0, true)
	var iron := _mat(Color(0.2, 0.2, 0.24), 0.45, 0.6)
	var wood := _mat(Color(0.3, 0.22, 0.18), 0.9)
	var frost := _emissive(Color(0.45, 0.85, 1.0), 2.6)
	_eye_mat = _emissive(Color(0.5, 0.9, 1.0), 3.0)
	_body = _pivot(self, Vector3.ZERO)
	# Robe : cône évasé + pans déchirés (prismes) en bas.
	_part(_body, _cyl(0.32, 0.85, 1.9, 14), robe, Vector3(0, 1.15, 0))
	for i in 7:
		var ang := TAU * float(i) / 7.0
		_part(_body, _prism(Vector3(0.32, 0.45, 0.06)), robe_dk,
			Vector3(sin(ang) * 0.8, 0.12, cos(ang) * 0.8), Vector3(PI, ang, 0))
	var torso := _pivot(_body, Vector3(0, 2.1, 0))
	_part(torso, _cyl(0.42, 0.34, 0.6, 12), robe_dk, Vector3.ZERO)
	for ry in [0.08, -0.06, -0.2]:   # côtes visibles sous le col ouvert
		_part(torso, _box(Vector3(0.36, 0.035, 0.05)), bone, Vector3(0, ry, 0.36))
	_part(torso, _prism(Vector3(0.28, 0.5, 0.2)), iron, Vector3(-0.48, 0.3, 0), Vector3(0, 0, 0.5))   # épaulières
	_part(torso, _prism(Vector3(0.28, 0.5, 0.2)), iron, Vector3(0.48, 0.3, 0), Vector3(0, 0, -0.5))
	_head = _pivot(torso, Vector3(0, 0.55, 0.04))
	_part(_head, _sphere(0.27), bone, Vector3.ZERO, Vector3.ZERO, Vector3(0.95, 1.05, 1.0))
	_part(_head, _box(Vector3(0.3, 0.12, 0.2)), bone, Vector3(0, -0.24, 0.07))   # mâchoire
	_part(_head, _sphere(0.065), _eye_mat, Vector3(-0.1, 0.03, 0.22))
	_part(_head, _sphere(0.065), _eye_mat, Vector3(0.1, 0.03, 0.22))
	_part(_head, _cyl(0.32, 0.3, 0.2, 14), robe_dk, Vector3(0, 0.05, -0.08), Vector3(-0.3, 0, 0))   # capuche
	var crown := _pivot(_head, Vector3(0, 0.26, 0))
	_part(crown, _cyl(0.26, 0.28, 0.08, 14), iron, Vector3.ZERO)
	var gem := _emissive(Color(0.3, 0.55, 1.0), 2.0)
	for i in 6:
		var a := TAU * float(i) / 6.0
		_part(crown, _prism(Vector3(0.07, 0.3 if i % 2 == 0 else 0.18, 0.05)), iron,
			Vector3(sin(a) * 0.25, 0.16, cos(a) * 0.25), Vector3(0, a, 0))
		if i % 2 == 0:
			_part(crown, _sphere(0.035), gem, Vector3(sin(a) * 0.29, 0.02, cos(a) * 0.29))
	# Bras squelettiques dans des manches ; bâton à orbe à droite.
	_arm_l = _pivot(torso, Vector3(-0.5, 0.15, 0))
	_part(_arm_l, _cyl(0.1, 0.18, 0.7, 10), robe, Vector3(0, -0.32, 0))
	_part(_arm_l, _sphere(0.08), bone, Vector3(0, -0.72, 0))
	_arm_r = _pivot(torso, Vector3(0.5, 0.15, 0))
	_part(_arm_r, _cyl(0.1, 0.18, 0.7, 10), robe, Vector3(0, -0.32, 0))
	_part(_arm_r, _sphere(0.08), bone, Vector3(0, -0.72, 0))
	_weapon = _pivot(_arm_r, Vector3(0, -0.72, 0.08))
	_part(_weapon, _cyl(0.035, 0.045, 2.2), wood, Vector3(0, 0.35, 0))
	_part(_weapon, _cyl(0.0, 0.12, 0.25), iron, Vector3(0, 1.5, 0), Vector3(PI, 0, 0))
	_part(_weapon, _sphere(0.15), frost, Vector3(0, 1.62, 0))
	# Cercle runique au sol (tourne lentement ; s'intensifie en désespoir).
	var tor := TorusMesh.new(); tor.inner_radius = 1.15; tor.outer_radius = 1.25; tor.rings = 32
	_rune = _part(self, tor, _emissive(Color(0.35, 0.75, 1.0), 1.4), Vector3(0, 0.03, 0), Vector3.ZERO, Vector3(1, 0.05, 1))
	var dm := StandardMaterial3D.new()
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(0.5, 0.8, 1.0, 0.0)
	dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_dome = _part(self, _sphere(1.8), dm, Vector3(0, 1.6, 0))
	_dome.visible = false

## LA REINE DÉMONIAQUE (boss du monde 3) — NEXT Phase 1. Silhouette ÉLANCÉE et verticale :
## peau écarlate, longues cornes recourbées, grandes ailes membraneuses (battement animé), robe
## fendue, queue, trident enflammé (porte les attaques). Glisse plus qu'elle ne marche.
func _build_demon_queen() -> void:
	_height = 3.0
	var skin := _mat(Color(0.72, 0.16, 0.14), 0.6, 0.0, true)
	var skin_dk := _mat(Color(0.45, 0.08, 0.1), 0.7, 0.0, true)
	var dress := _mat(Color(0.16, 0.04, 0.07), 0.75, 0.0, true)
	var horn := _mat(Color(0.18, 0.13, 0.12), 0.5, 0.2)
	var gold := _mat(Color(0.95, 0.72, 0.28), 0.35, 0.45)
	gold.emission_enabled = true
	gold.emission = Color(0.6, 0.35, 0.08)
	gold.emission_energy_multiplier = 0.35
	var wing := _mat(Color(0.35, 0.06, 0.1), 0.8)
	wing.cull_mode = BaseMaterial3D.CULL_DISABLED
	var fire := _emissive(Color(1.0, 0.5, 0.12), 3.0)
	_eye_mat = _emissive(Color(1.0, 0.65, 0.1), 3.0)
	_body = _pivot(self, Vector3.ZERO)
	# Robe longue (pas de jambes visibles) + pans fendus.
	_part(_body, _cyl(0.3, 0.7, 1.5, 14), dress, Vector3(0, 0.78, 0))
	for sx in [-0.38, 0.38]:
		_part(_body, _prism(Vector3(0.3, 0.6, 0.05)), skin_dk, Vector3(sx, 0.32, 0.45), Vector3(PI, 0, 0))
	var torso := _pivot(_body, Vector3(0, 1.85, 0))
	_part(torso, _cyl(0.24, 0.32, 0.7, 12), skin, Vector3.ZERO)
	_part(torso, _box(Vector3(0.5, 0.18, 0.34)), gold, Vector3(0, 0.12, 0.02))                # parure
	_part(torso, _cyl(0.33, 0.33, 0.09, 14), gold, Vector3(0, -0.36, 0))                        # ceinture
	# Queue (3 segments) terminée en pointe.
	var tail := _pivot(_body, Vector3(0, 0.9, -0.55))
	_part(tail, _cyl(0.05, 0.1, 0.8), skin_dk, Vector3(0, -0.2, -0.3), Vector3(-1.0, 0, 0))
	_part(tail, _prism(Vector3(0.22, 0.25, 0.05)), skin_dk, Vector3(0, -0.5, -0.72), Vector3(-1.9, 0, 0))
	# Ailes (pivots aux omoplates) : battement lent, rapide en désespoir.
	for sx in [-1.0, 1.0]:
		var wp := _pivot(torso, Vector3(0.18 * sx, 0.25, -0.22))
		_part(wp, _box(Vector3(1.5, 0.05, 0.9)), wing, Vector3(0.78 * sx, 0.25, -0.15), Vector3(0, 0, 0.35 * sx))
		_part(wp, _cyl(0.03, 0.05, 1.6), horn, Vector3(0.75 * sx, 0.55, -0.15), Vector3(0, 0, -1.2 * sx))   # nervure
		_wings.append(wp)
	_head = _pivot(torso, Vector3(0, 0.6, 0.02))
	_part(_head, _sphere(0.23), skin, Vector3.ZERO, Vector3.ZERO, Vector3(0.9, 1.1, 1.0))
	_part(_head, _sphere(0.045), _eye_mat, Vector3(-0.08, 0.04, 0.2))
	_part(_head, _sphere(0.045), _eye_mat, Vector3(0.08, 0.04, 0.2))
	_part(_head, _cyl(0.26, 0.18, 0.5, 10), _mat(Color(0.08, 0.04, 0.06)), Vector3(0, -0.05, -0.12), Vector3(0.35, 0, 0))   # chevelure
	for sx in [-1.0, 1.0]:   # cornes recourbées vers l'arrière
		_part(_head, _cyl(0.0, 0.07, 0.45), horn, Vector3(0.17 * sx, 0.28, -0.02), Vector3(-0.5, 0, -0.45 * sx))
		_part(_head, _cyl(0.0, 0.05, 0.35), horn, Vector3(0.3 * sx, 0.5, -0.2), Vector3(-1.4, 0, -0.3 * sx))
	_part(_head, _cyl(0.2, 0.22, 0.07, 12), gold, Vector3(0, 0.2, 0))   # diadème
	_arm_l = _pivot(torso, Vector3(-0.34, 0.25, 0))
	_part(_arm_l, _capsule(0.07, 0.75), skin, Vector3(0, -0.34, 0))
	_arm_r = _pivot(torso, Vector3(0.34, 0.25, 0))
	_part(_arm_r, _capsule(0.07, 0.75), skin, Vector3(0, -0.34, 0))
	_weapon = _pivot(_arm_r, Vector3(0, -0.7, 0.05))
	_part(_weapon, _cyl(0.03, 0.03, 2.2), horn, Vector3(0, 0.3, 0))
	for k in [-0.13, 0.0, 0.13]:
		_part(_weapon, _cyl(0.0, 0.035, 0.32), gold, Vector3(k, 1.5, 0))
	_part(_weapon, _sphere(0.12), fire, Vector3(0, 1.48, 0))
	_dome = _make_dome(Color(1.0, 0.4, 0.25), 1.8, 1.5)

## LE ROI GOLEM (boss du monde 4) — NEXT Phase 1. Silhouette MASSIVE et horizontale : blocs de
## pierre moussue, fissures lumineuses (s'embrasent en désespoir), bras démesurés aux poings de roc,
## petite tête enfoncée entre les épaules, couronne de cristaux. Démarche lourde et lente.
func _build_golem_king() -> void:
	_height = 3.4
	_heavy = true
	var stone := _mat(Color(0.46, 0.44, 0.4), 0.95, 0.0, true)
	var stone_dk := _mat(Color(0.32, 0.31, 0.29), 0.95, 0.0, true)
	var moss := _mat(Color(0.24, 0.42, 0.18), 0.95)
	var crystal := _emissive(Color(0.4, 0.95, 0.75), 1.8)
	_crack_mat = _emissive(Color(1.0, 0.55, 0.15), 1.2)
	_eye_mat = _emissive(Color(1.0, 0.7, 0.2), 3.0)
	_body = _pivot(self, Vector3.ZERO)
	for sx in [-0.55, 0.55]:
		var hip := _pivot(_body, Vector3(sx, 1.0, 0))
		_part(hip, _box(Vector3(0.55, 0.95, 0.6)), stone_dk, Vector3(0, -0.5, 0))
		_part(hip, _box(Vector3(0.7, 0.22, 0.8)), stone, Vector3(0, -0.95, 0.08))
		_legs.append(hip)
	var torso := _pivot(_body, Vector3(0, 1.9, 0))
	_part(torso, _box(Vector3(1.7, 1.25, 1.05)), stone, Vector3.ZERO, Vector3(0.08, 0, 0))
	_part(torso, _box(Vector3(1.25, 0.5, 0.9)), stone_dk, Vector3(0, -0.75, 0))           # bassin
	_part(torso, _box(Vector3(1.0, 0.14, 1.1)), moss, Vector3(0, 0.66, -0.05))            # mousse
	# Fissures lumineuses sur le torse (lignes fines émissives).
	for c in [[Vector3(-0.3, 0.2, 0.54), 0.5], [Vector3(0.25, -0.1, 0.54), -0.7], [Vector3(0.0, 0.35, 0.54), 1.4]]:
		_part(torso, _box(Vector3(0.55, 0.05, 0.02)), _crack_mat, c[0], Vector3(0, 0, c[1]))
	_part(torso, _sphere(0.18), _crack_mat, Vector3(0, 0.05, 0.5), Vector3.ZERO, Vector3(1, 1, 0.3))   # cœur de lave
	_head = _pivot(torso, Vector3(0, 0.78, 0.2))
	_part(_head, _box(Vector3(0.6, 0.45, 0.55)), stone_dk, Vector3.ZERO)
	_part(_head, _box(Vector3(0.12, 0.06, 0.05)), _eye_mat, Vector3(-0.14, 0.03, 0.28))
	_part(_head, _box(Vector3(0.12, 0.06, 0.05)), _eye_mat, Vector3(0.14, 0.03, 0.28))
	for i in 5:   # couronne de cristaux
		var x := -0.22 + 0.11 * i
		_part(_head, _prism(Vector3(0.1, 0.25 + 0.12 * float(i % 2), 0.1)), crystal, Vector3(x, 0.35, 0))
	_arm_l = _pivot(torso, Vector3(-1.05, 0.4, 0))
	_part(_arm_l, _box(Vector3(0.5, 1.2, 0.55)), stone, Vector3(0, -0.6, 0))
	_part(_arm_l, _box(Vector3(0.75, 0.65, 0.75)), stone_dk, Vector3(0, -1.4, 0.05))
	_part(_arm_l, _box(Vector3(0.5, 0.12, 0.6)), moss, Vector3(0, 0.05, 0))
	_arm_r = _pivot(torso, Vector3(1.05, 0.4, 0))
	_part(_arm_r, _box(Vector3(0.5, 1.2, 0.55)), stone, Vector3(0, -0.6, 0))
	_part(_arm_r, _box(Vector3(0.8, 0.7, 0.8)), stone_dk, Vector3(0, -1.42, 0.05))
	_part(_arm_r, _prism(Vector3(0.25, 0.35, 0.25)), crystal, Vector3(0.1, -1.05, 0.3), Vector3(0.6, 0, 0))
	_dome = _make_dome(Color(1.0, 0.75, 0.35), 2.2, 1.8)

## AETHERAX L'INFINI (boss du monde 5) — NEXT Phase 1. Fidèle au sprite 2D : spectre cosmique
## violet, colonne ondulante sans bras, base renflée, yeux bleus, poussière d'étoiles dans le
## corps. Thème « la boucle » : orbes bleus en orbite et anneau-serpent (ouroboros) incliné qui
## tournent autour de lui, plus vite en désespoir.
func _build_aetherax() -> void:
	_height = 3.4
	_hover = true
	var void_mat := _mat(Color(0.42, 0.3, 0.68), 0.35, 0.0, true)
	void_mat.emission_enabled = true
	void_mat.emission = Color(0.3, 0.18, 0.55)
	void_mat.emission_energy_multiplier = 0.6
	var void_dk := _mat(Color(0.2, 0.12, 0.36), 0.4, 0.0, true)
	var star := _emissive(Color(0.9, 0.92, 1.0), 3.0)
	var orb := _emissive(Color(0.4, 0.75, 1.0), 3.2)
	_eye_mat = _emissive(Color(0.55, 0.95, 1.0), 3.5)
	_body = _pivot(self, Vector3.ZERO)
	# Base renflée en trois lobes (comme le sprite), puis colonne ondulante.
	for i in 3:
		var a := TAU * float(i) / 3.0 + 0.5
		_part(_body, _sphere(0.55), void_dk, Vector3(sin(a) * 0.35, 0.5, cos(a) * 0.35), Vector3.ZERO, Vector3(1, 0.8, 1))
	var torso := _pivot(_body, Vector3(0, 1.0, 0))
	var seg := 7
	for i in seg:
		var t := float(i) / float(seg - 1)
		var r := lerpf(0.5, 0.26, t)
		_part(torso, _sphere(r), void_mat if i % 2 == 0 else void_dk,
			Vector3(sin(t * PI * 1.5) * 0.18, t * 1.8, 0), Vector3.ZERO, Vector3(1, 1.25, 1))
	_head = _pivot(torso, Vector3(sin(PI * 1.5) * 0.18, 2.05, 0))
	_part(_head, _sphere(0.3), void_mat, Vector3.ZERO, Vector3.ZERO, Vector3(0.9, 1.3, 0.95))
	_part(_head, _sphere(0.06), _eye_mat, Vector3(-0.1, 0.1, 0.25))
	_part(_head, _sphere(0.06), _eye_mat, Vector3(0.1, 0.1, 0.25))
	# Poussière d'étoiles (déterministe : même ciel à chaque combat).
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 26:
		var h := rng.randf_range(0.2, 2.9)
		var a := rng.randf() * TAU
		var rr := lerpf(0.62, 0.3, h / 2.9)
		_part(_body, _sphere(rng.randf_range(0.015, 0.035)), star, Vector3(sin(a) * rr, h, cos(a) * rr))
	# Pas de bras : les « attaques » sont portées par l'orbite (pivot _weapon = anneau d'orbes).
	_arm_l = _pivot(torso, Vector3(-0.3, 1.4, 0))
	_arm_r = _pivot(torso, Vector3(0.3, 1.4, 0))
	var ring := _pivot(self, Vector3(0, 1.7, 0))
	ring.rotation = Vector3(0.35, 0, 0.2)
	for i in 3:
		var a := TAU * float(i) / 3.0
		_part(ring, _sphere(0.16), orb, Vector3(sin(a) * 1.35, 0, cos(a) * 1.35))
	var tor := TorusMesh.new(); tor.inner_radius = 1.55; tor.outer_radius = 1.63; tor.rings = 40
	_part(ring, tor, _emissive(Color(0.55, 0.4, 1.0), 1.6), Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.4, 1))
	_part(ring, _prism(Vector3(0.22, 0.3, 0.14)), void_dk, Vector3(1.59, 0, 0), Vector3(0, 0, -PI / 2))   # tête du serpent
	_orbits.append(ring)
	_rune = _part(self, _torus_flat(1.0, 1.08), _emissive(Color(0.5, 0.35, 1.0), 1.0), Vector3(0, 0.03, 0), Vector3.ZERO, Vector3(1, 0.05, 1))
	_dome = _make_dome(Color(0.6, 0.5, 1.0), 2.0, 1.7)

## LE CRÉATEUR (boss du monde 6) — NEXT Phase 1. Fidèle au sprite 2D : figure d'or lisse et
## sans visage, bras ouverts comme une statue de bénédiction, auréole dorée. Lévite, rayons de
## lumière derrière lui ; l'auréole tourne et s'emballe en désespoir (forme finale).
func _build_creator() -> void:
	_height = 3.4
	_hover = true
	var gold := _mat(Color(0.92, 0.76, 0.32), 0.25, 0.55, true)
	gold.emission_enabled = true
	gold.emission = Color(0.55, 0.4, 0.1)
	gold.emission_energy_multiplier = 0.45
	var gold_dk := _mat(Color(0.6, 0.45, 0.16), 0.35, 0.5, true)
	var halo := _emissive(Color(1.0, 0.86, 0.4), 2.6)
	_eye_mat = _emissive(Color(1.0, 0.95, 0.75), 1.2)
	_body = _pivot(self, Vector3.ZERO)
	# Corps : robe-goutte d'un seul tenant (pointe en bas, comme le sprite).
	_part(_body, _cyl(0.55, 0.12, 1.4, 18), gold_dk, Vector3(0, 0.75, 0))
	var torso := _pivot(_body, Vector3(0, 1.85, 0))
	_part(torso, _sphere(0.6), gold, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.25, 0.8))
	_part(torso, _box(Vector3(0.06, 1.3, 0.04)), _emissive(Color(1.0, 0.9, 0.55), 0.7), Vector3(0, 0.05, 0.47))   # veine de lumière
	_head = _pivot(torso, Vector3(0, 0.95, 0))
	_part(_head, _sphere(0.3), gold, Vector3.ZERO, Vector3.ZERO, Vector3(0.95, 1.15, 0.95))
	_part(_head, _sphere(0.07), _eye_mat, Vector3(0.1, 0.12, 0.25))   # reflet (pas de visage)
	# Auréole verticale derrière la tête + rayons.
	var hp := _pivot(_head, Vector3(0, 0.15, -0.2))
	var tor := TorusMesh.new(); tor.inner_radius = 0.5; tor.outer_radius = 0.58; tor.rings = 32
	_part(hp, tor, halo, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	for i in 12:
		var a := TAU * float(i) / 12.0
		_part(hp, _box(Vector3(0.03, 0.28, 0.02)), _emissive(Color(1.0, 0.9, 0.55), 1.2),
			Vector3(sin(a) * 0.78, cos(a) * 0.78, -0.02), Vector3(0, 0, -a))
	hp.set_meta("spin_z", true)
	_orbits.append(hp)
	# Bras ouverts en bénédiction (gros lobes du sprite).
	_arm_l = _pivot(torso, Vector3(-0.55, 0.3, 0))
	_part(_arm_l, _capsule(0.24, 1.0), gold, Vector3(-0.25, -0.35, 0), Vector3(0, 0, -0.5))
	_arm_r = _pivot(torso, Vector3(0.55, 0.3, 0))
	_part(_arm_r, _capsule(0.24, 1.0), gold, Vector3(0.25, -0.35, 0), Vector3(0, 0, 0.5))
	_weapon = _pivot(_arm_r, Vector3(0.5, -0.8, 0.1))
	_part(_weapon, _sphere(0.14), halo, Vector3.ZERO)   # paume lumineuse
	_rune = _part(self, _torus_flat(1.2, 1.3), _emissive(Color(1.0, 0.8, 0.35), 1.2), Vector3(0, 0.03, 0), Vector3.ZERO, Vector3(1, 0.05, 1))
	_dome = _make_dome(Color(1.0, 0.9, 0.5), 2.1, 1.8)

## L'OMBRE PRIMORDIALE (boss du monde 7) — NEXT Phase 1. Le récit en fait l'OMBRE du Créateur
## (le sprite 2D est dérivé du sien : silhouette sombre + liseré violet + veines) : même stature,
## mais matière de nuit, lueurs violettes, et des lambeaux d'ombre qui tournent autour.
func _build_shadow() -> void:
	_build_creator()
	_recolor(func(m: StandardMaterial3D):
		var glow := m.emission_enabled and m.emission_energy_multiplier >= 1.0
		m.metallic = 0.0
		m.roughness = 0.9
		m.emission_enabled = true
		if glow:      # auréole, rayons, paume, veine -> lueurs violettes
			m.albedo_color = Color(0.35, 0.12, 0.55)
			m.emission = Color(0.65, 0.25, 1.0)
		else:         # corps -> nuit, veines internes à peine visibles
			m.albedo_color = Color(0.07, 0.05, 0.11)
			m.emission = Color(0.22, 0.06, 0.38)
			m.emission_energy_multiplier = 0.35)
	var wisp := _mat(Color(0.05, 0.03, 0.08, 0.75), 1.0)
	wisp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var ring := _pivot(self, Vector3(0, 1.4, 0))
	for i in 6:
		var a := TAU * float(i) / 6.0
		_part(ring, _sphere(0.22 + 0.06 * float(i % 3)), wisp,
			Vector3(sin(a) * 1.4, 0.35 * sin(a * 2.0), cos(a) * 1.4), Vector3.ZERO, Vector3(1.6, 0.7, 1.0))
	_orbits.append(ring)
	scale = Vector3.ONE * 1.15

## LE REFLET (boss du monde nocturne, tout monde) — NEXT Phase 1. C'est TOI, corrompu : le modèle
## du héros de ta classe, agrandi à taille de boss, teinté de violet sombre, yeux/arme luisants,
## cercle de corruption au sol. (Même principe que le 2D : sprite de ta classe + teinte.)
func _build_reflection(cls: int) -> void:
	_build_hero(cls)
	_recolor(func(m: StandardMaterial3D):
		# Énergie d'émission = 1.0 PAR DÉFAUT même émission coupée : seule une pièce réellement
		# lumineuse (yeux, orbe, lame) garde une lueur forte.
		var glow := m.emission_enabled and m.emission_energy_multiplier >= 1.0
		m.albedo_color = m.albedo_color.lerp(Color(0.2, 0.08, 0.3), 0.65)
		m.emission_enabled = true
		if glow:
			m.emission = Color(0.75, 0.3, 1.0)
		else:
			m.emission = Color(0.3, 0.08, 0.45)
			m.emission_energy_multiplier = 0.4)
	_rune = _part(self, _torus_flat(0.62, 0.68), _emissive(Color(0.7, 0.25, 1.0), 1.4),
		Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1, 0.05, 1))
	scale = Vector3.ONE * 1.8
	if _dome == null:
		_dome = _make_dome(Color(0.7, 0.3, 1.0), 0.9, 0.8)

## Applique `fn` UNE fois à chaque matériau du modèle (matériaux partagés dédoublonnés).
func _recolor(fn: Callable) -> void:
	var seen := {}
	var stack: Array = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D and n.material_override is StandardMaterial3D and not seen.has(n.material_override):
			seen[n.material_override] = true
			fn.call(n.material_override)
	# Les matériaux « chair » sont repeints chaque image depuis _base_cols (flash / désespoir) :
	# la nouvelle teinte doit devenir leur base, sinon elle serait effacée à l'image suivante.
	for i in _mats.size():
		_base_cols[i] = _mats[i].albedo_color

## Créateur, SECONDE FORME (« Forme Finale ») : la simulation le relève à pleins PV, ×1.6 et teinté
## magenta ; le modèle 3D se transforme en place (pas de reconstruction, pas de saut visuel).
func _become_final() -> void:
	_final = true
	_recolor(func(m: StandardMaterial3D):
		var glow := m.emission_enabled and m.emission_energy_multiplier >= 1.0
		m.albedo_color = m.albedo_color * Color(1.0, 0.6, 1.0)
		m.emission_enabled = true
		if glow:      # auréole, rayons, paume : virent au magenta
			m.emission = Color(1.0, 0.35, 0.9)
		else:         # corps : or rosé, lueur discrète
			m.emission = m.emission.lerp(Color(0.6, 0.15, 0.5), 0.6)
			m.emission_energy_multiplier = minf(m.emission_energy_multiplier, 0.5))
	var tw := create_tween()
	tw.tween_property(self, "scale", scale * 1.6, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flash = 0.3

## Anneau plat au sol (cercle runique).
func _torus_flat(r_in: float, r_out: float) -> TorusMesh:
	var t := TorusMesh.new(); t.inner_radius = r_in; t.outer_radius = r_out; t.rings = 40
	return t

## Dôme de GARDE (miroir du halo 2D), teinté par boss.
func _make_dome(col: Color, radius: float, y: float) -> MeshInstance3D:
	var dm := StandardMaterial3D.new()
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(col.r, col.g, col.b, 0.0)
	dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var d := _part(self, _sphere(radius), dm, Vector3(0, y, 0))
	d.visible = false
	return d

## Héros : silhouette commune, tenue/arme selon la classe (couleurs reprises des icônes de classe).
func _build_hero(cls: int) -> void:
	_height = 1.5
	var palette := [Color(0.55, 0.6, 0.7), Color(0.25, 0.22, 0.3), Color(0.3, 0.35, 0.8),
		Color(0.7, 0.25, 0.2), Color(0.3, 0.55, 0.3), Color(0.9, 0.85, 0.6)]
	var col: Color = palette[clampi(cls, 0, palette.size() - 1)]
	var cloth := _mat(col, 0.7, 0.2 if cls in [0, 5] else 0.0, true)
	var skin := _mat(Color(0.93, 0.78, 0.65), 0.8, 0.0, true)
	var dark := _mat(col.darkened(0.45), 0.8)
	var steel := _mat(Color(0.8, 0.82, 0.88), 0.35, 0.5)
	_body = _pivot(self, Vector3.ZERO)
	for sx in [-0.14, 0.14]:
		var hip := _pivot(_body, Vector3(sx, 0.55, 0))
		_part(hip, _capsule(0.1, 0.55), dark, Vector3(0, -0.27, 0))
		_legs.append(hip)
	var torso := _pivot(_body, Vector3(0, 0.88, 0))
	_part(torso, _box(Vector3(0.46, 0.5, 0.28)), cloth, Vector3.ZERO)
	_head = _pivot(torso, Vector3(0, 0.42, 0))
	_part(_head, _sphere(0.19), skin, Vector3.ZERO)
	match cls:
		0, 5:   # heaume
			_part(_head, _cyl(0.21, 0.21, 0.22), steel, Vector3(0, 0.06, 0))
		1, 4:   # capuche
			_part(_head, _cyl(0.06, 0.24, 0.34), dark, Vector3(0, 0.12, -0.03))
		2:      # chapeau pointu
			_part(_head, _cyl(0.0, 0.25, 0.5), cloth, Vector3(0, 0.3, 0))
		3:      # crinière
			_part(_head, _sphere(0.22), _mat(Color(0.55, 0.25, 0.1)), Vector3(0, 0.07, -0.06))
	_arm_l = _pivot(torso, Vector3(-0.3, 0.18, 0))
	_part(_arm_l, _capsule(0.08, 0.5), cloth, Vector3(0, -0.22, 0))
	_arm_r = _pivot(torso, Vector3(0.3, 0.18, 0))
	_part(_arm_r, _capsule(0.08, 0.5), cloth, Vector3(0, -0.22, 0))
	_weapon = _pivot(_arm_r, Vector3(0, -0.46, 0.05))
	match cls:
		2:      # bâton + orbe
			_part(_weapon, _cyl(0.03, 0.03, 1.1), _mat(Color(0.4, 0.28, 0.16)), Vector3(0, 0.2, 0))
			_part(_weapon, _sphere(0.1), _emissive(Color(0.5, 0.7, 1.0)), Vector3(0, 0.78, 0))
		4:      # arc
			var tor := TorusMesh.new(); tor.inner_radius = 0.38; tor.outer_radius = 0.42
			_part(_weapon, tor, _mat(Color(0.45, 0.3, 0.15)), Vector3(0, 0, 0.1), Vector3(0, 0, PI * 0.5), Vector3(1, 1, 0.5))
		_:      # lame
			_part(_weapon, _box(Vector3(0.07, 0.08, 0.8)), steel, Vector3(0, 0, 0.42))
			_part(_weapon, _box(Vector3(0.28, 0.06, 0.06)), dark, Vector3(0, 0, 0.04))

## Sbires (convoqués par le boss) : silhouettes par type, cohérentes avec leurs sprites OG.
func _build_minion(t: int) -> void:
	_body = _pivot(self, Vector3.ZERO)
	match t:
		3:      # œil volant
			_height = 1.4
			var eye := _part(_body, _sphere(0.32), _mat(Color(0.95, 0.92, 0.88), 0.5, 0.0, true), Vector3(0, 1.2, 0))
			_eye_mat = _emissive(Color(0.95, 0.2, 0.15), 2.0)
			_part(eye, _sphere(0.13), _eye_mat, Vector3(0, 0, 0.26))
		4, 5:   # champignon
			_height = 1.0 if t == 4 else 0.6
			var s := 1.0 if t == 4 else 0.6
			_part(_body, _cyl(0.16 * s, 0.22 * s, 0.6 * s), _mat(Color(0.9, 0.86, 0.75), 0.8, 0.0, true), Vector3(0, 0.3 * s, 0))
			_part(_body, _sphere(0.42 * s), _mat(Color(0.75, 0.2, 0.25), 0.7, 0.0, true), Vector3(0, 0.7 * s, 0), Vector3.ZERO, Vector3(1, 0.6, 1))
		_:      # humanoïde : gobelin / squelette / lanceurs
			_height = 1.2
			var c := Color(0.36, 0.58, 0.24) if t == 0 else (Color(0.86, 0.84, 0.76) if t in [1, 2] else Color(0.35, 0.2, 0.4))
			var m := _mat(c, 0.75, 0.0, true)
			for sx in [-0.1, 0.1]:
				var hip := _pivot(_body, Vector3(sx, 0.42, 0))
				_part(hip, _capsule(0.07, 0.42), m, Vector3(0, -0.2, 0))
				_legs.append(hip)
			_part(_body, _box(Vector3(0.36, 0.4, 0.22)), m, Vector3(0, 0.66, 0))
			_head = _pivot(_body, Vector3(0, 0.98, 0))
			_part(_head, _sphere(0.17), m, Vector3.ZERO)
			_eye_mat = _emissive(Color(1.0, 0.8, 0.2) if t == 0 else Color(0.4, 0.8, 1.0), 1.8)
			_part(_head, _sphere(0.035), _eye_mat, Vector3(-0.06, 0.02, 0.15))
			_part(_head, _sphere(0.035), _eye_mat, Vector3(0.06, 0.02, 0.15))

## Projectiles : héros (orbe arcane / flèche / critique doré), ennemis (éclair rouge / poison),
## et un projectile PROPRE à chaque boss (étiquette visuelle « boss_style » posée par Boss._fire).
## Le pivot _spin porte la rotation propre (pierre qui roule, éclat qui vrille…).
func _build_projectile(e: Dictionary) -> void:
	_height = 0.0
	_spin = _pivot(self, Vector3(0, 0.8, 0))
	var friendly: bool = e.get("friendly", false)
	if friendly:
		if e.get("arrow", false):
			_part(_spin, _cyl(0.025, 0.025, 0.7), _mat(Color(0.5, 0.36, 0.22)), Vector3.ZERO, Vector3(PI / 2, 0, 0))
			_part(_spin, _cyl(0.0, 0.06, 0.16), _mat(Color(0.75, 0.75, 0.8), 0.4, 0.7), Vector3(0, 0, 0.42), Vector3(PI / 2, 0, 0))
			_part(_spin, _prism(Vector3(0.12, 0.14, 0.02)), _mat(Color(0.85, 0.85, 0.82)), Vector3(0, 0, -0.32), Vector3(-PI / 2, 0, 0))
			_spin_axis = Vector3.ZERO
		else:
			var col := Color(1.0, 0.72, 0.28) if e.get("crit", false) else (Color(0.55, 1.0, 0.5) if e.get("poison", false) else Color(0.6, 0.78, 1.0))
			_part(_spin, _sphere(0.13), _emissive(col, 3.0), Vector3.ZERO)
			_part(_spin, _sphere(0.2), _halo_mat(col), Vector3.ZERO)
		return
	match int(e.get("style", -1)):
		0:   # Roi Gobelin : os / caillou qui tournoie
			_part(_spin, _box(Vector3(0.26, 0.12, 0.12)), _mat(Color(0.85, 0.8, 0.66), 0.7), Vector3.ZERO)
			_part(_spin, _sphere(0.08), _mat(Color(0.85, 0.8, 0.66), 0.7), Vector3(0.14, 0, 0))
			_part(_spin, _sphere(0.08), _mat(Color(0.85, 0.8, 0.66), 0.7), Vector3(-0.14, 0, 0))
			_spin_axis = Vector3(0, 1, 0.4) * 9.0
		1:   # Roi Liche : éclat de glace effilé
			_part(_spin, _cyl(0.0, 0.09, 0.5), _emissive(Color(0.5, 0.9, 1.0), 2.2), Vector3(0, 0, 0.1), Vector3(PI / 2, 0, 0))
			_part(_spin, _halo_mat_sphere(0.18, Color(0.5, 0.85, 1.0)), null, Vector3.ZERO)
			_spin_axis = Vector3(0, 0, 1) * 6.0
		2:   # Reine Démoniaque : boule de feu (cœur blanc, flamme orange)
			_part(_spin, _sphere(0.09), _emissive(Color(1.0, 0.95, 0.7), 4.0), Vector3.ZERO)
			_part(_spin, _sphere(0.17), _halo_mat(Color(1.0, 0.45, 0.1)), Vector3.ZERO)
			_part(_spin, _cyl(0.0, 0.13, 0.35), _halo_mat(Color(1.0, 0.3, 0.05)), Vector3(0, 0, -0.2), Vector3(-PI / 2, 0, 0))
			_spin_axis = Vector3(0, 0, 1) * 4.0
		3:   # Roi Golem : bloc de roche aux fissures de lave
			_part(_spin, _box(Vector3(0.26, 0.22, 0.24)), _mat(Color(0.42, 0.4, 0.37), 0.95), Vector3.ZERO, Vector3(0.3, 0.5, 0.2))
			_part(_spin, _box(Vector3(0.28, 0.03, 0.03)), _emissive(Color(1.0, 0.5, 0.12), 2.0), Vector3(0, 0.02, 0.12), Vector3(0, 0, 0.6))
			_spin_axis = Vector3(1, 0, 0) * 7.0
		4:   # Aetherax : étoile violette cerclée (la boucle)
			_part(_spin, _sphere(0.1), _emissive(Color(0.85, 0.75, 1.0), 3.5), Vector3.ZERO)
			var t := TorusMesh.new(); t.inner_radius = 0.17; t.outer_radius = 0.2; t.rings = 20
			_part(_spin, t, _emissive(Color(0.55, 0.4, 1.0), 2.0), Vector3.ZERO, Vector3(PI / 2, 0, 0))
			_spin_axis = Vector3(0, 0, 1) * 5.0
		5:   # Le Créateur : lance de lumière dorée
			_part(_spin, _capsule(0.05, 0.55), _emissive(Color(1.0, 0.88, 0.45), 3.0), Vector3.ZERO, Vector3(PI / 2, 0, 0))
			_part(_spin, _halo_mat_sphere(0.16, Color(1.0, 0.85, 0.4)), null, Vector3(0, 0, 0.15))
			_spin_axis = Vector3.ZERO
		6:   # L'Ombre Primordiale : orbe de nuit au liseré violet
			_part(_spin, _sphere(0.13), _mat(Color(0.04, 0.02, 0.06), 1.0), Vector3.ZERO)
			_part(_spin, _sphere(0.19), _halo_mat(Color(0.6, 0.2, 1.0)), Vector3.ZERO)
			_spin_axis = Vector3.ZERO
		7:   # Le Reflet : ton propre tir, corrompu
			_part(_spin, _sphere(0.12), _emissive(Color(0.75, 0.3, 1.0), 3.0), Vector3.ZERO)
			_part(_spin, _sphere(0.19), _halo_mat(Color(0.35, 0.05, 0.5)), Vector3.ZERO)
			_spin_axis = Vector3.ZERO
		_:   # ennemis ordinaires : éclair rouge / poison vert
			var col := Color(0.55, 1.0, 0.45) if e.get("poison", false) else Color(1.0, 0.42, 0.34)
			_part(_spin, _sphere(0.12), _emissive(col, 3.0), Vector3.ZERO)
			_part(_spin, _sphere(0.18), _halo_mat(col), Vector3.ZERO)
			_spin_axis = Vector3.ZERO
	# Tirs hostiles un peu plus gros qu'en 2D : en 3D vue de 3/4 ils doivent rester lisibles pour l'esquive.
	_spin.scale = Vector3.ONE * 1.3

## Halo additif translucide (lueur autour d'un projectile, sans lumière dynamique : coût nul mobile).
func _halo_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(col.r, col.g, col.b, 0.45)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## Sphère-halo prête à poser (mesh + matériau intégré) : _part(_spin, _halo_mat_sphere(...), null, …).
func _halo_mat_sphere(r: float, col: Color) -> SphereMesh:
	var s := _sphere(r)
	s.material = _halo_mat(col)
	return s

# ------------------------------------------------------------------ animation
func apply(e: Dictionary, delta: float) -> void:
	_t += delta
	var target: Vector3 = Bridge.to_3d(e.pos)
	if _prev_pos == Vector3.INF:
		position = target
		_prev_pos = target
	# Lissage léger (la simulation est la vérité ; on évite juste le crénelage de 60 Hz physique).
	position = position.lerp(target, clampf(delta * 18.0, 0.0, 1.0))
	var vel := (target - _prev_pos) / maxf(delta, 0.001)
	_prev_pos = target
	_speed = lerpf(_speed, Vector2(vel.x, vel.z).length(), clampf(delta * 8.0, 0.0, 1.0))
	if kind == "proj":
		var d: Vector2 = e.get("dir", Vector2.RIGHT)
		rotation.y = atan2(d.x, d.y)
		if _spin and _spin_axis != Vector3.ZERO:
			_spin.rotation += _spin_axis * delta
		return
	if Vector2(vel.x, vel.z).length() > 0.4:
		_yaw = lerp_angle(_yaw, atan2(vel.x, vel.z), clampf(delta * 10.0, 0.0, 1.0))
	rotation.y = _yaw
	# Coup reçu -> flash clair bref.
	var hp: float = e.get("hp", 1.0)
	if hp < _last_hp - 0.001:
		_flash = 0.12
	_last_hp = hp
	var hpv: int = int(e.get("hpv", -1))
	if _last_hpv >= 0 and hpv >= 0 and hpv < _last_hpv:
		_damage_popup(_last_hpv - hpv)
	_last_hpv = hpv
	_flash = maxf(0.0, _flash - delta)
	if not _final and bool(e.get("final", false)):
		_become_final()
	var desperate: bool = e.get("desperate", false)
	_desp_w = move_toward(_desp_w, 1.0 if desperate else 0.0, delta * 2.0)
	for i in _mats.size():
		var base: Color = _base_cols[i]
		var c := base.lerp(Color(0.85, 0.22, 0.18), _desp_w * 0.55)
		if _flash > 0.0:
			c = c.lerp(Color.WHITE, 0.75)
		_mats[i].albedo_color = c
	if _eye_mat:
		_eye_mat.emission_energy_multiplier = 2.5 + _desp_w * 4.0
	# Attaque : cycle armé -> frappe -> retour.
	var attacking: bool = e.get("attacking", false)
	if attacking and _atk <= 0.0:
		_atk = 0.001
	if _atk > 0.0:
		_atk += delta * (2.4 if kind == "boss" else 5.0) * (1.0 + _desp_w * 0.6)
		if _atk >= 1.0:
			_atk = 0.0
	var guard: bool = e.get("guard", false)
	_guard_w = move_toward(_guard_w, 1.0 if guard else 0.0, delta * 5.0)
	_intro_w = move_toward(_intro_w, 1.0 if e.get("intro", false) else 0.0, delta * 3.0)
	_animate_rig(delta)
	if _dome:
		_dome.visible = _guard_w > 0.01
		var dm: StandardMaterial3D = _dome.material_override
		dm.albedo_color.a = 0.22 * _guard_w * (0.8 + 0.2 * sin(_t * 9.0))
		_dome.scale = Vector3.ONE * (0.9 + 0.1 * _guard_w)
	if bool(e.get("dead", false)):
		_body.rotation.x = lerpf(_body.rotation.x, -PI * 0.5, clampf(delta * 6.0, 0.0, 1.0))

func _animate_rig(_delta: float) -> void:
	if _body == null:
		return
	var walk := clampf(_speed / 3.5, 0.0, 1.0)
	var spd_mul := 1.0 + _desp_w * 0.5
	var cyc := _t * (4.5 if _heavy else 9.0) * spd_mul   # golem : pas lents et lourds
	var swing := sin(cyc) * 0.7 * walk
	for i in _legs.size():
		_legs[i].rotation.x = swing * (1.0 if i == 0 else -1.0)
	var breathe := sin(_t * 2.2) * 0.025
	_body.position.y = absf(sin(cyc)) * 0.08 * walk + breathe * _height * 0.3
	# Œil volant / liche : flottement.
	if (kind == "enemy" and _legs.is_empty()) or _hover:
		_body.position.y = sin(_t * (3.0 if kind == "enemy" else 1.6)) * (0.12 if kind == "enemy" else 0.18) + (0.25 if _hover else 0.0)
		if _hover:
			_body.rotation.z = sin(_t * 1.1) * 0.04 * (1.0 + _desp_w)
	if _heavy:
		_body.position.y += absf(sin(cyc)) * 0.1 * walk      # chaque pas « tombe »
		_body.rotation.z = sin(cyc) * 0.05 * walk            # balancement d'épaules
	for i in _wings.size():
		# Battement : lent au repos, ample en attaque/désespoir ; ailes repliées pendant la garde.
		var amp := 0.25 + 0.25 * _desp_w + (0.3 if _atk > 0.0 else 0.0)
		var flap := sin(_t * (2.2 + 3.0 * _desp_w)) * amp
		var side := -1.0 if i == 0 else 1.0
		_wings[i].rotation.y = side * (flap - 0.9 * _guard_w)
		_wings[i].rotation.z = side * 0.15 * sin(_t * 2.2)
	for o in _orbits:
		# La boucle tourne sans fin ; s'emballe en attaque et en désespoir.
		var spd := _delta * (0.9 + 2.2 * _desp_w + (1.5 if _atk > 0.0 else 0.0))
		if o.has_meta("spin_z"):
			o.rotation.z += spd * 0.5     # auréole : tourne dans son plan
		else:
			o.rotation.y += spd
	if _crack_mat:
		_crack_mat.emission_energy_multiplier = 1.2 + 3.5 * _desp_w + 0.6 * sin(_t * 3.0) * (0.3 + _desp_w)
	if _rune:
		_rune.rotation.y += _delta * (0.6 + 1.8 * _desp_w)
		var rm: StandardMaterial3D = _rune.material_override
		rm.emission_energy_multiplier = 1.4 + 2.5 * _desp_w + 1.5 * (1.0 if _atk > 0.0 else 0.0)
	if _head:
		_head.rotation.y = sin(_t * 0.9) * 0.15 * (1.0 - walk)
		_head.rotation.x = -0.25 * _intro_w      # intro : tête relevée (rugissement)
	if _arm_l and _arm_r:
		var arm_walk := -swing * 0.6
		_arm_l.rotation.x = arm_walk
		_arm_r.rotation.x = -arm_walk
		_arm_l.rotation.z = 0.0
		_arm_r.rotation.z = 0.0
		# Frappe : armer (bras levé derrière) puis abattre devant.
		if _atk > 0.0:
			var a: float = _atk
			var raise_amt := -2.6 * smoothstep(0.0, 0.45, a)
			var slam := 3.4 * smoothstep(0.45, 0.62, a) * (1.0 - smoothstep(0.75, 1.0, a))
			_arm_r.rotation.x = raise_amt + slam
			_body.rotation.x = 0.18 * smoothstep(0.45, 0.62, a) * (1.0 - smoothstep(0.75, 1.0, a))
		else:
			_body.rotation.x = lerpf(_body.rotation.x, 0.0, 0.2)
		# Garde : bras croisés devant, posture basse.
		if _guard_w > 0.0:
			_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -1.3, _guard_w)
			_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -1.3, _guard_w)
			_arm_l.rotation.z = -0.6 * _guard_w
			_arm_r.rotation.z = 0.6 * _guard_w
			_body.position.y -= 0.12 * _guard_w
		if _intro_w > 0.0:
			_arm_l.rotation.z = lerpf(_arm_l.rotation.z, 1.2, _intro_w)
			_arm_r.rotation.z = lerpf(_arm_r.rotation.z, -1.2, _intro_w)

## Chiffre de dégâts 3D (équivalent du popup OG, masqué avec la 2D) : toujours face caméra,
## contour sombre, monte et s'efface. Rouge = le héros est touché ; or = gros coup sur un ennemi.
func _damage_popup(amount: int) -> void:
	if not GameData.damage_numbers or amount <= 0 or get_parent() == null:
		return
	var l := Label3D.new()
	l.text = str(amount)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0011        # (PB8) taille proche du chiffre OG (0,0022 = ~12 % de l'écran, masquait la barre de boss)
	l.font_size = 40 if amount < 50 else 54
	l.outline_size = 10
	l.outline_modulate = Color(0.05, 0.03, 0.05, 0.9)
	l.modulate = Color(1.0, 0.35, 0.3) if kind == "player" else (Color(1.0, 0.85, 0.35) if amount >= 50 else Color(1, 1, 1))
	var start := position + Vector3(randf_range(-0.3, 0.3), _height * scale.y + 0.3, 0.0)
	l.position = start
	get_parent().add_child(l)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position", start + Vector3(0, 1.1, 0), 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.25)
	tw.chain().tween_callback(l.queue_free)

## Disparition (mort / sortie de la simulation) : l'acteur s'affaisse et s'efface, puis se libère.
func vanish() -> void:
	if not alive:
		return
	alive = false
	var tw := create_tween()
	tw.tween_property(self, "scale", scale * Vector3(1.0, 0.05, 1.0) if kind != "proj" else Vector3.ZERO, 0.35 if kind != "proj" else 0.08)
	tw.tween_callback(queue_free)
