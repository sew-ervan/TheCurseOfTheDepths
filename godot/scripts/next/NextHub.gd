extends "res://scripts/next/NextRoom.gd"
## HUB (campement) en 3D — NEXT Mode, Phase 3. Même principe que les salles : lecture seule du
## contrat du pont (NextBridge.hub_layout / hub_props), la simulation 2D du hub reste la vérité
## (choix de classe, ouverture de la forge, porte du donjon).
##   - 6 statues de classe : le modèle 3D du héros de chaque classe, figé sur un socle, icône de
##     classe (vrai art du jeu) et nom flottants ; la classe choisie brille (anneau doré) ;
##   - forge : foyer rougeoyant, enclume, forgeron qui martèle (étincelles quand on améliore) ;
##   - feu de camp central vivant ; porte du donjon dans une arche, halo vert à proximité.
## Tout est procédural (aucun asset tiers) ; une seule lumière ponctuelle par foyer.

const ActorScript := preload("res://scripts/next/NextActor.gd")

var _statues: Array = []          # [{cls, actor, ring, icon, base_y}]
var _smith_arm: Node3D = null
var _sparks: CPUParticles3D = null
var _fire_light: OmniLight3D = null
var _forge_light: OmniLight3D = null
var _flames: Array = []
var _door_glow: MeshInstance3D = null
var _smith_pos := Vector3.ZERO
var _last_forge_sig := -1

func build_hub(lay: Dictionary) -> void:
	_biome = Color(0.36, 0.33, 0.4)
	_w = 7
	var sz := GameData.ROOM_SIZE / Bridge.PX_PER_M
	Biome.decorate(self, 7, Rect2(Vector2.ZERO, sz), [], 7)
	for st in lay.statues:
		_build_statue(st)
	_build_forge(Bridge.to_3d(lay.smith))
	_build_campfire(Bridge.to_3d(lay.fire))
	_build_door(Bridge.to_3d(lay.door))

# ------------------------------------------------------------------ statues de classe
func _build_statue(st: Dictionary) -> void:
	var p: Vector3 = Bridge.to_3d(st.pos)
	var stone := _mat(Color(0.5, 0.48, 0.55), 0.9, 0.0, "stone")
	_box_at(self, Vector3(1.6, 0.4, 1.0), stone, p + Vector3(0, 0.2, 0.2))
	_box_at(self, Vector3(1.75, 0.08, 1.15), _mat(Color(0.38, 0.36, 0.43), 0.9, 0.0, "stone"), p + Vector3(0, 0.42, 0.2))
	# Le héros de la classe, au repos, posé sur le socle (même modèle qu'en jeu).
	var a = ActorScript.create({"kind": "player", "key": "statue_%d" % st.cls, "cls": st.cls})
	a.position = p + Vector3(0, 0.46, 0.2)
	a.scale = Vector3.ONE * 1.25
	add_child(a)
	# Anneau doré au pied : classe CHOISIE (allumé) / proche (pâle).
	var tor := TorusMesh.new(); tor.inner_radius = 0.78; tor.outer_radius = 0.9; tor.rings = 32
	var ring := _mesh_at(self, tor, _glow(Color(1.0, 0.8, 0.35), 2.0), p + Vector3(0, 0.47, 0.2))
	ring.scale = Vector3(1, 0.12, 1)
	# Icône de classe (art du jeu) + nom, en surimpression lisible.
	var icon := Sprite3D.new()
	icon.texture = load(GameData.class_icon_path(st.cls)) as Texture2D
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.pixel_size = 0.0035
	icon.position = p + Vector3(0, 3.0, 0.2)
	icon.no_depth_test = false
	add_child(icon)
	var lbl := Label3D.new()
	lbl.text = GameData.class_display(st.cls)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 44
	lbl.outline_size = 10
	lbl.pixel_size = 0.006
	lbl.position = p + Vector3(0, 0.1, 1.0)
	add_child(lbl)
	_statues.append({"cls": st.cls, "actor": a, "ring": ring, "icon": icon, "base_y": icon.position.y, "pos": a.position})

# ------------------------------------------------------------------ forge
func _build_forge(p: Vector3) -> void:
	_smith_pos = p
	var stone := _mat(Color(0.46, 0.42, 0.45), 0.95, 0.0, "stone")
	var iron := _mat(Color(0.22, 0.22, 0.25), 0.4, 0.7, "metal")
	# Foyer (âtre de pierre + braises) derrière le forgeron.
	var hearth := p + Vector3(-2.1, 0, 0)
	_box_at(self, Vector3(1.1, 1.0, 2.2), stone, hearth + Vector3(0, 0.5, 0))
	_box_at(self, Vector3(0.7, 0.12, 1.6), _glow(Color(1.0, 0.4, 0.1), 3.0), hearth + Vector3(0, 1.02, 0))
	_mesh_at(self, _cyl(0.3, 0.6, 1.1, 8), stone, hearth + Vector3(-0.2, 1.6, 0))       # hotte basse
	_forge_light = OmniLight3D.new()
	_forge_light.light_color = Color(1.0, 0.5, 0.18)
	_forge_light.light_energy = 2.0
	_forge_light.omni_range = 7.0
	_forge_light.position = hearth + Vector3(0.7, 1.5, 0)
	add_child(_forge_light)
	# Enclume (à droite du forgeron, comme en 2D).
	var anvil := p + Vector3(0.65, 0, 0.55)
	_box_at(self, Vector3(0.45, 0.5, 0.35), _mat(Color(0.35, 0.25, 0.15), 0.9, 0.0, "wood"), anvil + Vector3(0, 0.25, 0))  # billot
	_box_at(self, Vector3(0.28, 0.2, 0.22), iron, anvil + Vector3(0, 0.6, 0))
	_box_at(self, Vector3(0.8, 0.16, 0.3), iron, anvil + Vector3(0, 0.78, 0))
	_mesh_at(self, _cyl(0.0, 0.1, 0.35, 8), iron, anvil + Vector3(0.55, 0.78, 0), Vector3(0, 0, PI / 2))  # bigorne
	# Forgeron : carrure large, tablier de cuir, barbe, bras droit armé d'un marteau (anime).
	var sm := Node3D.new()
	sm.position = p + Vector3(-0.35, 0, 0.45)
	sm.rotation.y = PI * 0.5
	add_child(sm)
	var skin := _mat(Color(0.8, 0.6, 0.48))
	var cloth := _mat(Color(0.45, 0.28, 0.2), 0.9, 0.0, "cloth")
	var leather := _mat(Color(0.3, 0.2, 0.13))
	for sx in [-0.16, 0.16]:
		_mesh_at(sm, _cyl(0.11, 0.12, 0.6), _mat(Color(0.2, 0.18, 0.16)), Vector3(sx, 0.3, 0))
	_box_at(sm, Vector3(0.62, 0.6, 0.36), cloth, Vector3(0, 0.9, 0))
	_box_at(sm, Vector3(0.5, 0.7, 0.04), leather, Vector3(0, 0.75, 0.2))                     # tablier
	_mesh_at(sm, _sphere(0.2), skin, Vector3(0, 1.4, 0))
	_mesh_at(sm, _cyl(0.17, 0.08, 0.28, 8), _mat(Color(0.5, 0.3, 0.15)), Vector3(0, 1.25, 0.1))  # barbe
	_mesh_at(sm, _cyl(0.07, 0.08, 0.55), skin, Vector3(-0.38, 0.95, 0))                      # bras gauche
	_smith_arm = Node3D.new()
	_smith_arm.position = Vector3(0.38, 1.15, 0)
	sm.add_child(_smith_arm)
	_mesh_at(_smith_arm, _cyl(0.07, 0.08, 0.55), skin, Vector3(0, -0.25, 0))
	_mesh_at(_smith_arm, _cyl(0.025, 0.025, 0.5), _mat(Color(0.4, 0.28, 0.16)), Vector3(0, -0.5, 0.22), Vector3(PI / 2, 0, 0))
	_box_at(_smith_arm, Vector3(0.14, 0.14, 0.24), iron, Vector3(0, -0.5, 0.48))
	# Étincelles (gerbe continue légère si particules hautes ; rafale à chaque amélioration).
	_sparks = CPUParticles3D.new()
	_sparks.position = anvil + Vector3(0, 0.9, 0)
	_sparks.amount = 16
	_sparks.lifetime = 0.7
	_sparks.explosiveness = 0.0
	_sparks.direction = Vector3(0, 1, 0)
	_sparks.spread = 50.0
	_sparks.gravity = Vector3(0, -6, 0)
	_sparks.initial_velocity_min = 1.0
	_sparks.initial_velocity_max = 2.6
	var sp := SphereMesh.new(); sp.radius = 0.025; sp.height = 0.05; sp.radial_segments = 4; sp.rings = 2
	_sparks.mesh = sp
	_sparks.material_override = _glow(Color(1.0, 0.7, 0.25), 4.0)
	_sparks.emitting = GameData.high_particles
	add_child(_sparks)
	var lbl := Label3D.new()
	lbl.text = GameData.L("forge")
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 44
	lbl.outline_size = 10
	lbl.pixel_size = 0.006
	lbl.position = p + Vector3(0, 0.1, 1.6)
	add_child(lbl)

# ------------------------------------------------------------------ feu de camp + porte
func _build_campfire(p: Vector3) -> void:
	var wood := _mat(Color(0.35, 0.22, 0.12), 0.9, 0.0, "wood")
	for i in 4:
		var a := i * PI * 0.5 + 0.4
		_mesh_at(self, _cyl(0.07, 0.08, 1.0, 8), wood, p + Vector3(cos(a) * 0.2, 0.12, sin(a) * 0.2), Vector3(PI / 2, a, 0))
	for i in 8:   # cercle de pierres
		var a := i * TAU / 8.0
		_mesh_at(self, _sphere(0.13), _mat(Color(0.35, 0.33, 0.36), 0.9, 0.0, "stone"), p + Vector3(cos(a) * 0.65, 0.08, sin(a) * 0.65))
	for i in 3:
		var f := _mesh_at(self, _cyl(0.0, 0.2 - i * 0.04, 0.6 - i * 0.1, 8), _glow([Color(1.0, 0.45, 0.1), Color(1.0, 0.65, 0.2), Color(1.0, 0.9, 0.5)][i], 3.5), p + Vector3(0, 0.4 + i * 0.05, 0))
		f.set_meta("ph", i * 1.7)
		_flames.append(f)
	_fire_light = OmniLight3D.new()
	_fire_light.light_color = Color(1.0, 0.6, 0.25)
	_fire_light.light_energy = 2.2
	_fire_light.omni_range = 10.0
	_fire_light.position = p + Vector3(0, 1.0, 0)
	add_child(_fire_light)

func _build_door(p: Vector3) -> void:
	# Porte du donjon : arche de pierre + porte à deux battants bardés de fer, FACE À LA CAMÉRA
	# (comme le sprite OG). Elle s'estompe si elle masque le héros (même règle que les piliers).
	var stone := _mat(Color(0.48, 0.45, 0.5), 0.95, 0.0, "stone")
	var wood := _mat(Color(0.38, 0.22, 0.12), 0.9, 0.0, "wood")
	var iron := _mat(Color(0.2, 0.2, 0.22), 0.4, 0.6, "metal")
	var n := Node3D.new()
	n.position = p
	add_child(n)
	for sx in [-1.0, 1.0]:
		_box_at(n, Vector3(0.45, 2.6, 0.5), stone, Vector3(sx * 1.0, 1.3, 0))
	_box_at(n, Vector3(2.45, 0.45, 0.55), stone, Vector3(0, 2.75, 0))
	for sx in [-0.39, 0.39]:
		_box_at(n, Vector3(0.76, 2.35, 0.12), wood, Vector3(sx, 1.18, 0.05))
		for y in [0.55, 1.8]:
			_box_at(n, Vector3(0.78, 0.1, 0.14), iron, Vector3(sx, y, 0.06))
	_mesh_at(n, _sphere(0.07), iron, Vector3(-0.1, 1.2, 0.16))
	_mesh_at(n, _sphere(0.07), iron, Vector3(0.1, 1.2, 0.16))
	_pillars.append({"node": n, "mats": [stone, wood, iron], "half": Vector3(1.25, 0, 0.3)})
	_door_glow = _mesh_at(self, _cyl(1.4, 1.4, 0.02, 32), _threshold_mat(), p + Vector3(0, 0.02, 1.0))

# ------------------------------------------------------------------ état (chaque image)
func sync_hub(pr: Dictionary, delta: float) -> void:
	_t += delta
	var sel: int = pr.selected
	var near: int = pr.near_class
	for st in _statues:
		var a = st.actor
		# Idle figé : l'acteur reçoit sa propre position fixe (respiration douce, aucun pas).
		a.apply({"kind": "player", "pos": Bridge.to_2d(st.pos), "hp": 1.0, "hpv": -1}, delta)
		a.position = st.pos
		a.rotation.y = 0.0
		var m: StandardMaterial3D = st.ring.material_override
		st.ring.visible = st.cls == sel or st.cls == near
		m.emission_energy_multiplier = 2.4 if st.cls == sel else 0.8
		m.albedo_color = Color(1.0, 0.8, 0.35) if st.cls == sel else Color(0.8, 0.8, 0.9)
		st.icon.position.y = st.base_y + sin(_t * 2.0 + st.cls) * 0.08
		st.icon.modulate = Color.WHITE if st.cls == sel or st.cls == near else Color(0.7, 0.7, 0.75)
	# Forgeron : coup de marteau rythmé (plus rapide quand le joueur est dans la forge).
	var rate := 5.0 if pr.forge_open else 2.2
	var k := fposmod(_t * rate * 0.5, 1.0)
	_smith_arm.rotation.x = -1.4 * (1.0 - k) if k > 0.15 else -1.4 * (k / 0.15)
	# Amélioration réussie (niveau de forge / maîtrise changé) -> rafale d'étincelles.
	var lvl: int = pr.forge_sig
	if _last_forge_sig >= 0 and lvl != _last_forge_sig and _sparks:
		_sparks.emitting = true
		_sparks.restart()
	_last_forge_sig = lvl
	_forge_light.light_energy = 1.8 + 0.3 * sin(_t * 7.0) + 0.15 * sin(_t * 17.0)
	_fire_light.light_energy = 2.1 + 0.35 * sin(_t * 9.0) + 0.15 * sin(_t * 23.0)
	for f in _flames:
		var ph: float = f.get_meta("ph")
		f.scale = Vector3(1.0 + 0.12 * sin(_t * 11.0 + ph), 1.0 + 0.25 * sin(_t * 8.0 + ph), 1.0 + 0.12 * cos(_t * 10.0 + ph))
	var hero := Vector3.INF
	if pr.has("hero"):
		hero = pr.hero
	_fade_occluders(hero, delta)
	var m2: StandardMaterial3D = _door_glow.material_override
	m2.albedo_color.a = (0.55 + 0.15 * sin(_t * 4.0)) if pr.near_door else 0.25
