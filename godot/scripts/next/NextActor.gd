extends Node3D
## Acteur 3D du NEXT Mode : modèle low-poly PROCÉDURAL original (primitives Godot, aucun asset
## externe) + animation procédurale pilotée UNIQUEMENT par l'instantané du pont (NextBridge).
## Un acteur ne décide rien : il interprète l'état de la simulation 2D (position, PV, garde,
## désespoir, attaque…) pour l'afficher. Supprimer NEXT ne change donc rien au jeu.

const Bridge := preload("res://scripts/next/NextBridge.gd")
const Kit := preload("res://scripts/next/NextKit.gd")
const Fx := preload("res://scripts/next/NextFx.gd")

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
var _hand_l: Node3D
var _offhand: Node3D = null      # arme trouvée tenue en main gauche
var _wpn := 0                    # arme trouvée équipée (0 = arme de classe)
var _atk_seen := -1              # dernier coup de mêlée animé (Player.attack_id)
var _was_attacking := false
var _shot_len := 0.5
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
var _torso: Node3D = null
var _knees: Array = []
var _elbows: Array = []
var _capes: Array = []           # pans souples (cape, écharpe)
var _style := ""                 # famille d'animation d'attaque (cf. _attack_pose)
var _hunch := 0.0                # dos voûté (radians)
var _hop := false                # se déplace par bonds
var _aura_col := Color(1, 0.6, 0.3)
var _phase := 1
var _aura: CPUParticles3D = null
var _roar := 0.0                 # rugissement de changement de phase (s)
var _hurt := 0.0                 # recul au coup reçu
var _cast := 0.0                 # geste d'incantation / objet utilisé
var _last_item_cd := 0.0
var _struck := false             # l'instant d'impact de l'attaque en cours a été joué
var _combo := 0                  # alterne les coups (droite / gauche)
var _aim := Vector2.ZERO         # direction d'attaque imposée (visée du héros, cible du monstre)
var _aim_t := 0.0
var _dying := false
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
			else:
				load("res://scripts/next/NextBosses.gd").build(a, int(snap_ent.get("world", 0)))
		"player":
			load("res://scripts/next/NextHeroes.gd").build(a, int(snap_ent.get("cls", 0)), int(snap_ent.get("weapon", 0)))
		"enemy":
			load("res://scripts/next/NextFoes.gd").build(a, int(snap_ent.get("type", 0)), bool(snap_ent.get("elite", false)))
		"proj":
			a._build_projectile(snap_ent)
	if a.kind != "proj":
		Kit.bake(a)            # pièces fusionnées par pivot : ~4× moins d'appels de dessin
	return a

func _mat(col: Color, rough := 0.8, metal := 0.0, flesh := false, grain := "skin") -> StandardMaterial3D:
	var m := Kit.mat(col, grain, rough, metal, 1.4 if kind != "boss" else 0.8)
	m.rim_enabled = true              # liseré de lumière : détache la silhouette du décor
	m.rim = 0.35
	m.rim_tint = 0.5
	if kind != "proj":
		m.next_pass = Kit.outline()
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

## LE REFLET (boss du monde nocturne, tout monde) — NEXT Phase 1. C'est TOI, corrompu : le modèle
## du héros de ta classe, agrandi à taille de boss, teinté de violet sombre, yeux/arme luisants,
## cercle de corruption au sol. (Même principe que le 2D : sprite de ta classe + teinte.)
func _build_reflection(cls: int) -> void:
	load("res://scripts/next/NextHeroes.gd").build(self, cls)
	_aura_col = Color(0.75, 0.3, 1.0)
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
		if not (n is MeshInstance3D) or n.mesh == null:
			continue
		var list: Array = [n.material_override] if n.material_override != null else []
		if list.is_empty():
			for i in n.mesh.get_surface_count():
				list.append(n.mesh.surface_get_material(i))
		for m in list:
			if m is StandardMaterial3D and not seen.has(m):
				seen[m] = true
				fn.call(m)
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

## Projectiles : héros (orbe arcane / flèche / critique doré), ennemis (éclair rouge / poison),
## et un projectile PROPRE à chaque boss (étiquette visuelle « boss_style » posée par Boss._fire).
## Le pivot _spin porte la rotation propre (pierre qui roule, éclat qui vrille…).
func _build_projectile(e: Dictionary) -> void:
	_height = 0.0
	_spin = _pivot(self, Vector3(0, 0.8, 0))
	var friendly: bool = e.get("friendly", false)
	if friendly:
		var w := int(e.get("wpn", 0))
		var crit: bool = e.get("crit", false)
		if w == 1:            # tromblon : mitraille incandescente
			var c1 := Color(1.0, 0.85, 0.35) if crit else Color(1.0, 0.5, 0.15)
			for i in 4:
				var off := Vector3(sin(i * 2.1) * 0.09, cos(i * 3.3) * 0.07, -0.08 * i)
				_part(_spin, _sphere(0.06), _emissive(c1, 3.0), off)
			_part(_spin, _cyl(0.0, 0.11, 0.4), _halo_mat(c1), Vector3(0, 0, -0.28), Vector3(-PI / 2, 0, 0))
			_spin_axis = Vector3(0, 0, 1) * 8.0
		elif w == 2:          # sceptre laser : trait de lumière
			var c2 := Color(1.0, 0.85, 0.35) if crit else Color(1.0, 0.2, 0.35)
			_part(_spin, _capsule(0.035, 1.3), _emissive(Color(1.0, 0.85, 0.88), 3.5), Vector3.ZERO, Vector3(PI / 2, 0, 0))
			_part(_spin, _capsule(0.09, 1.4), _halo_mat(c2), Vector3.ZERO, Vector3(PI / 2, 0, 0))
		elif w == 3:          # boomerang qui tournoie à plat
			var wd := _mat(Color(0.5, 0.32, 0.16), 0.8, 0.0, false, "wood")
			var st := _mat(Color(1.0, 0.8, 0.35) if crit else Color(0.8, 0.83, 0.9), 0.3, 0.7, false, "metal")
			for k in [-1.0, 1.0]:
				_part(_spin, _box(Vector3(0.11, 0.05, 0.42)), wd, Vector3(0.13 * k, 0, 0.0), Vector3(0, 0.65 * k, 0))
				_part(_spin, _box(Vector3(0.12, 0.06, 0.1)), st, Vector3(0.25 * k, 0, 0.16), Vector3(0, 0.65 * k, 0))
			_part(_spin, _torus_flat(0.3, 0.34), _halo_mat(Color(1.0, 0.85, 0.5)), Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.2, 1))
			_spin_axis = Vector3(0, 1, 0) * 16.0
		elif w == 4:          # perceur : lance d'énergie vrillée
			var c4 := Color(1.0, 0.85, 0.35) if crit else Color(0.35, 1.0, 0.8)
			_part(_spin, _cyl(0.0, 0.09, 0.5, 4), _emissive(c4, 2.6), Vector3(0, 0, 0.4), Vector3(PI / 2, 0, 0))
			_part(_spin, _cyl(0.025, 0.03, 0.8, 8), _mat(Color(0.3, 0.32, 0.36), 0.4, 0.6, false, "metal"), Vector3(0, 0, -0.2), Vector3(PI / 2, 0, 0))
			for i in 3:
				_part(_spin, _torus_flat(0.1 + 0.03 * i, 0.12 + 0.03 * i), _halo_mat(c4), Vector3(0, 0, 0.2 - 0.25 * i), Vector3(PI / 2, 0, 0))
			_spin_axis = Vector3(0, 0, 1) * 10.0
		elif e.get("arrow", false):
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
	_aim_t = maxf(0.0, _aim_t - delta)
	var moving := Vector2(vel.x, vel.z).length() > 0.4
	var dead: bool = e.get("dead", false) or e.get("downed", false)
	if _aim_t > 0.0 and _aim != Vector2.ZERO:            # pendant l'attaque : face à la cible
		_yaw = lerp_angle(_yaw, atan2(_aim.x, _aim.y), clampf(delta * 20.0, 0.0, 1.0))
	elif moving and not dead:
		_yaw = lerp_angle(_yaw, atan2(vel.x, vel.z), clampf(delta * 10.0, 0.0, 1.0))
	elif e.get("look", Vector2.ZERO) != Vector2.ZERO:    # à l'arrêt : regarde le héros le plus proche
		var lk: Vector2 = e.look
		_yaw = lerp_angle(_yaw, atan2(lk.x, lk.y), clampf(delta * 5.0, 0.0, 1.0))
	rotation.y = _yaw
	# Coup reçu -> flash clair, recul, éclats.
	_last_hp = e.get("hp", 1.0)
	var hpv: int = int(e.get("hpv", -1))
	if _last_hpv >= 0 and hpv >= 0 and hpv < _last_hpv:
		_flash = 0.12
		_hurt = 0.22
		_damage_popup(_last_hpv - hpv)
		var hit_col := Color(0.9, 0.12, 0.1) if kind == "player" else (_aura_col if kind == "boss" else Color(1.0, 0.75, 0.4))
		Fx.burst(get_parent(), position + Vector3(0, _height * scale.y * 0.55, 0), hit_col, 8 if kind != "boss" else 5, 3.5, 0.35, 0.07)
	_last_hpv = hpv
	_flash = maxf(0.0, _flash - delta)
	_hurt = maxf(0.0, _hurt - delta)
	_roar = maxf(0.0, _roar - delta)
	_cast = maxf(0.0, _cast - delta)
	if not _final and bool(e.get("final", false)):
		_become_final()
	if kind == "boss":
		_set_phase(int(e.get("phase", 1)))
	# Objet actif utilisé (recharge qui repart) -> geste d'incantation + onde.
	var icd: float = e.get("item_cd", 0.0)
	if icd > _last_item_cd + 1.0:
		_cast = 0.5
		Fx.ring(get_parent(), position, Color(0.6, 0.85, 1.0), 1.6, 0.45)
	_last_item_cd = icd
	var desperate: bool = e.get("desperate", false)
	_desp_w = move_toward(_desp_w, 1.0 if desperate else 0.0, delta * 2.0)
	var immune: bool = e.get("shift", false)             # transition de phase : invulnérable
	var exposed: bool = e.get("exposed", false)          # ouverture : dégâts bonus
	for i in _mats.size():
		var c: Color = (_base_cols[i] as Color).lerp(Color(0.85, 0.22, 0.18), _desp_w * 0.4)
		if immune:
			c = c.lerp(_aura_col, 0.45 + 0.25 * sin(_t * 22.0))
		elif exposed:
			c = c.lerp(Color(0.45, 0.75, 1.0), 0.3 + 0.2 * sin(_t * 10.0))
		if _flash > 0.0:
			c = c.lerp(Color(1.6, 1.5, 1.4), 0.75)
		_mats[i].albedo_color = c
	if _eye_mat:
		_eye_mat.emission_energy_multiplier = 2.5 + _desp_w * 4.0 + (3.0 if _atk > 0.0 else 0.0)
	# Héros : un geste par VRAI coup (Player.attack_id), étalé sur toute sa recharge.
	if kind == "player" and e.has("atk_n"):
		_shot_len = float(e.get("shot_len", 0.5))
		var an: int = e.atk_n
		if _atk_seen >= 0 and an != _atk_seen and not dead:
			hero_act(HeroMoves.melee(_style, _combo), float(e.get("atk_len", 0.5)))
			_combo += 1
		_atk_seen = an
		if dead:
			_act_t = 0.0
	# Boss : l'attaque annoncée par la simulation joue SON geste (NextBossMoves).
	if kind == "boss" and e.has("act_n"):
		var n: int = e.act_n
		if _act_n >= 0 and n != _act_n:
			_play_act(e)
		_act_n = n
	if _act_t > 0.0:
		_act_t += delta / float(_move.dur)
		if not _act_hit and _act_t >= float(_move.hit):
			_act_hit = true
			if kind == "player":
				_hero_impact()
			else:
				_act_impact(str(_move.fx))
		if _act_t >= 1.0:
			_act_t = 0.0
	if _offhand and _wpn == 3:             # boomerang : absent de la main tant qu'il vole
		_offhand.visible = not (_act_t > 0.18 and _act_t < 0.8 and str(_move.get("fx", "")) == "throw")
	# Attaque (monstres) : armement -> frappe -> retour, UNE fois par attaque.
	var att := bool(e.get("attacking", false))
	if kind == "enemy" and att and not _was_attacking and _atk <= 0.0:
		strike(Vector2.ZERO)
	_was_attacking = att
	if _atk > 0.0:
		_atk += delta * (1.6 if kind == "boss" else 2.0)
		if _atk >= 0.5 and not _struck:
			_struck = true
			_impact()
		if _atk >= 1.0:
			_atk = 0.0
	_guard_w = move_toward(_guard_w, 1.0 if e.get("guard", false) else 0.0, delta * 5.0)
	_intro_w = move_toward(_intro_w, 1.0 if (e.get("intro", false) or _roar > 0.0) else 0.0, delta * 4.0)
	_stun_w = move_toward(_stun_w, 1.0 if exposed and _act_t <= 0.0 else 0.0, delta * 4.0)
	_animate_rig(delta, bool(e.get("dashing", false)))
	if _dome:
		_dome.visible = _guard_w > 0.01
		var dm: StandardMaterial3D = _dome.material_override
		dm.albedo_color.a = 0.2 * _guard_w * (0.8 + 0.2 * sin(_t * 9.0))
		_dome.scale = Vector3.ONE * (0.9 + 0.1 * _guard_w)
	_fall_w = move_toward(_fall_w, 1.0 if dead else 0.0, delta * 2.6)
	if _fall_w > 0.0 and _body:
		var f := 1.0 - pow(1.0 - _fall_w, 3.0)
		_body.rotation.x = lerpf(_body.rotation.x, -PI * 0.5, f)
		_body.position.y = lerpf(_body.position.y, 0.22, f)

var _stun_w := 0.0
var _fall_w := 0.0

## Déclenche l'animation d'attaque ; `dir` (px) oriente le personnage (visée, tir détecté…).
func strike(dir: Vector2) -> void:
	if kind == "boss" and _act_t > 0.0:
		return                      # un geste de boss est déjà en cours
	if dir != Vector2.ZERO:
		_aim = dir
		_aim_t = 0.35
	if kind == "player":            # tir : une seule fois par salve (plusieurs projectiles)
		if _act_t <= 0.0 or _act_t > 0.3 or not bool(_move.get("shot", false)):
			var m := HeroMoves.shot(_style, _wpn)
			m["shot"] = true
			hero_act(m, clampf(_shot_len, 0.35, 1.4))
		return
	if _atk <= 0.0:
		_atk = 0.001
		_struck = false
		_combo += 1

const HeroMoves := preload("res://scripts/next/NextHeroMoves.gd")

func hero_act(m: Dictionary, dur: float) -> void:
	_move = m
	_move["dur"] = maxf(0.25, dur)
	_act_t = 0.001
	_act_hit = false

func _hero_impact() -> void:
	var p := get_parent()
	if p == null:
		return
	var fwd := Vector3(sin(_yaw), 0, cos(_yaw))
	var mid := position + Vector3(0, _height * scale.y * 0.5, 0)
	var size := float(_move.get("size", 1.2))
	var col := Color(0.85, 0.92, 1.0)
	match _style:
		"hammer": col = Color(1.0, 0.88, 0.45)
		"axe": col = Color(1.0, 0.45, 0.25)
		"dagger": col = Color(0.8, 0.45, 1.0)
		"staff": col = Color(0.5, 0.75, 1.0)
		"bow": col = Color(0.7, 1.0, 0.6)
	col = _move.get("col", col)
	match str(_move.fx):
		"slash":
			Fx.slash(p, mid + fwd * 0.15, _yaw, col, size, _move.mirror, _move.tilt)
		"cross":
			Fx.slash(p, mid + fwd * 0.15, _yaw, col, size, true, 0.6)
			Fx.slash(p, mid + fwd * 0.15, _yaw, col, size, false, 0.6)
		"stab":
			Fx.slash(p, mid + fwd * 0.1, _yaw, col, size, float(_move.side) > 0.0, 1.5)
			Fx.burst(p, mid + fwd * 0.9, col, 6, 2.6, 0.25, 0.05)
		"smash":
			var at := position + fwd * 1.1
			Fx.slash(p, mid + fwd * 0.15, _yaw, col, size, true, _move.tilt)
			Fx.ring(p, at, col, 1.1, 0.35)
			Fx.burst(p, at + Vector3(0, 0.15, 0), Color(0.5, 0.46, 0.42), 10, 3.0, 0.5, 0.1)
			Fx.shock(at, 0.15)
		_:          # tir : lueur à la bouche de l'arme
			Fx.burst(p, mid + fwd * 0.75, col, int(10 * size), 3.5 * size, 0.3, 0.06)
			if _wpn == 1:
				Fx.burst(p, mid + fwd * 0.8, Color(0.45, 0.43, 0.42), 8, 1.6, 0.6, 0.12)   # fumée

## Instant d'impact de l'attaque : traînée d'arme, gerbe ou onde de choc selon la famille.
func _impact() -> void:
	var p := get_parent()
	if p == null:
		return
	var fwd := Vector3(sin(_yaw), 0, cos(_yaw))
	var h := _height * scale.y
	match _style:
		"sword", "dagger", "axe", "hammer", "club":
			var col := Color(0.85, 0.92, 1.0)
			if _style == "hammer":
				col = Color(1.0, 0.88, 0.45)
			elif _style == "axe":
				col = Color(1.0, 0.45, 0.25)
			elif _style == "dagger":
				col = Color(0.8, 0.45, 1.0)
			if kind != "enemy":
				Fx.slash(p, position + Vector3(0, h * 0.5, 0) + fwd * 0.2, _yaw, col, 1.5 if _style != "dagger" else 1.1, _combo % 2 == 0)
			if _style in ["axe", "hammer"]:
				Fx.ring(p, position + fwd * 1.1, col, 0.9, 0.3)
		"slam":
			Fx.shock(position + fwd * 1.4, 0.5)
			Fx.ring(p, position + fwd * 1.4, _aura_col, 2.4, 0.5)
			Fx.burst(p, position + fwd * 1.4 + Vector3(0, 0.2, 0), Color(0.5, 0.45, 0.4), 16, 4.5, 0.6, 0.12)
		"claw", "spear":
			Fx.slash(p, position + Vector3(0, h * 0.45, 0) + fwd * 0.8, _yaw, _aura_col, 2.6, _combo % 2 == 0)
		"staff", "cast", "bow":
			var c2 := _aura_col if kind != "player" else (Color(0.5, 0.75, 1.0) if _style == "staff" else Color(0.95, 0.9, 0.7))
			Fx.burst(p, position + Vector3(0, h * 0.6, 0) + fwd * 0.6, c2, 10, 3.0, 0.35, 0.06)

## Changement de PHASE d'un boss : rugissement, onde, gerbe, puis aura persistante de plus en plus vive.
func _set_phase(ph: int) -> void:
	if ph == _phase:
		return
	var up := ph > _phase
	_phase = ph
	if not up:
		if _aura:
			_aura.emitting = false
		return
	_roar = 1.2
	Fx.shock(position, 0.8)
	if get_parent():
		Fx.ring(get_parent(), position, _aura_col, 5.0, 0.8)
		Fx.ring(get_parent(), position, Color(1, 1, 1), 3.0, 0.5)
		Fx.burst(get_parent(), position + Vector3(0, _height * 0.5, 0), _aura_col, 36, 7.0, 0.9, 0.12)
	if _aura == null:
		_aura = Fx.aura(self, _aura_col, 0.9, _height)
	_aura.amount = maxi(6, int((14 if ph == 2 else 30) * GameData.particle_scale()))
	_aura.emitting = true
	if _rune == null:
		_rune = _part(self, _torus_flat(1.3, 1.4), _emissive(_aura_col, 1.4), Vector3(0, 0.03, 0), Vector3.ZERO, Vector3(1, 0.05, 1))

func _animate_rig(delta: float, dashing := false) -> void:
	if _body == null:
		return
	var walk := clampf(_speed / 3.2, 0.0, 1.0)
	var cyc := _t * (4.5 if _heavy else 10.0) * (1.0 + _desp_w * 0.4)
	var sw := sin(cyc) * walk
	_body.rotation = Vector3.ZERO
	_body.scale = Vector3.ONE
	_body.position = Vector3(0, sin(_t * 2.2) * 0.012 * _height, 0)
	# Jambes : balancier des hanches, flexion du genou sur la jambe qui avance.
	for i in _legs.size():
		var ph := cyc + (0.0 if i % 2 == 0 else PI)
		_legs[i].rotation.x = -sin(ph) * 0.75 * walk
		if i < _knees.size():
			_knees[i].rotation.x = (0.12 + 0.95 * maxf(0.0, cos(ph))) * walk + 0.06
	_body.position.y += absf(cos(cyc)) * 0.06 * walk
	if _heavy:
		_body.position.y += absf(sin(cyc)) * 0.12 * walk
		_body.rotation.z = sw * 0.06
	if _hop:     # bond écrasé / étiré
		var b := absf(sin(_t * 6.0)) if walk > 0.1 else 0.06 * absf(sin(_t * 2.5))
		_body.position.y += b * 0.35
		_body.scale = Vector3(1.07 - 0.14 * b, 0.9 + 0.2 * b, 1.07 - 0.14 * b)
	if _hover or (_legs.is_empty() and kind == "enemy"):
		_body.position.y += sin(_t * 1.8) * 0.12 + (0.25 if _hover else 0.0)
		_body.rotation.x = 0.16 * walk
		_body.rotation.z = sin(_t * 1.1) * 0.03
	if _torso:
		_torso.rotation = Vector3(_hunch + sin(_t * 2.2) * 0.02 + 0.1 * walk, sw * 0.16, 0)
	if _head:
		_head.rotation = Vector3(-_hunch * 0.8 + sin(_t * 1.3) * 0.03, sin(_t * 0.9) * 0.14 * (1.0 - walk), 0)
	if kind == "player":
		if _weapon:
			_weapon.rotation.x = 0.0
		if _hand_l:
			_hand_l.rotation.x = 0.0
	if _arm_l and _arm_r:
		_arm_l.rotation = Vector3(sw * 0.55, 0, -0.14 - sin(_t * 2.2) * 0.02)
		_arm_r.rotation = Vector3(-sw * 0.55, 0, 0.14 + sin(_t * 2.2) * 0.02)
		for el in _elbows:
			el.rotation = Vector3(-0.45 - 0.2 * walk, 0, 0)
		match _style:     # tenue de repos propre à l'arme
			"bow":
				_arm_l.rotation.x -= 0.5
			"staff":
				_arm_r.rotation.x -= 0.25
			"cast":
				_arm_l.rotation.x -= 0.3
				_arm_r.rotation.x -= 0.3
	for i in _capes.size():
		var base := 0.05 + 0.1 * walk
		if i % 3 == 0:
			base = 0.08 + 0.4 * walk + (0.9 if dashing else 0.0)
		_capes[i].rotation.x = base + sin(_t * 3.0 - i * 0.9) * (0.04 + 0.06 * walk)
	for i in _wings.size():
		var side := -1.0 if i < _wings.size() / 2.0 else 1.0
		var amp := 0.22 + 0.25 * _desp_w + (0.35 if _atk > 0.0 else 0.0)
		var rate := 12.0 if kind == "enemy" else 2.4 + 3.0 * _desp_w
		var rest: float = _wings[i].get_meta("rest", 0.0)
		var fl := _t * rate - (i % 3) * 0.25
		_wings[i].rotation.y = side * (0.35 + sin(fl) * amp - 0.9 * _guard_w)
		_wings[i].rotation.z = rest + side * 0.14 * sin(fl)
	for o in _orbits:
		var spd := delta * (0.9 + 2.2 * _desp_w + 0.5 * (_phase - 1) + (1.5 if _atk > 0.0 else 0.0) + (float(_move.get("orbit", 0.0)) * sin(_act_t * PI) if _act_t > 0.0 else 0.0))
		if o.has_meta("spin_z"):
			o.rotation.z += spd * 0.5
		else:
			o.rotate_object_local(Vector3.UP, spd)
	if _crack_mat:
		_crack_mat.emission_energy_multiplier = 1.2 + 0.8 * (_phase - 1) + 3.0 * _desp_w + 0.6 * sin(_t * 3.0)
	if _rune:
		_rune.rotation.y += delta * (0.6 + 1.8 * _desp_w)
		(_rune.material_override as StandardMaterial3D).emission_energy_multiplier = 1.4 + 2.5 * _desp_w + (1.5 if _atk > 0.0 else 0.0)
	if _atk > 0.0:
		_attack_pose(_atk)
	if _act_t > 0.0:
		_act_pose()
	if _cast > 0.0 and _arm_l and _arm_r:
		var c := sin(_cast / 0.5 * PI)
		_arm_l.rotation = _arm_l.rotation.lerp(Vector3(-2.6, 0, -0.4), c)
		_arm_r.rotation = _arm_r.rotation.lerp(Vector3(-2.6, 0, 0.4), c)
	if _guard_w > 0.0:                             # garde : bras croisés, ramassé
		if _arm_l and _arm_r:
			_arm_l.rotation = _arm_l.rotation.lerp(Vector3(-1.3, 0.5, 0.3), _guard_w)
			_arm_r.rotation = _arm_r.rotation.lerp(Vector3(-1.3, -0.5, -0.3), _guard_w)
		_body.position.y -= 0.03 * _height * _guard_w
	if _intro_w > 0.0:                             # rugissement : bras ouverts, tête renversée, tremblement
		if _arm_l and _arm_r:
			_arm_l.rotation = _arm_l.rotation.lerp(Vector3(-0.5, 0, -1.5), _intro_w)
			_arm_r.rotation = _arm_r.rotation.lerp(Vector3(-0.5, 0, 1.5), _intro_w)
		if _torso:
			_torso.rotation.x = lerpf(_torso.rotation.x, -0.25, _intro_w)
		if _head:
			_head.rotation.x = lerpf(_head.rotation.x, -0.45, _intro_w)
		_body.position.x += sin(_t * 60.0) * 0.025 * _intro_w
	if _stun_w > 0.0:                              # ouverture : le boss ploie, épuisé
		_body.rotation.x += 0.22 * _stun_w
		_body.position.y -= 0.1 * _stun_w
		if _head:
			_head.rotation.x += 0.5 * _stun_w
		if _arm_l and _arm_r:
			_arm_l.rotation = _arm_l.rotation.lerp(Vector3(-0.2, 0, -0.1), _stun_w)
			_arm_r.rotation = _arm_r.rotation.lerp(Vector3(-0.2, 0, 0.1), _stun_w)
	if dashing:                                    # ruée : corps couché vers l'avant
		_body.rotation.x += 0.75
		_body.position.y -= 0.1
	if _hurt > 0.0:
		var hh := _hurt / 0.22 * (1.0 if kind != "boss" else 0.25)
		_body.rotation.x -= 0.3 * hh
		_body.position.z -= 0.12 * hh

## Pose d'attaque par famille d'arme. a : 0 -> 0,45 armement ; 0,5 impact ; -> 1 retour.
func _attack_pose(a: float) -> void:
	var up := smoothstep(0.0, 0.4, a) * (1.0 - smoothstep(0.42, 0.55, a))     # armement
	var hit := smoothstep(0.42, 0.55, a) * (1.0 - smoothstep(0.7, 1.0, a))    # frappe
	if _arm_l == null or _arm_r == null:
		_body.scale *= 1.0 + 0.2 * up     # créature sans bras : se gonfle puis fonce
		_body.position.z += 0.35 * hit
		return
	var er: Node3D = _elbows[1] if _elbows.size() > 1 else null
	var el: Node3D = _elbows[0] if _elbows.size() > 0 else null
	var s1 := 1.0 if _combo % 2 == 0 else -1.0       # alterne coup droit / revers
	match _style:
		"sword", "club":
			if _torso:
				_torso.rotation.y += (0.7 * up - 0.9 * hit) * -s1
			_arm_r.rotation = Vector3(-1.2 * (up + hit) - 0.7 * up, (1.1 * up - 1.3 * hit) * -s1, 0.4 * (up + hit))
			if er:
				er.rotation.x = -0.9 * up - 0.1 * hit
			_body.position.z += 0.15 * hit
		"dagger":
			var arm := _arm_r if s1 > 0.0 else _arm_l
			var elb := er if s1 > 0.0 else el
			arm.rotation = Vector3(0.6 * up - 1.6 * hit, 0, 0)
			if elb:
				elb.rotation.x = -1.6 * up - 0.05 * hit
			if _torso:
				_torso.rotation.y += (0.4 * up - 0.6 * hit) * -s1
			_body.position.z += 0.25 * hit
		"axe", "hammer", "slam":
			_arm_r.rotation = Vector3(-2.9 * up - 0.75 * hit, 0, 0.15)
			_arm_l.rotation = Vector3(-2.7 * up - 0.8 * hit, 0.3 * (up + hit), -0.15)
			for q in _elbows:
				q.rotation.x = -0.8 * up - 0.05 * hit
			if _torso:
				_torso.rotation.x += -0.35 * up + 0.6 * hit
			_body.position.y += 0.18 * up
			_body.position.z += 0.18 * hit
		"spear":
			_arm_r.rotation = Vector3(0.5 * up - 1.5 * hit, 0, 0.2)
			if er:
				er.rotation.x = -1.4 * up
			if _torso:
				_torso.rotation.y += -0.7 * up + 0.5 * hit
			_body.position.z += 0.45 * hit
		"claw":
			_arm_r.rotation = Vector3(-2.2 * up - 1.0 * hit, (0.5 * up - 1.2 * hit) * s1, 0.6 * up)
			_arm_l.rotation = Vector3(-2.2 * up - 1.0 * hit, (0.5 * up - 1.2 * hit) * -s1, -0.6 * up)
			if _torso:
				_torso.rotation.x += -0.25 * up + 0.45 * hit
			_body.position.z += 0.4 * hit
		"bow":
			_arm_l.rotation = Vector3(-1.5 * (up + hit), 0.1, 0)
			if el:
				el.rotation.x = -0.45 * (1.0 - up - hit)
			_arm_r.rotation = Vector3(-1.35 * (up + hit), -0.5 * up, 0)
			if er:
				er.rotation.x = -1.9 * up - 0.4 * hit
			if _torso:
				_torso.rotation.y += -0.35 * up
		"staff":
			_arm_r.rotation = Vector3(-2.4 * up - 1.35 * hit, 0, 0.1)
			if er:
				er.rotation.x = -0.5 * up
			_arm_l.rotation = Vector3(-1.0 * (up + hit), 0, -0.4 * up)
			if _torso:
				_torso.rotation.x += -0.15 * up + 0.22 * hit
		_:            # incantation à deux mains
			_arm_l.rotation = Vector3(-2.5 * up - 1.4 * hit, 0, -0.5 * up)
			_arm_r.rotation = Vector3(-2.5 * up - 1.4 * hit, 0, 0.5 * up)
			if _torso:
				_torso.rotation.x += -0.18 * up + 0.25 * hit
			_body.position.y += 0.2 * up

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

## Disparition. Monstre vaincu : chute, éclats, dissolution. Boss vaincu : agonie mise en scène
## (tremblement, jets de lumière, effondrement, déflagration). Autres : effacement bref.
func vanish() -> void:
	if not alive:
		return
	alive = false
	var p := get_parent()
	if kind == "boss" and p != null:
		_death_boss(p)
		return
	var tw := create_tween()
	if kind == "enemy" and p != null:
		var c := position + Vector3(0, _height * 0.5, 0)
		Fx.burst(p, c, Color(0.6, 0.35, 0.9) if _style in ["staff", "cast"] else Color(0.55, 0.1, 0.12), 14, 4.0, 0.6, 0.09)
		Fx.burst(p, c, Color(0.5, 0.45, 0.45), 8, 1.6, 0.8, 0.16)
		if _body:
			tw.tween_property(_body, "rotation:x", -PI * 0.5, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(self, "position:y", -0.9, 0.5).set_delay(0.15)
		else:
			tw.tween_property(self, "scale", Vector3.ZERO, 0.3)
	elif kind == "proj":
		Fx.burst(p, position + Vector3(0, 0.8, 0), get_meta("col", Color(1, 0.6, 0.4)), 6, 2.6, 0.28, 0.06)
		tw.tween_property(self, "scale", Vector3.ZERO, 0.08)
	else:
		tw.tween_property(self, "scale", scale * Vector3(1.0, 0.05, 1.0), 0.3)
	tw.tween_callback(queue_free)

func _death_boss(p: Node) -> void:
	_dying = true
	var big := _height * scale.y
	var mid := position + Vector3(0, big * 0.5, 0)
	var tw := create_tween()
	for i in 6:       # spasmes : jets de lumière de plus en plus violents
		tw.tween_callback(func() -> void:
			Fx.burst(p, mid + Vector3(randf_range(-0.6, 0.6), randf_range(-0.8, 0.8), randf_range(-0.4, 0.4)), _aura_col, 10 + 4 * i, 4.0 + i, 0.5, 0.1)
			if _body:
				_body.position.x = randf_range(-0.12, 0.12)
				_body.rotation.z = randf_range(-0.12, 0.12))
		tw.tween_interval(0.2)
	if _body:
		tw.tween_property(_body, "rotation:x", 0.7, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		Fx.ring(p, position, _aura_col, big * 2.2, 0.9)
		Fx.ring(p, position, Color.WHITE, big * 1.3, 0.6)
		Fx.burst(p, mid, _aura_col, 60, 9.0, 1.2, 0.15)
		Fx.burst(p, mid, Color(0.25, 0.22, 0.25), 24, 5.0, 1.4, 0.24)
		Fx.flash(p, mid, _aura_col, 10.0, 0.7))
	tw.tween_property(self, "scale", Vector3(scale.x * 1.15, 0.02, scale.z * 1.15), 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)

# ------------------------------------------------------------------ gestes de boss
const Moves := preload("res://scripts/next/NextBossMoves.gd")
var _act_n := -1
var _act_t := 0.0
var _act_hit := false
var _move := {}

func _play_act(e: Dictionary) -> void:
	var what := str(e.get("act", ""))
	if what == "" or what == "shift":          # changement de phase : rugissement (_set_phase)
		_act_t = 0.0
		return
	var w := 7 if bool(e.get("reflection", false)) else int(e.get("world", 0))
	var m := Moves.get_move(w, what)
	var dir: Vector2 = e.get("act_dir", Vector2.ZERO)
	if m.has("style"):
		strike(dir)
		return
	_move = m
	_act_t = 0.001
	_act_hit = false
	_atk = 0.0
	if not what.begins_with("sig"):
		_move["dur"] = float(m.dur) * 1.2     # gestes courants un peu plus posés (sig : calé sur ses zones)
	if dir != Vector2.ZERO and what in ["spread", "charge", "dash"]:
		_aim = dir
		_aim_t = float(m.dur) * 0.6

## Pose interpolée à l'instant courant : chaque canal va de sa valeur-clé précédente à la suivante ;
## un canal absent d'une pose revient à l'animation de fond (marche, respiration).
func _act_pose() -> void:
	var t0 := 0.0
	var t1 := 1.0
	var k0 := {}
	var k1 := {}
	for q in _move["keys"]:
		if float(q[0]) <= _act_t:
			t0 = float(q[0])
			k0 = q[1]
		else:
			t1 = float(q[0])
			k1 = q[1]
			break
	var f := smoothstep(0.0, 1.0, (_act_t - t0) / maxf(0.001, t1 - t0))
	for pair in [["L", _arm_l], ["R", _arm_r]]:
		var arm: Node3D = pair[1]
		if arm != null:
			var s := _chan(pair[0], k0, k1, f, Vector3.ZERO)
			arm.rotation = arm.rotation.lerp(s[0], s[1])
	for i in mini(2, _elbows.size()):
		var el: Node3D = _elbows[i]
		var s := _chan("l" if i == 0 else "r", k0, k1, f, 0.0)
		el.rotation.x = lerpf(el.rotation.x, float(s[0]), float(s[1]))
	for pair in [["w", _weapon], ["k", _hand_l]]:
		if pair[1] != null and kind == "player":
			var s := _chan(pair[0], k0, k1, f, 0.0)
			pair[1].rotation.x = float(s[0]) * float(s[1])
	for i in mini(2, _legs.size()):              # fente : surtout à l'arrêt (la course garde la main)
		var s := _chan("E" if i == 0 else "F", k0, k1, f, Vector2.ZERO)
		var w := float(s[1]) * (1.0 - 0.75 * clampf(_speed / 3.2, 0.0, 1.0))
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, (s[0] as Vector2).x, w)
		if i < _knees.size():
			_knees[i].rotation.x = lerpf(_knees[i].rotation.x, (s[0] as Vector2).y, w)
	for pair in [["T", _torso], ["H", _head], ["B", _body]]:
		var nd: Node3D = pair[1]
		if nd != null:
			var s := _chan(pair[0], k0, k1, f, Vector3.ZERO)
			nd.rotation += (s[0] as Vector3) * float(s[1])
	var pv := _chan("P", k0, k1, f, Vector3.ZERO)
	_body.position += (pv[0] as Vector3) * float(pv[1]) * maxf(1.0, _height * 0.3)
	var wv := _chan("W", k0, k1, f, 0.0)
	for i in _wings.size():
		_wings[i].rotation.y += (-1.0 if i < _wings.size() / 2.0 else 1.0) * -0.7 * float(wv[0]) * float(wv[1])
	if _move.has("spin"):
		_body.rotation.y += TAU * float(_move.spin) * smoothstep(0.1, 0.9, _act_t)

## [valeur, poids] d'un canal entre deux poses-clés.
func _chan(k: String, k0: Dictionary, k1: Dictionary, f: float, zero) -> Array:
	if k0.has(k) and k1.has(k):
		return [lerp(k0[k], k1[k], f), 1.0]
	if k0.has(k):
		return [k0[k], 1.0 - f]
	if k1.has(k):
		return [k1[k], f]
	return [zero, 0.0]

func _act_impact(fx: String) -> void:
	var p := get_parent()
	if p == null:
		return
	var fwd := Vector3(sin(_yaw), 0, cos(_yaw))
	var h := _height * scale.y
	match fx:
		"slam", "quake":
			var big := fx == "quake"
			var at := position + fwd * (0.4 if big else 1.4)
			Fx.ring(p, at, _aura_col, 4.2 if big else 2.6, 0.6)
			Fx.burst(p, at + Vector3(0, 0.2, 0), Color(0.5, 0.45, 0.4), 26 if big else 16, 6.0, 0.8, 0.14)
			Fx.shock(at, 1.0 if big else 0.6)
		"dust":
			Fx.burst(p, position + Vector3(0, 0.2, 0), Color(0.5, 0.46, 0.42), 14, 3.5, 0.7, 0.14)
			Fx.shock(position, 0.25)
		"wave":
			Fx.ring(p, position, _aura_col, 3.4, 0.5)
			Fx.burst(p, position + Vector3(0, h * 0.5, 0), _aura_col, 18, 5.0, 0.5, 0.08)
		"roar":
			Fx.ring(p, position, _aura_col, 3.0, 0.5)
			Fx.ring(p, position, Color(1, 1, 1), 4.5, 0.7)
			Fx.shock(position, 0.3)
		"swing":
			Fx.slash(p, position + Vector3(0, h * 0.45, 0) + fwd * 0.6, _yaw, _aura_col, 2.4, _act_n % 2 == 0)
		_:
			Fx.burst(p, position + Vector3(0, h * 0.6, 0) + fwd * 0.6, _aura_col, 16, 4.0, 0.5, 0.08)
