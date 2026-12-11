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

static func _cube() -> Mesh:
	if _box_mesh == null:
		_box_mesh = BoxMesh.new()
		(_box_mesh as BoxMesh).size = Vector3.ONE
	return _box_mesh

## Gerbe d'éclats.
static func burst(parent: Node, pos: Vector3, col: Color, n: int, speed: float, life: float, size: float) -> void:
	if not _room_left(parent):
		return
	var p := CPUParticles3D.new()
	p.add_to_group("next_fx")
	p.mesh = _cube()
	p.material_override = glow(col, 1.0, col.get_luminance() > 0.25)
	p.amount = maxi(3, int(n * GameData.particle_scale()))
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 85.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size * 1.3
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	p.position = pos
	parent.add_child(p)
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(life + 0.2)
	tw.tween_callback(p.queue_free)

## Onde au sol qui s'élargit jusqu'à `radius` m.
static func ring(parent: Node, pos: Vector3, col: Color, radius: float, life: float) -> void:
	if not _room_left(parent):
		return
	var mi := MeshInstance3D.new()
	mi.add_to_group("next_fx")
	var t := TorusMesh.new()
	t.inner_radius = 0.86
	t.outer_radius = 1.0
	t.rings = 40
	t.ring_segments = 6
	mi.mesh = t
	var m := glow(col, 0.85)
	mi.material_override = m
	mi.position = Vector3(pos.x, 0.06, pos.z)
	mi.scale = Vector3(0.1, 0.3, 0.1)
	parent.add_child(mi)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 0.5, radius), life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "albedo_color:a", 0.0, life)
	tw.chain().tween_callback(mi.queue_free)

## Arc de coupe : secteur de 130° devant le personnage, balayé puis effacé.
static func slash(parent: Node, pos: Vector3, yaw: float, col: Color, radius: float, mirror := false) -> void:
	if not _room_left(parent):
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 14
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
		for q in [[p0o * 0.62, f0 * 0.2], [p0o, f0], [p1o, f1], [p0o * 0.62, f0 * 0.2], [p1o, f1], [p1o * 0.62, f1 * 0.2]]:
			st.set_color(Color(1, 1, 1, q[1]))
			st.add_vertex(q[0])
	var mi := MeshInstance3D.new()
	mi.add_to_group("next_fx")
	mi.mesh = st.commit()
	var m := glow(col, 0.9)
	m.vertex_color_use_as_albedo = true
	mi.material_override = m
	mi.position = pos
	mi.rotation = Vector3(0.12, yaw, 0.35 if mirror else -0.35)
	mi.scale = Vector3.ONE * 0.8
	parent.add_child(mi)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * 1.1, 0.18)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.2)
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
