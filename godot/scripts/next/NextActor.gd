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
# Bouclier (cf. NextHeroes._shield) : sanglé au bras, amené devant le buste pendant la garde.
const SHIELD_CARRY := Transform3D(Basis(Vector3(0, -1, 0), 1.35), Vector3(-0.13, -0.1, 0.05))
const SHIELD_FRONT := Transform3D(Basis(Vector3.UP, 0.06), Vector3(-0.06, 0.27, 0.5))
var _shield: Node3D = null
var _shield_id := 0
var _block_w := 0.0              # poids de la garde
var _block_seen := -1            # dernière parade jouée (Player.block_n)
var _bash := 0.0                 # bras qui encaisse / repousse (s)
var _bash_amp := 0.0
var _broken := 0.0               # garde brisée : bras écartés (s)
# Locomotion : foulée, inclinaisons, esquive, arrêt sur image au choc
var _gait := 0.0
var _move_local := Vector2.ZERO  # déplacement dans le repère du modèle (x côté, y avant)
var _lean := Vector2.ZERO
var _yaw_rate := 0.0
var _dash_w := 0.0
var _skid := 0.0
var _ghost_t := 0.0
var _stance := 0.0               # posture de combat (ennemi proche)
var _weary := 0.0                # PV bas : épaules lourdes
var _stop := 0.0                 # arrêt sur image (s)
var _hurt_dir := Vector2(0, -1)  # recul, repère du modèle
var _hurt_len := 0.22
var _tele_w := 0.0               # monstre : préparation d'attaque
var _spawn := 0.0                # monstre : surgissement (s)
var _last_vel := Vector3.ZERO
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
var _form := 1                  # boss : forme affichée (cf. Boss.form)
const HALO := preload("res://scripts/next/next_halo.gdshader")
var _halos: Array[ShaderMaterial] = []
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
var _capes: Array = []           # bras d'ombre qui ondulent (dernière forme du Créateur)
var _cloths: Array = []          # toiles souples : cape, écharpe (NextKit.cape)
var _wind := Vector3.ZERO        # ce que la toile subit, en retard sur le mouvement
var _wind_v := Vector3.ZERO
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
	if a.kind != "proj":
		a.set_meta("fam", Kit.family(a.kind, 7 if bool(snap_ent.get("reflection", false)) else int(snap_ent.get("world", 0))))
	match a.kind:
		"boss":
			if bool(snap_ent.get("reflection", false)):
				a._build_reflection(int(snap_ent.get("rcls", 0)))
			else:
				load("res://scripts/next/NextBosses.gd").build(a, int(snap_ent.get("world", 0)))
		"player":
			load("res://scripts/next/NextHeroes.gd").build(a, int(snap_ent.get("cls", 0)), int(snap_ent.get("weapon", 0)), int(snap_ent.get("shield", 0)))
		"enemy":
			load("res://scripts/next/NextFoes.gd").build(a, int(snap_ent.get("type", 0)), bool(snap_ent.get("elite", false)))
		"proj":
			a._projectile(snap_ent)
	if a.kind == "enemy":
		a._spawn = 0.4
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
	_reflet = true
	load("res://scripts/next/NextHeroes.gd").build(self, cls)
	_aura_col = Color(0.75, 0.3, 1.0)
	_recolor(func(m: StandardMaterial3D):
		# Énergie d'émission = 1.0 PAR DÉFAUT même émission coupée : seule une pièce réellement
		# lumineuse (yeux, orbe, lame) garde une lueur forte.
		var glow := m.emission_enabled and m.emission_energy_multiplier >= 1.0
		m.albedo_color = Kit.tinted(m.albedo_color, Color(0.2, 0.08, 0.3), 0.65)
		m.emission_enabled = true
		if glow:
			m.emission = Color(0.75, 0.3, 1.0)
		else:
			m.emission = Color(0.3, 0.08, 0.45)
			m.emission_energy_multiplier = 0.16)
	tint_halos(Color(0.75, 0.3, 1.0), 0.8)
	_rune = _rune_disc(0.65, Color(0.7, 0.25, 1.0))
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

## TRANSFORMATION d'un boss (monde 4+) : le modèle se métamorphose en place — nouvelle matière, pièces
## ajoutées propres à chaque boss (NextBosses.evolve), nouvelle posture, taille réelle, et une mise en
## scène : implosion, colonne de lumière, déflagration.
func _set_form(n: int, w: int) -> void:
	var from := _form
	_form = n
	var bosses = load("res://scripts/next/NextBosses.gd")
	for f in range(from + 1, n + 1):
		bosses.evolve(self, 7 if _reflet else w, f)
	var tw := create_tween()
	var goal := scale * pow(1.24, n - from)
	tw.tween_property(self, "scale", scale * 0.82, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "scale", goal, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flash = 0.4
	_roar = 3.0
	var p := get_parent()
	if p == null:
		return
	var h := _height * goal.y
	Fx.pillar(p, position, _aura_col, 1.6 * goal.x, h * 2.6, 2.6)
	tw.parallel().tween_callback(func() -> void:
		Fx.shock(position, 1.0)
		Fx.flash(p, position + Vector3(0, h * 0.5, 0), _aura_col, 14.0, 0.9)
		for i in 3:
			Fx.ring(p, position + Vector3(0, 0.6 * i, 0), _aura_col if i != 1 else Color.WHITE, 7.5 - 1.5 * i, 0.7 + 0.25 * i)
		Fx.burst(p, position + Vector3(0, h * 0.5, 0), _aura_col, 60, 10.0, 1.2, 0.16)
		Fx.debris(p, position + Vector3(0, 0.4, 0), Color(0.4, 0.37, 0.35), 16, 6.0, 0.2))
var _reflet := false

## Anneau plat au sol (cercle runique).
## Cercle runique posé au sol (rayon du trait principal en m) : bande fondue et marques (next_rune.gdshader).
## Remplace les tores émissifs à bord net d'avant ; l'éclat suit NextActor (désespoir, attaque).
func _rune_disc(r: float, col: Color, en := 1.4) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * (r / 0.86 * 2.0)
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/next/next_rune.gdshader")
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("energy", en)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 0.03, 0)
	add_child(mi)
	return mi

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

## Un tir : sa traînée, et sa forme. La forme est assemblée et fusionnée UNE fois par sorte de tir et par
## salle (Kit.shots, vidé avec le décor) : une gerbe de dix tirs ne reconstruit rien en plein combat.
func _projectile(e: Dictionary) -> void:
	_height = 0.0
	_spin = _pivot(self, Vector3(0, 0.8, 0))
	var sort := [e.get("friendly", false), e.get("wpn", 0), e.get("crit", false), e.get("arrow", false), e.get("poison", false), e.get("style", -1)]
	if not Kit.shots.has(sort):
		_build_projectile(e)
		Kit.bake(self)
		Kit.shots[sort] = [(_spin.get_child(0) as MeshInstance3D).mesh, _spin_axis, _spin.scale]
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = Kit.shots[sort][0]
		_spin.add_child(mi)
		_spin_axis = Kit.shots[sort][1]
		_spin.scale = Kit.shots[sort][2]
	var tcol := _proj_color(e)
	set_meta("col", tcol)
	Fx.trail(self, tcol, 0.09 if bool(e.get("friendly", false)) else 0.12, 0.8)

## Projectiles : héros (orbe arcane / flèche / critique doré), ennemis (éclair rouge / poison),
## et un projectile PROPRE à chaque boss (étiquette visuelle « boss_style » posée par Boss._fire).
## Le pivot _spin porte la rotation propre (pierre qui roule, éclat qui vrille…).
func _build_projectile(e: Dictionary) -> void:
	var tcol := _proj_color(e)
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
		elif w == 7:          # arc du Néant : longue flèche de vide
			var c7 := Color(1.0, 0.85, 0.35) if crit else Color(0.72, 0.4, 1.0)
			_part(_spin, _cyl(0.0, 0.1, 0.36, 4), _emissive(c7, 2.8), Vector3(0, 0, 0.5), Vector3(PI / 2, 0, 0))
			_part(_spin, _capsule(0.03, 1.1), _mat(Color(0.06, 0.03, 0.1), 0.6), Vector3(0, 0, -0.05), Vector3(PI / 2, 0, 0))
			_part(_spin, _cyl(0.16, 0.0, 1.2, 8), _halo_mat(c7), Vector3(0, 0, -0.3), Vector3(PI / 2, 0, 0))
			_spin_axis = Vector3(0, 0, 1) * 9.0
		elif w == 8:          # sceptre stellaire : étoile à branches
			var c8 := Color(1.0, 0.6, 0.25) if crit else Color(1.0, 0.92, 0.55)
			_part(_spin, _sphere(0.1), _emissive(Color(1, 1, 0.9), 3.5), Vector3.ZERO)
			for k in 5:
				var an := TAU * k / 5.0
				_part(_spin, _cyl(0.0, 0.07, 0.22, 4), _emissive(c8, 2.6), Vector3(sin(an), 0, cos(an)) * 0.17, Vector3(PI / 2, an, 0))
			_part(_spin, _sphere(0.22), _halo_mat(c8), Vector3.ZERO)
			_spin_axis = Vector3(0, 1, 0) * 8.0
		elif w == 9:          # lame de la Malédiction : croissant écarlate
			for k in 7:
				var an := (k - 3) * 0.33
				var big := 1.0 - 0.22 * absf(k - 3.0)
				_part(_spin, _box(Vector3(0.26, 0.05, 0.16 * big + 0.04)), _emissive(Color(1.0, 0.2, 0.35), 2.6), Vector3(sin(an) * 0.62, 0, cos(an) * 0.62 - 0.4), Vector3(0, an, 0))
				_part(_spin, _box(Vector3(0.26, 0.04, 0.34 * big)), _halo_mat(Color(1.0, 0.1, 0.25)), Vector3(sin(an) * 0.5, 0, cos(an) * 0.5 - 0.55), Vector3(0, an, 0))
		elif e.get("arrow", false):
			_part(_spin, _cyl(0.025, 0.025, 0.7), _mat(Color(0.5, 0.36, 0.22)), Vector3.ZERO, Vector3(PI / 2, 0, 0))
			_part(_spin, _cyl(0.0, 0.06, 0.16), _mat(Color(0.75, 0.75, 0.8), 0.4, 0.7), Vector3(0, 0, 0.42), Vector3(PI / 2, 0, 0))
			_part(_spin, _prism(Vector3(0.12, 0.14, 0.02)), _mat(Color(0.85, 0.85, 0.82)), Vector3(0, 0, -0.32), Vector3(-PI / 2, 0, 0))
			_spin_axis = Vector3.ZERO
		else:
			var col := Color(1.0, 0.72, 0.28) if e.get("crit", false) else (Color(0.55, 1.0, 0.5) if e.get("poison", false) else Color(0.6, 0.78, 1.0))
			_part(_spin, _sphere(0.13), _emissive(col, 3.0), Vector3.ZERO)
			_part(_spin, _sphere(0.32), _halo_mat(col), Vector3.ZERO)
		return
	match int(e.get("style", -1)):
		0:   # Roi Gobelin : os / caillou qui tournoie
			_part(_spin, _box(Vector3(0.26, 0.12, 0.12)), _mat(Color(0.85, 0.8, 0.66), 0.7), Vector3.ZERO)
			_part(_spin, _sphere(0.08), _mat(Color(0.85, 0.8, 0.66), 0.7), Vector3(0.14, 0, 0))
			_part(_spin, _sphere(0.08), _mat(Color(0.85, 0.8, 0.66), 0.7), Vector3(-0.14, 0, 0))
			_spin_axis = Vector3(0, 1, 0.4) * 9.0
		1:   # Roi Liche : éclat de glace effilé
			_part(_spin, _cyl(0.0, 0.09, 0.5), _emissive(Color(0.5, 0.9, 1.0), 2.2), Vector3(0, 0, 0.1), Vector3(PI / 2, 0, 0))
			_part(_spin, _sphere(0.3), _halo_mat(Color(0.3, 0.7, 1.0)), Vector3.ZERO)
			_spin_axis = Vector3(0, 0, 1) * 6.0
		2:   # Reine Démoniaque : boule de feu (cœur blanc, flamme orange)
			_part(_spin, _sphere(0.09), _emissive(Color(1.0, 0.95, 0.7), 4.0), Vector3.ZERO)
			_part(_spin, _sphere(0.28), _halo_mat(Color(1.0, 0.45, 0.1)), Vector3.ZERO)
			_part(_spin, _cyl(0.0, 0.13, 0.35), _halo_mat(Color(1.0, 0.3, 0.05)), Vector3(0, 0, -0.2), Vector3(-PI / 2, 0, 0))
			_spin_axis = Vector3(0, 0, 1) * 4.0
		3:   # Roi Golem : bloc de roche aux fissures de lave
			_part(_spin, _box(Vector3(0.26, 0.22, 0.24)), _mat(Color(0.42, 0.4, 0.37), 0.95), Vector3.ZERO, Vector3(0.3, 0.5, 0.2))
			_part(_spin, _box(Vector3(0.28, 0.03, 0.03)), _emissive(Color(1.0, 0.5, 0.12), 2.0), Vector3(0, 0.02, 0.12), Vector3(0, 0, 0.6))
			_spin_axis = Vector3(1, 0, 0) * 7.0
		4:   # Aetherax : étoile violette cerclée (la boucle)
			_part(_spin, _sphere(0.08), _emissive(Color(0.7, 0.55, 1.0), 2.2), Vector3.ZERO)
			_part(_spin, _sphere(0.26), _halo_mat(Color(0.55, 0.4, 1.0)), Vector3.ZERO)
			var t := TorusMesh.new(); t.inner_radius = 0.17; t.outer_radius = 0.2; t.rings = 20
			_part(_spin, t, _emissive(Color(0.55, 0.4, 1.0), 2.0), Vector3.ZERO, Vector3(PI / 2, 0, 0))
			_spin_axis = Vector3(0, 0, 1) * 5.0
		5:   # Le Créateur : lance de lumière dorée
			_part(_spin, _capsule(0.05, 0.55), _emissive(Color(1.0, 0.88, 0.45), 3.0), Vector3.ZERO, Vector3(PI / 2, 0, 0))
			_part(_spin, _sphere(0.3), _halo_mat(Color(1.0, 0.75, 0.3)), Vector3(0, 0, 0.15))
			_spin_axis = Vector3.ZERO
		6:   # L'Ombre Primordiale : orbe de nuit au liseré violet
			var night := _mat(Color(0.04, 0.02, 0.06), 1.0)
			_part(_spin, _sphere(0.11), night, Vector3.ZERO)
			for i in 6:          # épines de nuit : la silhouette de l'Ombre elle-même
				var an := TAU * i / 6.0
				_part(_spin, _cyl(0.0, 0.05, 0.22, 4), night, Vector3(sin(an), 0, cos(an)) * 0.18, Vector3(PI / 2, an, 0))
			_part(_spin, _torus_flat(0.125, 0.155), _emissive(Color(0.6, 0.2, 1.0), 1.8), Vector3.ZERO)
			_part(_spin, _sphere(0.34), _halo_mat(Color(0.6, 0.2, 1.0)), Vector3.ZERO)
			_spin_axis = Vector3(0, 1, 0) * 6.0
		7:   # Le Reflet : ton propre tir, corrompu
			_part(_spin, _sphere(0.07), _emissive(Color(0.75, 0.3, 1.0), 2.4), Vector3.ZERO)
			var glass := _mat(Color(0.5, 0.42, 0.62), 0.08, 0.9, false, "metal")
			for i in 4:          # éclats de miroir autour de l'orbe du héros
				var an := TAU * i / 4.0
				_part(_spin, _prism(Vector3(0.13, 0.26, 0.025)), glass, Vector3(sin(an) * 0.16, 0.04 * (i % 2), cos(an) * 0.16), Vector3(PI / 2 - 0.3, an, 0.4 * (i % 2)))
			_part(_spin, _sphere(0.32), _halo_mat(Color(0.6, 0.15, 0.85)), Vector3.ZERO)
			_spin_axis = Vector3(0, 1, 0) * 7.0
		11:  # Squelette : os lancé, tournoyant à plat, deux articulations rougies
			var b11 := _mat(Color(0.86, 0.8, 0.66), 0.7, 0.0, false, "bone")
			_part(_spin, _capsule(0.045, 0.42), b11, Vector3.ZERO, Vector3(PI / 2, 0, 0))
			for k in [-1.0, 1.0]:
				_part(_spin, _sphere(0.075), b11, Vector3(0.045, 0, 0.2 * k))
				_part(_spin, _sphere(0.075), b11, Vector3(-0.045, 0, 0.2 * k))
			_part(_spin, _torus_flat(0.25, 0.3), _halo_mat(tcol), Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.3, 1))
			_spin_axis = Vector3(0, 1, 0) * 13.0
		12:  # Archer d'os : flèche d'os à pointe barbelée chauffée au rouge
			var b12 := _mat(Color(0.82, 0.75, 0.6), 0.75, 0.0, false, "bone")
			_part(_spin, _cyl(0.022, 0.028, 0.72, 6), b12, Vector3(0, 0, -0.08), Vector3(PI / 2, 0, 0))
			_part(_spin, _cyl(0.0, 0.085, 0.26, 4), _emissive(tcol, 1.7), Vector3(0, 0, 0.38), Vector3(PI / 2, 0, 0))
			for k in [-1.0, 1.0]:
				_part(_spin, _prism(Vector3(0.1, 0.2, 0.02)), _mat(Color(0.5, 0.12, 0.1), 0.9, 0.0, false, "cloth"), Vector3(0.05 * k, 0, -0.36), Vector3(-PI / 2, 0, 0.5 * k))
			_part(_spin, _sphere(0.22), _halo_mat(tcol), Vector3(0, 0, 0.36), Vector3.ZERO, Vector3(0.8, 0.8, 1.5))
			_part(_spin, _cyl(0.1, 0.0, 0.6, 8), _halo_mat(tcol), Vector3(0, 0, 0.12), Vector3(PI / 2, 0, 0))
			_spin_axis = Vector3.ZERO
		16:  # Nécromancien : crâne hurlant dans une flamme
			var b16 := _mat(Color(0.8, 0.82, 0.68), 0.7, 0.0, false, "bone")
			var eye := _emissive(tcol, 2.2)
			_part(_spin, _sphere(0.14), b16, Vector3(0, 0.03, 0), Vector3.ZERO, Vector3(0.92, 0.95, 1.05))
			_part(_spin, _box(Vector3(0.13, 0.06, 0.11)), b16, Vector3(0, -0.11, 0.07), Vector3(0.35, 0, 0))
			for k in [-1.0, 1.0]:
				_part(_spin, _sphere(0.04), eye, Vector3(0.055 * k, 0.05, 0.115))
			_part(_spin, _sphere(0.3), _halo_mat(tcol), Vector3.ZERO)
			_part(_spin, _cyl(0.0, 0.2, 0.7, 12), _halo_mat(tcol), Vector3(0, 0.02, -0.24), Vector3(-PI / 2, 0, 0))
			_spin_axis = Vector3.ZERO
		17:  # Sorcier : comète, cœur facetté et trois langues de feu qui vrillent (vertes : son tir empoisonne)
			_part(_spin, _cyl(0.0, 0.1, 0.2, 5), _emissive(tcol, 2.0), Vector3(0, 0, 0.12), Vector3(PI / 2, 0, 0))
			_part(_spin, _cyl(0.1, 0.0, 0.2, 5), _emissive(tcol, 2.0), Vector3(0, 0, -0.08), Vector3(PI / 2, 0, 0))
			for i in 3:
				var an := TAU * i / 3.0
				_part(_spin, _cyl(0.0, 0.06, 0.5, 5), _halo_mat(tcol), Vector3(sin(an) * 0.11, cos(an) * 0.11, -0.28), Vector3(-PI / 2 + 0.3 * cos(an), 0, 0.3 * sin(an)))
			_part(_spin, _sphere(0.28), _halo_mat(tcol), Vector3.ZERO)
			_spin_axis = Vector3(0, 0, 1) * 11.0
		_:   # tir sans lanceur connu : éclair rouge / poison vert
			var col := Color(0.55, 1.0, 0.45) if e.get("poison", false) else Color(1.0, 0.42, 0.34)
			_part(_spin, _sphere(0.12), _emissive(col, 3.0), Vector3.ZERO)
			_part(_spin, _sphere(0.3), _halo_mat(col), Vector3.ZERO)
			_spin_axis = Vector3.ZERO
	# Tirs hostiles un peu plus gros qu'en 2D : en 3D vue de 3/4 ils doivent rester lisibles pour l'esquive.
	_spin.scale = Vector3.ONE * 1.3

func _proj_color(e: Dictionary) -> Color:
	if bool(e.get("friendly", false)):
		if bool(e.get("crit", false)):
			return Color(1.0, 0.82, 0.35)
		match int(e.get("wpn", 0)):
			1: return Color(1.0, 0.5, 0.15)
			2: return Color(1.0, 0.25, 0.4)
			3: return Color(0.95, 0.8, 0.5)
			4: return Color(0.35, 1.0, 0.8)
			7: return Color(0.72, 0.4, 1.0)
			8: return Color(1.0, 0.92, 0.55)
			9: return Color(1.0, 0.2, 0.35)
		return Color(0.85, 0.85, 0.7) if bool(e.get("arrow", false)) else Color(0.55, 0.75, 1.0)
	var st := int(e.get("style", -1))
	if st >= 0 and st <= 7:
		return [Color(0.85, 0.75, 0.5), Color(0.5, 0.9, 1.0), Color(1.0, 0.45, 0.1), Color(1.0, 0.55, 0.2), Color(0.6, 0.45, 1.0), Color(1.0, 0.85, 0.4), Color(0.6, 0.2, 1.0), Color(0.75, 0.3, 1.0)][st]
	return Color(0.55, 1.0, 0.45) if bool(e.get("poison", false)) else Color(1.0, 0.42, 0.34)

## Halo additif translucide (lueur autour d'un projectile, sans lumière dynamique : coût nul mobile).
func _halo_mat(col: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = HALO
	m.set_shader_parameter("tint", Color(col.r, col.g, col.b, 0.6))
	_halos.append(m)
	return m

## Reteinte les halos (formes de boss, Reflet) : _recolor ne touche que les matières ordinaires.
func tint_halos(col: Color, k: float) -> void:
	for m in _halos:
		var c: Color = m.get_shader_parameter("tint")
		var t := c.lerp(col, k)
		m.set_shader_parameter("tint", Color(t.r, t.g, t.b, c.a))

# ------------------------------------------------------------------ animation
func apply(e: Dictionary, delta: float) -> void:
	_stop = maxf(0.0, _stop - delta)
	var ad := 0.0 if _stop > 0.0 else delta        # temps de l'ANIMATION (figé au choc) ; la position suit toujours
	_t += ad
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
	_last_vel = vel
	var yaw0 := _yaw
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
	_yaw_rate = lerpf(_yaw_rate, clampf(angle_difference(yaw0, _yaw) / maxf(delta, 0.001), -9.0, 9.0), clampf(delta * 10.0, 0.0, 1.0))
	var ml := Vector2(vel.x, vel.z).limit_length(8.0).rotated(_yaw)
	_lean = _lean.lerp((ml - _move_local) * 0.9, clampf(delta * 9.0, 0.0, 1.0))      # élan : on penche quand on accélère
	_move_local = _move_local.lerp(ml, clampf(delta * 10.0, 0.0, 1.0))
	# Coup reçu -> flash clair, recul, éclats.
	_last_hp = e.get("hp", 1.0)
	var hpv: int = int(e.get("hpv", -1))
	if _last_hpv >= 0 and hpv >= 0 and hpv < _last_hpv:
		_flash = 0.12
		_damage_popup(_last_hpv - hpv)
		_take_hit(e, _last_hpv - hpv)
	_last_hpv = hpv
	_flash = maxf(0.0, _flash - delta)
	_hurt = maxf(0.0, _hurt - delta)
	_roar = maxf(0.0, _roar - delta)
	_cast = maxf(0.0, _cast - delta)
	_block_fx(e, delta)
	_tele_w = move_toward(_tele_w, 1.0 if e.get("tele", false) else 0.0, delta * 6.0)
	var near: bool = float(e.get("threat", 9999.0)) < 460.0
	_stance = move_toward(_stance, 1.0 if near else 0.0, delta * 3.0)
	_weary = move_toward(_weary, 1.0 if kind == "player" and float(e.get("hp", 1.0)) < 0.3 else 0.0, delta * 2.0)
	if kind == "boss":
		if int(e.get("form", 1)) > _form:
			_set_form(int(e.form), int(e.get("world", 0)))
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
		if _tele_w > 0.0:
			c = c.lerp(Color(1.7, 1.25, 0.4), _tele_w * (0.35 + 0.2 * sin(_t * 30.0)))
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
		_act_t += ad / float(_move.dur)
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
		_atk += ad * (1.6 if kind == "boss" else 2.0)
		if kind == "enemy" and e.get("tele", false):      # le tir part à la FIN de la préparation : arme levée jusque-là
			_atk = minf(_atk, 0.41)
		if _atk >= 0.5 and not _struck:
			_struck = true
			_impact()
		if _atk >= 1.0:
			_atk = 0.0
	_guard_w = move_toward(_guard_w, 1.0 if e.get("guard", false) else 0.0, delta * 5.0)
	_intro_w = move_toward(_intro_w, 1.0 if (e.get("intro", false) or _roar > 0.0) else 0.0, delta * 4.0)
	_stun_w = move_toward(_stun_w, 1.0 if exposed and _act_t <= 0.0 else 0.0, delta * 4.0)
	_dodge_fx(bool(e.get("dashing", false)), delta)
	_animate_rig(ad, bool(e.get("dashing", false)))
	if _spawn > 0.0 and _body:                # surgissement : sort du sol en s'étirant
		if _spawn >= 0.4 and get_parent():
			Fx.ring(get_parent(), position, _aura_col, 0.9 * _height, 0.35)
			Fx.burst(get_parent(), position + Vector3(0, 0.15, 0), Color(0.4, 0.36, 0.34), 7, 2.6, 0.5, 0.11)
		_spawn = maxf(0.0, _spawn - delta)
		var sp := 1.0 - _spawn / 0.4
		_body.scale *= Vector3(0.6 + 0.4 * sp, sp * (1.0 + 0.45 * sin(sp * PI)), 0.6 + 0.4 * sp).max(Vector3.ONE * 0.02)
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
var _robe := false               # jambes sous une robe : petits pas, sinon elles percent le tissu
var _shield_arm := false         # pavois au bras gauche : ce bras garde, il ne frappe pas
var _soles: Array = []           # par jambe : talon et pointe, repère du genou (cf. _plant)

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
	_skid = 0.0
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
		"reaper": col = Color(0.4, 1.0, 0.75)
		"quake": col = Color(1.0, 0.6, 0.2)
		"cursed": col = Color(1.0, 0.2, 0.35)
	col = _move.get("col", col)
	if bool(get_meta("local", false)):      # la caméra accompagne le coup (recul pour un tir)
		var heavy: bool = _style in ["hammer", "axe", "reaper", "quake"] and not _move.has("shot")
		Fx.punch(-fwd if _move.has("shot") else fwd, (0.16 if heavy else 0.07) * (1.8 if _wpn == 1 and _move.has("shot") else 1.0), -1.6 if heavy else -0.4)
	match str(_move.fx):
		"quake":
			var q := position + fwd * 0.9
			Fx.slash(p, mid + fwd * 0.15, _yaw, col, size, _move.mirror, _move.tilt)
			for i in 2:
				Fx.ring(p, q, col if i == 0 else Color(0.8, 0.72, 0.6), 1.9 - 0.6 * i, 0.4 + 0.1 * i)
			Fx.debris(p, q + Vector3(0, 0.1, 0), Color(0.45, 0.4, 0.36), 14, 5.0, 0.18)
			Fx.sparks(p, q + Vector3(0, 0.1, 0), Vector3.UP, col, 14, 6.0, 0.45, 0.08, 70.0)
			Fx.flash(p, q + Vector3(0, 0.8, 0), col, 4.0, 0.25)
			Fx.scorch(p, q, 1.0)
			Fx.shock(q, 0.5)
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
		_rune = _rune_disc(1.35, _aura_col)

const STAFF_TILT := 0.5           # inclinaison du bâton dans la main (NextHeroes._mage, NextFoes, NextBosses)

func _animate_rig(delta: float, dashing := false) -> void:
	if _body == null:
		return
	var walk := clampf(_speed / 3.2, 0.0, 1.0)
	var g0 := _gait
	_gait += delta * walk * (4.5 if _heavy else lerpf(7.0, 11.0, walk)) * (1.0 + _desp_w * 0.4)
	var cyc := _gait
	_footfall(g0, walk)
	# Sens du pas dans le repère du modèle : recul, pas chassés (on peut frapper d'un côté en marchant de l'autre).
	var ml := _move_local.normalized() if _move_local.length() > 0.3 else Vector2(0, 1)
	var run := walk if kind == "player" else walk * 0.5
	var sw := sin(cyc) * walk
	_body.rotation = Vector3.ZERO
	_body.scale = Vector3.ONE
	_body.position = Vector3(0, sin(_t * 2.2) * 0.012 * _height, 0)
	# Jambes : balancier des hanches, flexion du genou sur la jambe qui avance.
	for i in _legs.size():
		var ph := cyc + (0.0 if i % 2 == 0 else PI)
		_legs[i].rotation = Vector3(-sin(ph) * (0.75 + 0.2 * run) * walk * ml.y, 0, sin(ph) * 0.4 * walk * ml.x)
		if _robe:
			_legs[i].rotation *= 0.5
		if i < _knees.size():
			_knees[i].rotation.x = (0.12 + 1.15 * maxf(0.0, cos(ph) * (1.0 if ml.y >= -0.2 else -1.0))) * walk + 0.06
	_body.position.y += absf(cos(cyc)) * (0.06 + 0.04 * run) * walk
	if _legs.size() > 0 and kind != "boss":        # élan, freinage, virage
		_body.rotation.x = clampf(_lean.y * 0.05, -0.22, 0.22)
		_body.rotation.z = clampf(-_lean.x * 0.05, -0.2, 0.2) + clampf(_yaw_rate * 0.03, -0.14, 0.14) * walk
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
		_torso.rotation = Vector3(_hunch + sin(_t * 2.2) * 0.02 + 0.1 * walk + (0.12 * run * maxf(0.0, ml.y) if kind == "player" else 0.0) + 0.14 * _weary, sw * (0.16 + 0.12 * run), sin(cyc) * 0.05 * run)
	if _head:
		_head.rotation = Vector3(-_hunch * 0.8 + sin(_t * 1.3) * 0.03, sin(_t * 0.9) * 0.14 * (1.0 - walk), 0)
	if _weapon:
		_weapon.rotation.x = 0.0
	if _hand_l:
		_hand_l.rotation.x = 0.0
	if _arm_l and _arm_r:
		var sa := 0.55 + 0.3 * run
		# Un bras chargé (arme, bouclier, arc) accompagne la course sans la battre : l'arme reste tenue.
		var cl := 0.3 if _shield != null or (_hand_l and _hand_l.get_child_count() > 0) else 1.0
		var cr := 0.3 if _weapon and _weapon.get_child_count() > 0 else 1.0
		_arm_l.rotation = Vector3(sw * sa * cl, 0, -0.14 - sin(_t * 2.2) * 0.02)
		_arm_r.rotation = Vector3(-sw * sa * cr, 0, 0.14 + sin(_t * 2.2) * 0.02)
		for el in _elbows:
			el.rotation = Vector3(-0.45 - (0.2 + 0.45 * run) * walk, 0, 0)
		match _style:     # tenue de repos propre à l'arme
			"bow":
				_arm_l.rotation.x -= 0.5
			"staff":
				_arm_r.rotation.x -= 0.25
			"cast":
				_arm_l.rotation.x -= 0.3
				_arm_r.rotation.x -= 0.3
	if kind == "player" and _stance > 0.0:         # posture de combat : appuis bas, arme haute, souffle court
		var st := _stance * (1.0 - walk * 0.6) * (1.0 - _block_w)
		_body.position.y += (-0.05 + sin(_t * 5.0) * 0.014) * st
		for i in mini(2, _legs.size()):
			_legs[i].rotation += Vector3(-0.32 if i == 0 else 0.22, 0, -0.1 if i == 0 else 0.1) * st * (1.0 - walk)
			if i < _knees.size():
				_knees[i].rotation.x += 0.35 * st
		if _torso:
			_torso.rotation += Vector3(0.1, 0.22, 0) * st
		if _head:
			_head.rotation.y -= 0.2 * st
		if _arm_r and _style != "bow":
			_arm_r.rotation.x -= 0.35 * st
			_arm_r.rotation.z += 0.12 * st
			if _elbows.size() > 1:
				_elbows[1].rotation.x -= 0.5 * st
		if _arm_l and _shield:
			_arm_l.rotation.x -= 0.4 * st
			_elbows[0].rotation.x -= 0.5 * st
	_staff_upright()
	if _weary > 0.0 and _head:
		_head.rotation.x += 0.2 * _weary
		_body.position.y -= 0.03 * _weary
	_drape(delta)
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
		if o.has_meta("fast"):
			spd *= 2.5
		if o.has_meta("spin_z"):
			o.rotation.z += spd * 0.5
		else:
			o.rotate_object_local(Vector3.UP, spd)
	if _crack_mat:
		_crack_mat.emission_energy_multiplier = 1.2 + 0.8 * (_phase - 1) + 3.0 * _desp_w + 0.6 * sin(_t * 3.0)
	if _rune:
		_rune.rotation.y += delta * (0.6 + 1.8 * _desp_w)
		var en := 1.4 + 2.5 * _desp_w + (1.5 if _atk > 0.0 else 0.0)
		if _rune.material_override is ShaderMaterial:
			_rune.material_override.set_shader_parameter("energy", en)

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
	if _tele_w > 0.0 and kind == "enemy":          # monstre qui prépare son coup : se ramasse, tremble
		_body.scale *= Vector3(1.0 + 0.1 * _tele_w, 1.0 - 0.12 * _tele_w, 1.0 + 0.1 * _tele_w)
		_body.rotation.x -= (0.08 if _hop else 0.2) * _tele_w
		_body.position.x += sin(_t * 70.0) * 0.02 * _tele_w
	_pose_block()
	if _dash_w > 0.0:                              # esquive : corps couché dans le sens de la course, étiré
		var f := clampf(ml.y, -1.0, 1.0)
		_body.rotation.x += 0.3 * _dash_w * f
		_body.rotation.z -= 0.45 * _dash_w * ml.x
		_body.position.y -= 0.1 * _dash_w
		if _head:
			_head.rotation.x -= 0.45 * _dash_w * maxf(0.0, f)         # le regard reste devant
		for i in mini(2, _legs.size()):                           # grande enjambée au ras du sol
			_legs[i].rotation.x = lerpf(_legs[i].rotation.x, (-1.15 if i == 0 else 0.75) * (0.5 if _robe else 1.0), _dash_w)
			if i < _knees.size():
				_knees[i].rotation.x = lerpf(_knees[i].rotation.x, 0.75 if i == 0 else 0.35, _dash_w)
		_body.scale *= Vector3(0.94, 0.94, 1.0 + 0.16 * _dash_w)
		if kind == "player" and _arm_l and _arm_r:
			_arm_l.rotation = _arm_l.rotation.lerp(Vector3(0.9, 0, -0.5), _dash_w)
			_arm_r.rotation = _arm_r.rotation.lerp(Vector3(0.9, 0, 0.5), _dash_w)
	if _skid > 0.0:                                # réception : glisse, genoux fléchis, buste en arrière
		var sk := sin(_skid / 0.26 * PI)
		_body.rotation.x -= 0.28 * sk
		_body.position.y -= 0.12 * sk
		for i in mini(2, _legs.size()):
			_legs[i].rotation.x = lerpf(_legs[i].rotation.x, -0.75 if i == 0 else 0.35, sk)
			if i < _knees.size():
				_knees[i].rotation.x = lerpf(_knees[i].rotation.x, 0.75, sk)
	if _hurt > 0.0:
		var hh := sin(clampf(_hurt / _hurt_len, 0.0, 1.0) * PI * 0.5) * (1.0 if kind != "boss" else 0.25) * (1.0 + (_hurt_len - 0.22) * 2.5)
		_body.rotation.x += 0.38 * hh * _hurt_dir.y
		_body.rotation.z -= 0.38 * hh * _hurt_dir.x
		_body.position += Vector3(_hurt_dir.x, 0, _hurt_dir.y) * 0.14 * hh
		if _head:
			_head.rotation.x -= 0.4 * hh * _hurt_dir.y
		if _arm_l and _arm_r and kind != "boss":
			_arm_l.rotation = _arm_l.rotation.lerp(Vector3(-0.6, 0, -0.9), minf(1.0, hh * 0.6))
			_arm_r.rotation = _arm_r.rotation.lerp(Vector3(-0.3, 0, 0.9), minf(1.0, hh * 0.6))
			if _torso:                                        # le buste plie, un pied se rattrape
				_torso.rotation.x += 0.3 * hh * _hurt_dir.y
			for i in mini(2, _knees.size()):
				_legs[i].rotation.x -= (0.65 if i == 0 else -0.15) * hh * _hurt_dir.y * (0.5 if _robe else 1.0)
				_knees[i].rotation.x += (0.55 if i == 0 else 0.3) * hh
	_plant()

## Toiles : elles pendent selon la gravité et le vent de la course, dans le repère du MONDE. Un angle fixe
## par rapport au dos les dressait au-dessus de la tête dès que le corps plongeait. Le ressort, peu amorti,
## les fait dépasser puis revenir quand le héros s'arrête.
func _drape(delta: float) -> void:
	if _cloths.is_empty() or not is_inside_tree():
		return
	var dt := minf(delta, 0.033)
	var goal := (-Vector3(_last_vel.x, 0, _last_vel.z) * (0.09 if kind == "boss" else 0.17)).limit_length(1.7)
	_wind_v += ((goal - _wind) * 90.0 - _wind_v * 11.0) * dt
	_wind = (_wind + _wind_v * dt).limit_length(2.2)
	var blow := _wind.length()
	for n in _cloths.size():
		var sk: Skeleton3D = _cloths[n]
		var d: Vector3 = (sk.global_basis.orthonormalized().inverse() * (Vector3.DOWN + _wind)).normalized()
		var lean: float = sk.get_meta("lean", 0.0)                         # posée sur une robe évasée : elle en suit la pente
		var back := clampf(atan2(-d.z, maxf(0.05, -d.y)), 0.06 + lean, 1.5)
		var side := clampf(atan2(d.x, maxf(0.3, -d.y)), -0.5, 0.5)
		var last := sk.get_bone_count() - 1
		for i in last + 1:
			var part := 0.4 if i == 0 else 0.6 / last             # courbe continue, sans charnière en haut
			var wave := sin(_t * (2.6 + 4.5 * blow) - i * 0.95 + n * 1.7) * (0.02 + 0.07 * minf(blow, 1.3)) * (0.35 + 0.22 * i)
			sk.set_bone_pose_rotation(i, Quaternion.from_euler(Vector3((lean if i == 0 else 0.0) + (back - lean) * part + wave, 0, side * part)))

## Aucun pied sous la dalle : si la pose enfonce une jambe, tout le corps remonte d'autant. Les sauts
## (pieds au-dessus du sol) restent libres.
func _plant() -> void:
	if _knees.is_empty() or _knees.size() != _legs.size() or _fall_w > 0.0:
		return
	if _soles.is_empty():
		for k in _knees:
			var box := AABB()
			for mi in k.find_children("*", "MeshInstance3D", true, false):
				var b: AABB = (k.global_transform.affine_inverse() * mi.global_transform) * mi.mesh.get_aabb() if is_inside_tree() else mi.transform * mi.mesh.get_aabb()
				box = b if box.size == Vector3.ZERO else box.merge(b)
			var y := box.position.y + 0.02
			_soles.append([Vector3(0, y, lerpf(box.position.z, box.end.z, 0.2)), Vector3(0, y, lerpf(box.position.z, box.end.z, 0.85))])
	var low := 0.0
	for i in _legs.size():
		var t: Transform3D = _body.transform * _legs[i].transform * _knees[i].transform
		for s in _soles[i]:
			low = minf(low, (t * (s as Vector3)).y)
	_body.position.y -= low

# ------------------------------------------------------------------ chocs, garde, esquive, foulée
## Coup encaissé : sens, violence, impact selon la nature de l'attaque, arrêt sur image.
func _take_hit(e: Dictionary, dmg: int) -> void:
	var p := get_parent()
	var dir: Vector3 = e.get("hit_dir", Vector3.ZERO)
	if dir == Vector3.ZERO and _last_vel.length() > 0.5:
		dir = _last_vel.normalized()
	if dir != Vector3.ZERO:
		_hurt_dir = Vector2(dir.x, dir.z).rotated(_yaw).normalized()
	var ratio := float(dmg) / maxf(1.0, float(e.get("maxhp", 400)))
	_hurt_len = 0.22 + clampf(ratio, 0.0, 0.4) * 0.5
	_hurt = _hurt_len
	if p == null:
		return
	var at := position + Vector3(0, _height * scale.y * 0.55, 0) - dir * 0.25
	if kind == "player":
		_stop = 0.05
		Fx.impact(p, at, "blood", 0.8 + ratio * 3.0, dir)
		if bool(get_meta("local", false)):
			Fx.punch(dir, 0.12 + minf(0.3, ratio), -1.5)
	elif kind == "boss":
		_stop = 0.025
		Fx.impact(p, at, str(e.get("nature", "")), 0.8 + dmg / 150.0, dir)
	else:
		_stop = 0.06 + 0.04 * minf(1.0, ratio)
		Fx.impact(p, at, str(e.get("nature", "")), 0.7 + ratio * 1.6, dir)

## Parades (compteur Player.block_n) : 1 bloqué, 2 parfait, 3 garde brisée.
func _block_fx(e: Dictionary, delta: float) -> void:
	if kind != "player":
		return
	_bash = maxf(0.0, _bash - delta)
	_broken = maxf(0.0, _broken - delta)
	_block_w = move_toward(_block_w, 1.0 if e.get("block", false) and _shield != null else 0.0, delta * 9.0)
	var n := int(e.get("block_n", 0))
	if _block_seen >= 0 and n != _block_seen and get_parent() != null:
		var p := get_parent()
		var fwd := Vector3(sin(_yaw), 0, cos(_yaw))
		var at := position + Vector3(0, _height * 0.55, 0) + fwd * 0.6
		var col := Color.WHITE
		if ARS.SHIELDS.has(_shield_id):
			col = (ARS.SHIELDS[_shield_id].col as Color).lightened(0.35)
		var loc := bool(get_meta("local", false))
		match int(e.get("block_kind", 1)):
			2:      # parade parfaite : le bouclier claque vers l'avant, éclat d'or
				_bash = 0.3
				_bash_amp = -1.0
				_stop = 0.07
				Fx.pop(p, at, Color(1.0, 0.95, 0.7), 0.95, 0.18)
				Fx.sparks(p, at, fwd, Color(1.0, 0.9, 0.5), 22, 9.0, 0.4, 0.09, 70.0)
				Fx.ring(p, position, Color(1.0, 0.88, 0.5), 2.4, 0.4)
				Fx.flash(p, at, Color(1.0, 0.9, 0.6), 5.0, 0.25)
				if loc:
					Fx.punch(fwd, 0.25, -3.0)
			3:      # garde brisée : éclats, bras rejetés
				_broken = 0.9
				_bash = 0.0
				Fx.debris(p, at, col.darkened(0.2), 14, 5.0, 0.14, Vector3.ONE * 0.2)
				Fx.sparks(p, at, Vector3.ZERO, Color(1.0, 0.45, 0.3), 18, 7.0, 0.4, 0.08)
				Fx.shock(position, 0.4)
				if loc:
					Fx.punch(-fwd, 0.4, 3.0)
			_:      # bloqué : le bras recule, gerbe d'étincelles
				_bash = 0.24
				_bash_amp = 1.0
				_stop = 0.04
				Fx.pop(p, at, Color(1.0, 0.9, 0.75), 0.4)
				Fx.sparks(p, at, fwd, Color(1.0, 0.75, 0.4), 12, 6.5, 0.3, 0.07, 65.0)
				if loc:
					Fx.punch(-fwd, 0.15)
	_block_seen = n

func _pose_block() -> void:
	if _arm_l == null or _arm_r == null or kind != "player" or _elbows.size() < 2:
		return
	var b := _bash_amp * sin(clampf(_bash / 0.3, 0.0, 1.0) * PI)      # > 0 encaisse, < 0 repousse
	if _block_w > 0.0:
		var w := _block_w
		_arm_l.rotation = _arm_l.rotation.lerp(Vector3(-1.05 + 0.3 * b, -0.25, 0.25), w)
		_elbows[0].rotation.x = lerpf(_elbows[0].rotation.x, -1.0 - 0.4 * b, w)
		_arm_r.rotation = _arm_r.rotation.lerp(Vector3(0.45, 0, 0.35), w)
		_elbows[1].rotation.x = lerpf(_elbows[1].rotation.x, -1.1, w)
		if _torso:
			_torso.rotation += Vector3(0.16 - 0.2 * b, -0.12, 0) * w
		_body.position.y -= 0.08 * w
		_body.position.z -= 0.16 * b * w
		for i in mini(2, _legs.size()):
			_legs[i].rotation.x += (-0.4 if i == 0 else 0.3) * w * (1.0 - clampf(_speed / 3.2, 0.0, 1.0) * 0.7)
			if i < _knees.size():
				_knees[i].rotation.x += 0.45 * w
	if _broken > 0.0:
		var k := minf(1.0, _broken * 2.0)
		_arm_l.rotation = _arm_l.rotation.lerp(Vector3(-0.4, 0, -1.7), k)
		_arm_r.rotation = _arm_r.rotation.lerp(Vector3(0.2, 0, 0.9), k)
		_body.rotation.x -= 0.28 * k
	if _shield:
		var w := _block_w * (1.0 if _broken <= 0.0 else 0.0)
		if w > 0.0 and _torso and is_inside_tree():
			var want := _torso.global_transform * SHIELD_FRONT.translated_local(Vector3(0, 0, -0.16 * b))
			_shield.transform = SHIELD_CARRY.interpolate_with((_elbows[0].global_transform.affine_inverse() * want).orthonormalized(), smoothstep(0.0, 1.0, w))
		else:
			_shield.transform = SHIELD_CARRY

## Esquive : silhouettes rémanentes et poussière au départ, glissade à l'arrivée.
func _dodge_fx(dashing: bool, delta: float) -> void:
	var was := _dash_w > 0.5
	_dash_w = move_toward(_dash_w, 1.0 if dashing else 0.0, delta * 14.0)
	_skid = maxf(0.0, _skid - delta)
	_ghost_t -= delta
	if kind != "player" or get_parent() == null:
		return
	if dashing and _ghost_t <= 0.0:
		_ghost_t = 0.055
		Fx.ghost(self, Color(0.5, 0.75, 1.0))
		Fx.burst(get_parent(), position + Vector3(0, 0.1, 0), Color(0.42, 0.4, 0.38), 4, 1.8, 0.4, 0.1)
	if dashing and not was and bool(get_meta("local", false)):
		Fx.punch(Vector3.ZERO, 0.0, 2.5)
	if was and not dashing and _dash_w <= 0.9 and _skid <= 0.0:
		_skid = 0.26
		Fx.burst(get_parent(), position + Vector3(0, 0.08, 0), Color(0.45, 0.42, 0.4), 6, 2.4, 0.45, 0.11)

## Un pied touche le sol : poussière en course ; un colosse fait vibrer la salle.
func _footfall(before: float, walk: float) -> void:
	if walk < 0.75 or _hover or _legs.is_empty() or get_parent() == null or floori(before / PI) == floori(_gait / PI):
		return
	if _heavy:
		Fx.shock(position, 0.08)
		Fx.burst(get_parent(), position + Vector3(0, 0.1, 0), Color(0.45, 0.42, 0.4), 6, 2.0, 0.5, 0.14)
	elif kind == "player":
		Fx.burst(get_parent(), position + Vector3(0, 0.05, 0), Color(0.4, 0.38, 0.36), 3, 1.0, 0.35, 0.07)

const ARS := preload("res://scripts/Arsenal.gd")

## Pose d'attaque par famille d'arme. a : 0 -> 0,45 armement ; 0,5 impact ; -> 1 retour.
func _attack_pose(a: float) -> void:
	var up := smoothstep(0.0, 0.4, a) * (1.0 - smoothstep(0.42, 0.55, a))     # armement
	var hit := smoothstep(0.42, 0.55, a) * (1.0 - smoothstep(0.7, 1.0, a))    # frappe
	if _arm_l == null or _arm_r == null:     # créature sans bras : s'écrase en arrière, puis bondit étirée
		var sq := 0.16 if _hop else 0.14
		_body.scale *= Vector3(1.0 + 0.6 * sq * up - 0.4 * sq * hit, 1.0 - sq * up + 0.8 * sq * hit, 1.0 + 0.6 * sq * up - 0.4 * sq * hit)
		_body.rotation.x += (-0.12 if _hop else -0.35) * up + (0.3 if _hop else 0.4) * hit
		_body.position += Vector3(0, 0.22 * hit if _hop else 0.1 * up, -0.18 * up + 0.45 * hit)
		return
	if kind == "enemy" and _knees.size() > 1:      # appuis : se ramasse, puis fente (la course garde la main)
		var lw := 1.0 - 0.75 * clampf(_speed / 3.2, 0.0, 1.0)
		var far := _style in ["bow", "staff", "cast"]
		_legs[0].rotation.x += (-0.3 * up - (0.35 if far else 0.85) * hit) * lw
		_legs[1].rotation.x += (0.3 * up + (0.3 if far else 0.65) * hit) * lw
		_knees[0].rotation.x += (0.55 * up + (0.3 if far else 0.7) * hit) * lw
		_knees[1].rotation.x += (0.6 * up + 0.15 * hit) * lw
		_body.position.y -= (0.07 * up + (0.04 if far else 0.12) * hit) * lw
	var er: Node3D = _elbows[1] if _elbows.size() > 1 else null
	var el: Node3D = _elbows[0] if _elbows.size() > 0 else null
	var s1 := 1.0 if _combo % 2 == 0 else -1.0       # alterne coup droit / revers
	match _style:
		"sword", "club":
			if _torso:
				_torso.rotation += Vector3(-0.15 * up + 0.3 * hit, (0.7 * up - 0.6 * hit) * -s1, 0)
			_arm_r.rotation = Vector3(-2.2 * up - 1.4 * hit, (0.9 * up - 0.75 * hit) * -s1, 0.3 * up)
			if er:
				er.rotation.x = -0.9 * up - 0.1 * hit
			if _weapon:                  # poignet : la lame part en arrière, puis s'allonge vers la cible
				_weapon.rotation.x = 0.2 * up + 1.35 * hit
			_body.position.z += -0.1 * up + 0.3 * hit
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
		if _body:            # projeté dans le sens du coup, rebondit, puis s'enfonce
			var lw := _hurt_dir.rotated(-_yaw)
			var d := Vector3(lw.x, 0, lw.y)
			Fx.sparks(p, c, d + Vector3(0, 0.6, 0), Color(1.0, 0.8, 0.5), 10, 6.0, 0.35, 0.07, 50.0)
			var fly := create_tween()
			fly.tween_property(self, "position", position + d * 0.75 + Vector3(0, 0.4, 0), 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			fly.tween_property(self, "position", position + d * 1.15, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			tw.tween_property(_body, "rotation", Vector3(PI * 0.5 * (1.0 if _hurt_dir.y > 0.0 else -1.0), randf_range(-0.8, 0.8), randf_range(-0.4, 0.4)), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(self, "position:y", -0.9, 0.5).set_delay(0.2)
		else:
			tw.tween_property(self, "scale", Vector3.ZERO, 0.3)
	elif kind == "proj":
		Fx.sparks(p, position + Vector3(0, 0.8, 0), -Vector3(sin(rotation.y), -0.4, cos(rotation.y)), get_meta("col", Color(1, 0.6, 0.4)), 8, 4.5, 0.28, 0.06, 60.0)
		Fx.pop(p, position + Vector3(0, 0.8, 0), get_meta("col", Color(1, 0.6, 0.4)), 0.3)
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
	# Le coup ACCÉLÈRE jusqu'à l'impact puis freine ; ailleurs, transitions douces.
	var f := clampf((_act_t - t0) / maxf(0.001, t1 - t0), 0.0, 1.0)
	var hit := float(_move.hit)
	if absf(t1 - hit) < 0.025:
		f = f * f
	elif absf(t0 - hit) < 0.025:
		f = 1.0 - (1.0 - f) * (1.0 - f)
	else:
		f = smoothstep(0.0, 1.0, f)
	var off := 0.15 if _shield_arm and not _move.has("shot") else 1.0      # le bras du pavois reste en garde
	for pair in [["L", _arm_l], ["R", _arm_r]]:
		var arm: Node3D = pair[1]
		if arm != null:
			var s := _chan(pair[0], k0, k1, f, Vector3.ZERO)
			arm.rotation = arm.rotation.lerp(s[0], float(s[1]) * (off if pair[0] == "L" else 1.0))
	for i in mini(2, _elbows.size()):
		var el: Node3D = _elbows[i]
		var s := _chan("l" if i == 0 else "r", k0, k1, f, 0.0)
		el.rotation.x = lerpf(el.rotation.x, float(s[0]), float(s[1]) * (off if i == 0 else 1.0))
	for i in mini(2, _legs.size()):              # fente : surtout à l'arrêt (la course garde la main)
		var s := _chan("E" if i == 0 else "F", k0, k1, f, Vector2.ZERO)
		var w := float(s[1]) * (1.0 - 0.75 * clampf(_speed / 3.2, 0.0, 1.0)) * (0.5 if _robe else 1.0)
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, (s[0] as Vector2).x, w)
		if i < _knees.size():
			_knees[i].rotation.x = lerpf(_knees[i].rotation.x, (s[0] as Vector2).y, w)
	for pair in [["T", _torso], ["H", _head], ["B", _body]]:
		var nd: Node3D = pair[1]
		if nd != null:
			var s := _chan(pair[0], k0, k1, f, Vector3.ZERO)
			nd.rotation += (s[0] as Vector3) * float(s[1])
	if kind == "boss":          # le bras et le buste ont bougé : le bâton se redresse, sauf poignet imposé (w)
		_staff_upright()
	for pair in [["w", _weapon], ["k", _hand_l]]:
		if pair[1] != null:
			var s := _chan(pair[0], k0, k1, f, 0.0)
			pair[1].rotation.x = lerpf(pair[1].rotation.x, float(s[0]), float(s[1]))
	var pv := _chan("P", k0, k1, f, Vector3.ZERO)
	_body.position += (pv[0] as Vector3) * float(pv[1]) * maxf(1.0, _height * 0.3)
	var wv := _chan("W", k0, k1, f, 0.0)
	for i in _wings.size():
		_wings[i].rotation.y += (-1.0 if i < _wings.size() / 2.0 else 1.0) * -0.7 * float(wv[0]) * float(wv[1])
	if _move.has("spin"):
		_body.rotation.y += TAU * float(_move.spin) * smoothstep(0.1, 0.9, _act_t)

## Bâton tenu droit, quoi que fassent le bras et le buste.
func _staff_upright() -> void:
	if _style == "staff" and _weapon and _arm_r and _torso and _elbows.size() > 1:
		_weapon.rotation.x = 0.1 - STAFF_TILT - _body.rotation.x - _torso.rotation.x - _arm_r.rotation.x - _elbows[1].rotation.x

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
