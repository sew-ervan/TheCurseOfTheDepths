extends RefCounted
## EFFETS 3D du NEXT Mode : gerbes de particules, ondes au sol, arcs d'arme, éclairs, auras.
## Tout est éphémère (se libère seul) et plafonné : MAX_LIVE effets simultanés, quantités réduites
## par le réglage « particules ».

const MAX_LIVE := 48
static var _box_mesh: Mesh = null

## Chocs du combat (explosions, zones qui détonent, coups au sol) : consommés chaque image par
## NextStage, qui fait réagir le décor (poussière, gravats, caisses, flaques, lueurs, caméra).
static var shocks: Array = []

static func shock(pos: Vector3, force: float) -> void:
	if shocks.size() < 8:
		shocks.append({"pos": pos, "force": force})

## Gravats / échardes SOLIDES (éclairés) qui retombent.
static func debris(parent: Node, pos: Vector3, col: Color, n: int, speed: float, size: float, box := Vector3(0.3, 0.1, 0.3), down := false) -> void:
	if not _room_left(parent):
		return
	var p := CPUParticles3D.new()
	p.add_to_group("next_fx")
	p.mesh = _cube()
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.95
	p.material_override = m
	p.amount = maxi(3, int(n * GameData.particle_scale()))
	p.lifetime = 1.1
	p.one_shot = true
	p.explosiveness = 0.6 if down else 0.97
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box
	p.direction = Vector3.DOWN if down else Vector3.UP
	p.spread = 25.0 if down else 60.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -12.0, 0)
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -300.0
	p.angular_velocity_max = 300.0
	p.particle_flag_rotate_y = true
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(0.75, 0.9))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	p.position = pos
	parent.add_child(p)
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(1.9)
	tw.tween_callback(p.queue_free)

## Trace de brûlure au sol, qui s'efface.
static func scorch(parent: Node, pos: Vector3, radius: float) -> void:
	if not _room_left(parent):
		return
	var mi := MeshInstance3D.new()
	mi.add_to_group("next_scorch")
	if parent.get_tree().get_node_count_in_group("next_scorch") >= 16:
		mi.free()
		return
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * radius * 2.0
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = GameData.light_texture()
	m.albedo_color = Color(0.02, 0.015, 0.01, 0.75)
	mi.material_override = m
	mi.position = Vector3(pos.x, 0.015, pos.z)
	parent.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_interval(6.0)
	tw.tween_property(m, "albedo_color:a", 0.0, 3.0)
	tw.tween_callback(mi.queue_free)

static func _room_left(parent: Node) -> bool:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return false
	return parent.get_tree().get_node_count_in_group("next_fx") < MAX_LIVE

static func glow(col: Color, a := 1.0, additive := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(col.r, col.g, col.b, a)
	return m

## Marque au sol (disque de rayon 1 à mettre à l'échelle) : 0 zone de danger, 1 flaque toxique.
static func ground_mark(mode: int, col: Color, r: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/next/next_danger.gdshader")
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("px", r)
	mi.material_override = m
	mi.scale = Vector3(r, 1, r)
	mi.position.y = 0.03
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func _cube() -> Mesh:
	if _box_mesh == null:
		_box_mesh = BoxMesh.new()
		(_box_mesh as BoxMesh).size = Vector3.ONE
	return _box_mesh

## Gerbe d'éclats. Une couleur terne (poussière, gravats) donne des bouffées MATES qui s'étalent et
## retombent lentement ; une couleur vive donne des points lumineux fondus. Avant, tout était des cubes
## lumineux : la poussière brillait comme de la magie.
static var _mote_tex: GradientTexture2D = null
static var _mote_mesh: QuadMesh = null
static var _mote_mats := {}

static func _mote(col: Color, dust: bool) -> StandardMaterial3D:
	var key := [col.to_html(), dust]
	if _mote_mats.has(key):
		return _mote_mats[key]
	if _mote_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.15, Color(1, 1, 1, 0.8))
		g.add_point(0.5, Color(1, 1, 1, 0.15))
		_mote_tex = GradientTexture2D.new()
		_mote_tex.gradient = g
		_mote_tex.fill = GradientTexture2D.FILL_RADIAL
		_mote_tex.fill_from = Vector2(0.5, 0.5)
		_mote_tex.fill_to = Vector2(0.5, 0.0)
		_mote_tex.width = 64
		_mote_tex.height = 64
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _mote_tex
	m.albedo_color = col if dust else col.lightened(0.15)
	if not dust:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.disable_receive_shadows = true
	_mote_mats[key] = m
	return m

static func burst(parent: Node, pos: Vector3, col: Color, n: int, speed: float, life: float, size: float) -> void:
	if not _room_left(parent):
		return
	var dust := col.s < 0.3 and col.v < 0.75
	var p := CPUParticles3D.new()
	p.add_to_group("next_fx")
	if _mote_mesh == null:
		_mote_mesh = QuadMesh.new()
	p.mesh = _mote_mesh
	p.material_override = _mote(col, dust)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = maxi(3, int(n * GameData.particle_scale()))
	p.lifetime = life * (1.4 if dust else 1.0)
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 85.0
	p.initial_velocity_min = speed * (0.25 if dust else 0.4)
	p.initial_velocity_max = speed * (0.55 if dust else 1.0)
	p.gravity = Vector3(0, -1.2 if dust else -9.0, 0)
	p.damping_min = 2.0 if dust else 0.0
	p.damping_max = 4.0 if dust else 0.5
	p.scale_amount_min = size * (3.0 if dust else 0.9)
	p.scale_amount_max = size * (5.0 if dust else 1.5)
	var c := Curve.new()
	if dust:                                  # la bouffée s'étale puis se dissipe
		c.add_point(Vector2(0, 0.5))
		c.add_point(Vector2(1, 1.3))
		c.max_value = 1.5
	else:
		c.add_point(Vector2(0, 1))
		c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.85 if dust else 1.0))
	ramp.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = ramp
	p.position = pos
	parent.add_child(p)
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(life + 0.2)
	tw.tween_callback(p.queue_free)

## Onde au sol qui s'élargit jusqu'à `radius` m.
static var _ring_mesh: PlaneMesh = null

static func ring(parent: Node, pos: Vector3, col: Color, radius: float, life: float) -> void:
	if not _room_left(parent):
		return
	var mi := MeshInstance3D.new()
	mi.add_to_group("next_fx")
	if _ring_mesh == null:                       # un seul carré partagé : l'onde est dessinée par le shader
		_ring_mesh = PlaneMesh.new()
		_ring_mesh.size = Vector2(2, 2)
	mi.mesh = _ring_mesh
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/next/next_ring.gdshader")
	m.set_shader_parameter("tint", Color(col.r, col.g, col.b, 0.85))
	m.set_shader_parameter("seed", randf() * TAU)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(pos.x, 0.06, pos.z)
	mi.scale = Vector3(0.1, 1, 0.1)
	parent.add_child(mi)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 1, radius), life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_method(func(v: float): m.set_shader_parameter("p", v), 0.0, 1.0, life)
	tw.chain().tween_callback(mi.queue_free)

## Arc de coupe : secteur de 130° devant le personnage, balayé puis effacé.
## Arc de lame : le fil court le long de l'arc (UV.x) et laisse une traîne qui s'éteint.
const SLASH_CODE := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float p = 0.0;
void fragment() {
	float d = p * 1.9 - UV.x;
	float a = smoothstep(0.0, 0.06, d) * (1.0 - smoothstep(0.12, 0.9, d));
	float e = smoothstep(0.0, 0.7, UV.y) * (1.0 - smoothstep(0.94, 1.0, UV.y));
	float edge = smoothstep(0.72, 0.94, UV.y) * (1.0 - smoothstep(0.0, 0.5, d));
	ALBEDO = mix(tint.rgb, vec3(1.0), edge * 0.75);
	ALPHA = a * e * 0.85;
}"
static var _slash_shader: Shader = null

static func slash(parent: Node, pos: Vector3, yaw: float, col: Color, radius: float, mirror := false, tilt := 0.35) -> void:
	if not _room_left(parent):
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 18
	for i in n:
		var f0 := float(i) / n
		var f1 := float(i + 1) / n
		var a0 := lerpf(-1.15, 1.15, f0)
		var a1 := lerpf(-1.15, 1.15, f1)
		if mirror:
			a0 = -a0
			a1 = -a1
		var p0o := Vector3(sin(a0), 0, cos(a0)) * radius
		var p1o := Vector3(sin(a1), 0, cos(a1)) * radius
		var i0 := lerpf(0.82, 0.5, sin(f0 * PI))      # lame effilée aux deux bouts
		var i1 := lerpf(0.82, 0.5, sin(f1 * PI))
		for q in [[p0o * i0, f0, 0.0], [p0o, f0, 1.0], [p1o, f1, 1.0], [p0o * i0, f0, 0.0], [p1o, f1, 1.0], [p1o * i1, f1, 0.0]]:
			st.set_uv(Vector2(q[1], q[2]))
			st.add_vertex(q[0])
	var mi := MeshInstance3D.new()
	mi.add_to_group("next_fx")
	mi.mesh = st.commit()
	if _slash_shader == null:
		_slash_shader = Shader.new()
		_slash_shader.code = SLASH_CODE
	var m := ShaderMaterial.new()
	m.shader = _slash_shader
	m.set_shader_parameter("tint", col)
	mi.material_override = m
	mi.position = pos
	mi.rotation = Vector3(0.12, yaw, tilt if mirror else -tilt)
	parent.add_child(mi)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * 1.08, 0.34)
	tw.tween_method(func(v: float): m.set_shader_parameter("p", v), 0.0, 1.0, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(mi.queue_free)

## Éclair lumineux ponctuel (explosions, mort de boss) — désactivé en qualité basse.
static func flash(parent: Node, pos: Vector3, col: Color, reach: float, life: float) -> void:
	if not _room_left(parent) or GameData.next_quality <= 0:
		return
	var l := OmniLight3D.new()
	l.add_to_group("next_fx")
	l.light_color = col
	l.light_energy = 6.0
	l.omni_range = reach
	l.position = pos
	parent.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, life)
	tw.tween_callback(l.queue_free)

## Aura persistante (phases 2 et 3 des boss) : braises montantes autour du modèle.
static func aura(parent: Node, col: Color, radius: float, height: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = _cube()
	p.material_override = glow(col, 0.9)
	p.amount = maxi(6, int(16 * GameData.particle_scale()))
	p.lifetime = 1.3
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 1.6, 0)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.4
	p.scale_amount_min = 0.04
	p.scale_amount_max = 0.1
	p.position = Vector3(0, height * 0.3, 0)
	parent.add_child(p)
	return p

## Colonne de lumière (transformation de boss, grands événements) : jaillit, tourne, s'amincit.
static func pillar(parent: Node, pos: Vector3, col: Color, radius: float, height: float, life: float) -> void:
	if parent == null:
		return
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var mats: Array = []
	for i in 2:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = radius * (0.75 if i == 0 else 0.35)
		cm.bottom_radius = radius * (1.0 if i == 0 else 0.45)
		cm.height = height
		cm.cap_top = false
		cm.cap_bottom = false
		mi.mesh = cm
		var m := ShaderMaterial.new()             # faisceau fondu : ni contour, ni bouts coupés
		m.shader = preload("res://scripts/next/next_beam.gdshader")
		var tc: Color = col if i == 0 else col.lightened(0.3)
		m.set_shader_parameter("tint", Color(tc.r, tc.g, tc.b, 0.35 if i == 0 else 0.5))
		m.set_shader_parameter("height", height)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mats.append(m)
		mi.position.y = height * 0.5
		root.add_child(mi)
	root.scale = Vector3(0.1, 0.02, 0.1)
	var tw := root.create_tween()
	tw.tween_property(root, "scale", Vector3(1.15, 1, 1.15), life * 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(root, "rotation:y", TAU, life)
	tw.tween_property(root, "scale", Vector3(0.02, 1.1, 0.02), life * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_method(func(v: float):
		for m in mats: m.set_shader_parameter("fade", v), 1.0, 0.0, life * 0.6)
	tw.tween_callback(root.queue_free)

## Réactions de CAMÉRA demandées par les acteurs (poussée directionnelle, pincement du champ) :
## consommées chaque image par NextStage.
static var kick := Vector3.ZERO
static var fov := 0.0

static func punch(dir: Vector3, amount: float, zoom := 0.0) -> void:
	kick = (kick + dir * amount).limit_length(0.6)
	fov = clampf(fov + zoom, -7.0, 7.0)

## Étincelles filantes, étirées dans leur sens de vol. `dir` nul : gerbe ronde.
static func sparks(parent: Node, pos: Vector3, dir: Vector3, col: Color, n: int, speed: float, life: float, size: float, spread := 45.0, grav := -7.0) -> void:
	if not _room_left(parent):
		return
	var p := CPUParticles3D.new()
	p.add_to_group("next_fx")
	var bm := BoxMesh.new()
	bm.size = Vector3(0.22, 2.6, 0.22)
	p.mesh = bm
	p.material_override = glow(col.lightened(0.25), 1.0)
	p.particle_flag_align_y = true
	p.amount = maxi(3, int(n * GameData.particle_scale()))
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = dir if dir != Vector3.ZERO else Vector3.UP
	p.spread = spread if dir != Vector3.ZERO else 180.0
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.damping_min = speed * 0.8
	p.damping_max = speed * 1.4
	p.gravity = Vector3(0, grav, 0)
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	p.position = pos
	parent.add_child(p)
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(life + 0.15)
	tw.tween_callback(p.queue_free)

## Éclat bref en étoile (contact) : les pointes filent, le cœur se vide, 0,13 s. `bubble` : anneau doux.
static func pop(parent: Node, pos: Vector3, col: Color, size: float, life := 0.13, bubble := false) -> void:
	if not _room_left(parent):
		return
	var mi := MeshInstance3D.new()
	mi.add_to_group("next_fx")
	var qm := QuadMesh.new()
	qm.size = Vector2(2, 2)
	mi.mesh = qm
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/next/next_pop.gdshader")
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("seed", randf() * TAU)
	m.set_shader_parameter("bubble", bubble)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	var full := size * (1.0 if bubble else 1.45)      # les pointes dépassent, le cœur reste petit
	mi.scale = Vector3.ONE * full * 0.6
	parent.add_child(mi)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * full, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_method(func(v: float): m.set_shader_parameter("p", v), 0.0, 1.0, life)
	tw.chain().tween_callback(mi.queue_free)

## IMPACT selon la NATURE du coup (tranchant, perçant, contondant, sacré, arcane, feu, vide, âme,
## étoile, maudit) et sa puissance `pw` (0,5 léger … 2 énorme). `dir` : sens du coup.
const NATURE := {
	"slash": Color(0.95, 0.96, 1.0), "pierce": Color(0.8, 1.0, 0.75), "blunt": Color(0.95, 0.8, 0.55),
	"holy": Color(1.0, 0.88, 0.45), "arcane": Color(0.5, 0.75, 1.0), "fire": Color(1.0, 0.5, 0.15),
	"void": Color(0.72, 0.38, 1.0), "soul": Color(0.45, 1.0, 0.75), "star": Color(1.0, 0.92, 0.55),
	"curse": Color(1.0, 0.2, 0.35), "blood": Color(0.9, 0.12, 0.1),
}

static func impact(parent: Node, pos: Vector3, nature: String, pw: float, dir := Vector3.ZERO) -> void:
	var col: Color = NATURE.get(nature, Color(1.0, 0.75, 0.4))
	pw = clampf(pw, 0.5, 2.0)
	pop(parent, pos, col, 0.22 + 0.2 * pw)
	match nature:
		"slash":                       # gerbe en travers du coup
			var side := dir.cross(Vector3.UP) if dir != Vector3.ZERO else Vector3.RIGHT
			sparks(parent, pos, (side + Vector3(0, 0.4, 0)).normalized(), col, int(5 * pw), 7.0 * pw, 0.28, 0.07, 16.0)
			sparks(parent, pos, (dir * 0.6 - side + Vector3(0, 0.3, 0)).normalized(), col, int(5 * pw), 7.0 * pw, 0.28, 0.07, 16.0)
		"pierce":                      # jet étroit qui ressort dans le dos
			sparks(parent, pos, (dir + Vector3(0, 0.15, 0)).normalized() if dir != Vector3.ZERO else Vector3.UP, col, int(9 * pw), 10.0 * pw, 0.25, 0.06, 9.0, -2.0)
		"blunt":                       # onde et gravats
			ring(parent, pos, col, 0.7 + 0.5 * pw, 0.28)
			debris(parent, Vector3(pos.x, 0.2, pos.z), Color(0.5, 0.46, 0.42), int(6 * pw), 3.5, 0.12)
			sparks(parent, pos, Vector3.ZERO, col, int(6 * pw), 5.0, 0.25, 0.07)
		"holy":                        # rayons qui montent
			sparks(parent, pos, Vector3.UP, col, int(9 * pw), 6.0, 0.5, 0.07, 28.0, 2.0)
			ring(parent, pos, col, 0.8 + 0.4 * pw, 0.35)
		"arcane":                      # bulle et éclats qui flottent
			pop(parent, pos, col.darkened(0.2), 0.5 + 0.25 * pw, 0.26, true)
			sparks(parent, pos, Vector3.ZERO, col, int(9 * pw), 3.6, 0.5, 0.05, 180.0, 1.5)
		"fire":                        # braises qui montent
			burst(parent, pos, col, int(10 * pw), 3.2, 0.6, 0.08)
			sparks(parent, pos, Vector3.UP, Color(1.0, 0.8, 0.35), int(6 * pw), 5.0, 0.5, 0.06, 60.0, 3.0)
		"void":                        # cœur sombre, lueurs qui tournoient
			burst(parent, pos, Color(0.12, 0.05, 0.2), int(8 * pw), 2.0, 0.5, 0.16)
			sparks(parent, pos, Vector3.ZERO, col, int(10 * pw), 6.0, 0.35, 0.06, 180.0, 0.0)
		"soul":                        # feux follets
			sparks(parent, pos, Vector3.UP, col, int(8 * pw), 3.4, 0.7, 0.08, 40.0, 3.0)
		"star":
			for i in 4:
				sparks(parent, pos, Vector3(cos(i * PI * 0.5), 0.35, sin(i * PI * 0.5)), col, 2, 6.0, 0.4, 0.08, 6.0, -1.0)
		"curse":
			sparks(parent, pos, dir if dir != Vector3.ZERO else Vector3.UP, col, int(10 * pw), 7.0, 0.4, 0.08, 70.0, -2.0)
			burst(parent, pos, Color(0.1, 0.02, 0.04), int(6 * pw), 2.4, 0.5, 0.14)
		_:
			sparks(parent, pos, dir, col, int(8 * pw), 4.5, 0.35, 0.06, 60.0)

## Traîne d'un projectile : braises laissées derrière lui (elles ne le suivent pas).
static func trail(parent: Node3D, col: Color, size: float, y: float) -> void:
	if GameData.next_quality <= 0:
		return
	var p := CPUParticles3D.new()
	p.mesh = _cube()
	p.material_override = glow(col, 0.55)
	p.amount = maxi(4, int(12 * GameData.particle_scale()))
	p.lifetime = 0.32
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_max = 0.5
	p.gravity = Vector3.ZERO
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	p.position.y = y
	parent.add_child(p)

## Image rémanente (esquive) : silhouette translucide de `actor` qui s'efface sur place.
static func ghost(actor: Node3D, col: Color) -> void:
	var parent := actor.get_parent()
	if GameData.next_quality <= 0 or not _room_left(parent):
		return
	var m := glow(col, 0.3)
	var root := Node3D.new()
	root.add_to_group("next_fx")
	parent.add_child(root)
	for mi in actor.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		if mi.skin != null:                # toile souple : copiée avec son squelette, donc dans son pli du moment
			var sk: Node3D = mi.get_parent().duplicate()
			for c in sk.get_children():
				c.material_override = m
				c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(sk)
			sk.global_transform = mi.get_parent().global_transform
			continue
		var g := MeshInstance3D.new()
		g.mesh = mi.mesh
		for i in g.mesh.get_surface_count():
			g.set_surface_override_material(i, m)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(g)
		g.global_transform = mi.global_transform
	var tw := root.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.28)
	tw.tween_callback(root.queue_free)
