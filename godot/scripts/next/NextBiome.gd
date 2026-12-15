extends RefCounted
## BIOMES du NEXT Mode : chaque monde a son sol, ses murs, ses piliers, son architecture, sa lumière,
## son atmosphère et ses particules. Le campement (hub) est le biome 7.
## Décor purement visuel : posé contre les murs ou hors de la salle, jamais haut dans la zone de jeu
## (aucun obstacle visible qui n'existerait pas dans la simulation 2D).

const Kit := preload("res://scripts/next/NextKit.gd")
const GROUND := preload("res://scripts/next/next_ground.gdshader")

## a/b : pierre ; glow : lueur ; sky : fond ; amb/sun : lumières ; fire : flammes ; fog ; part : particules
const DATA := [
	{"a": Color(0.5, 0.42, 0.32), "b": Color(0.27, 0.22, 0.18), "glow": Color(1.0, 0.6, 0.2), "g": 0.0, "sky": Color(0.05, 0.035, 0.025), "amb": Color(0.55, 0.47, 0.4), "sun": Color(1.0, 0.86, 0.66), "fire": Color(1.0, 0.58, 0.24), "fog": 0.014, "part": "dust", "pc": Color(0.9, 0.75, 0.5)},
	{"a": Color(0.4, 0.46, 0.58), "b": Color(0.2, 0.24, 0.34), "glow": Color(0.45, 0.85, 1.0), "g": 0.0, "sky": Color(0.03, 0.05, 0.085), "amb": Color(0.42, 0.52, 0.68), "sun": Color(0.7, 0.85, 1.0), "fire": Color(0.4, 0.8, 1.0), "fog": 0.016, "part": "snow", "pc": Color(0.9, 0.97, 1.0)},
	{"a": Color(0.4, 0.24, 0.2), "b": Color(0.17, 0.09, 0.08), "glow": Color(1.0, 0.36, 0.05), "g": 3.2, "sky": Color(0.1, 0.02, 0.01), "amb": Color(0.62, 0.36, 0.3), "sun": Color(1.0, 0.62, 0.42), "fire": Color(1.0, 0.4, 0.1), "fog": 0.015, "part": "ember", "pc": Color(1.0, 0.5, 0.12)},
	{"a": Color(0.53, 0.49, 0.41), "b": Color(0.3, 0.28, 0.25), "glow": Color(0.5, 1.0, 0.5), "g": 0.0, "sky": Color(0.03, 0.055, 0.03), "amb": Color(0.46, 0.5, 0.5), "sun": Color(1.0, 0.92, 0.74), "fire": Color(1.0, 0.76, 0.4), "fog": 0.014, "part": "spore", "pc": Color(0.65, 1.0, 0.45)},
	{"a": Color(0.2, 0.2, 0.42), "b": Color(0.07, 0.06, 0.18), "glow": Color(0.5, 0.55, 1.0), "g": 2.2, "sky": Color(0.015, 0.01, 0.05), "amb": Color(0.45, 0.42, 0.75), "sun": Color(0.75, 0.75, 1.0), "fire": Color(0.5, 0.5, 1.0), "fog": 0.01, "part": "star", "pc": Color(0.8, 0.85, 1.0)},
	{"a": Color(0.82, 0.78, 0.68), "b": Color(0.5, 0.44, 0.36), "glow": Color(1.0, 0.85, 0.4), "g": 0.0, "sky": Color(0.16, 0.12, 0.07), "amb": Color(0.6, 0.55, 0.46), "sun": Color(1.0, 0.92, 0.7), "fire": Color(1.0, 0.8, 0.35), "fog": 0.01, "part": "mote", "pc": Color(1.0, 0.88, 0.5)},
	{"a": Color(0.2, 0.19, 0.24), "b": Color(0.07, 0.065, 0.09), "glow": Color(0.65, 0.18, 1.0), "g": 1.7, "sky": Color(0.015, 0.005, 0.025), "amb": Color(0.48, 0.47, 0.58), "sun": Color(0.96, 0.9, 1.0), "fire": Color(0.7, 0.25, 1.0), "fog": 0.02, "part": "ash", "pc": Color(0.6, 0.3, 0.9)},
	{"a": Color(0.42, 0.38, 0.42), "b": Color(0.25, 0.22, 0.27), "glow": Color(1.0, 0.6, 0.2), "g": 0.0, "sky": Color(0.04, 0.035, 0.06), "amb": Color(0.5, 0.46, 0.52), "sun": Color(0.9, 0.85, 1.0), "fire": Color(1.0, 0.6, 0.28), "fog": 0.012, "part": "dust", "pc": Color(1.0, 0.7, 0.4)},
]

static func data(w: int) -> Dictionary:
	return DATA[clampi(w, 0, DATA.size() - 1)]

static func ground(w: int, wall := false) -> ShaderMaterial:
	var d := data(w)
	var m := ShaderMaterial.new()
	m.shader = GROUND
	m.set_shader_parameter("style", w if w < 7 else 0)
	var k := 0.8 if wall else 1.0
	m.set_shader_parameter("col_a", Color(d.a.r * k, d.a.g * k, d.a.b * k))
	m.set_shader_parameter("col_b", Color(d.b.r * k, d.b.g * k, d.b.b * k))
	m.set_shader_parameter("col_glow", d.glow)
	m.set_shader_parameter("glow", d.g)
	m.set_shader_parameter("cheap", Kit.quality() <= 0)
	m.set_shader_parameter("carved", wall and Kit.quality() > 0)
	m.set_shader_parameter("wet", 0.0 if wall else float([0.34, 0.0, 0.0, 0.42, 0.0, 0.0, 0.0, 0.3][clampi(w, 0, 7)]))   # grottes, ruines, camp
	var far := PackedVector4Array()
	for i in 6:
		far.append(Vector4(0, 0, 9, 0))
	m.set_shader_parameter("waves", far)
	return m

## Matériaux partagés au sein d'une salle (indispensable à la fusion des maillages du décor).
static var _cache := {}

static func _km(col: Color, kind := "stone", rough := 0.8, metal := 0.0, tile := 0.8) -> StandardMaterial3D:
	var k := [col, kind, rough, metal, tile]
	if not _cache.has(k):
		_cache[k] = Kit.mat(col, kind, rough, metal, tile)
	return _cache[k]

static func stone(w: int, dark := 1.0) -> StandardMaterial3D:
	var c: Color = data(w).a
	return _km(Color(c.r * dark, c.g * dark, c.b * dark), "stone", 0.9, 0.0, 0.7)

static func glow_mat(col: Color, e := 2.0) -> StandardMaterial3D:
	var k := ["glow", col, e]
	if _cache.has(k):
		return _cache[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = e
	_cache[k] = m
	return m

## Croûte de lave (une image, calculée une fois) : plaques froides, joints brûlants, bord éteint.
static func lava_crust() -> StandardMaterial3D:
	if _cache.has("crust"):
		return _cache["crust"]
	var n := FastNoiseLite.new()
	n.seed = 11
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	n.frequency = 0.045
	n.domain_warp_enabled = true
	n.domain_warp_amplitude = 9.0
	var px := 128
	var im := Image.create(px, px, true, Image.FORMAT_RGB8)
	for y in px:
		for x in px:
			var c := Vector2(x, y) / (px - 1.0) * 2.0 - Vector2.ONE
			var out := maxf(absf(c.x), absf(c.y))
			var joint := 1.0 - smoothstep(0.0, 0.3, n.get_noise_2d(x, y) + 1.0)
			var heat := joint * (1.0 - smoothstep(0.55, 0.96, out)) + 0.55 * (1.0 - smoothstep(0.1, 0.7, c.length()))
			heat = clampf(heat, 0.0, 1.0)
			im.set_pixel(x, y, Color(heat, heat * heat * 0.5, heat * heat * heat * 0.12))
	im.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.09, 0.05, 0.045)
	m.roughness = 0.8
	m.emission_enabled = true
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission = Color.WHITE
	m.emission_texture = ImageTexture.create_from_image(im)
	m.emission_energy_multiplier = 2.4
	_cache["crust"] = m
	return m

# ------------------------------------------------------------------ lumière et atmosphère
## Ce que les métaux et les surfaces lisses REFLÈTENT : voûte sombre, nappe claire au zénith, foyers chauds
## à l'horizon. Sans lui, armures et lames ne renvoyaient qu'un aplat gris. Jamais affiché comme fond.
static func reflect(env: Environment, sky: Color, light: Color, fire: Color) -> void:
	if Kit.quality() <= 0:
		return
	var im := Image.create_empty(64, 32, false, Image.FORMAT_RGBH)
	for y in 32:
		var v := y / 31.0                                  # 0 zénith, 1 nadir
		for x in 64:
			var u := x / 64.0
			var c := sky.lerp(light, 0.10 + 0.22 * (1.0 - v)) * (1.0 if v < 0.5 else 0.6)
			var top := exp(-pow((v - 0.20) * 7.0, 2.0)) * pow(maxf(0.0, cos((u - 0.3) * TAU)), 3.0)
			var rim := exp(-pow((v - 0.42) * 12.0, 2.0)) * pow(maxf(0.0, cos((u - 0.8) * TAU)), 6.0)
			var glow := exp(-pow((v - 0.52) * 14.0, 2.0)) * pow(absf(sin(u * TAU * 2.0)), 8.0)
			im.set_pixel(x, y, c + light * (2.2 * top + 1.3 * rim) + fire * 0.9 * glow)
	var pm := PanoramaSkyMaterial.new()
	pm.panorama = ImageTexture.create_from_image(im)
	var s := Sky.new()
	s.sky_material = pm
	s.process_mode = Sky.PROCESS_MODE_QUALITY
	s.radiance_size = Sky.RADIANCE_SIZE_64 if Kit.quality() == 1 else Sky.RADIANCE_SIZE_128
	env.sky = s
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

## Contre-jour froid, venu du fond de la salle : il ourle têtes et épaules et les décolle du sol.
static func back_light(w: int) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.rotation = Vector3(deg_to_rad(-32.0), deg_to_rad(190.0), 0.0)
	l.light_energy = 0.38
	l.light_color = (data(w).sky as Color).lerp(Color(0.62, 0.78, 1.0), 0.75)
	l.light_specular = 1.4
	l.shadow_enabled = false
	return l

static func environment(w: int) -> Environment:
	_cache.clear()
	Kit.shots.clear()
	var d := data(w)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = d.sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = d.amb
	env.ambient_light_energy = 0.85 if w == 4 or w == 6 else 0.5     # biomes très sombres : lisibilité
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	reflect(env, d.sky, d.sun, d.fire)
	var g := Kit.gfx()
	env.glow_enabled = g.glow
	env.glow_intensity = 0.7
	env.fog_enabled = true
	env.fog_light_color = (d.sky as Color).lerp(d.glow, 0.12)
	env.fog_density = d.fog
	if GameData.Gfx.full_renderer():        # absents du moteur mobile de Godot
		env.ssao_enabled = g.ssao
		env.ssao_radius = 0.9
		env.ssao_intensity = 2.0
		env.ssil_enabled = g.ssil           # rebond de lumière : les flammes teintent les pierres voisines
		env.ssil_intensity = 0.8
		if g.volumetric:                    # brume qui prend la lumière des braseros
			env.volumetric_fog_enabled = true
			env.volumetric_fog_density = float(d.fog) * 0.9
			env.volumetric_fog_albedo = (d.sky as Color).lerp(Color(0.8, 0.8, 0.8), 0.45)
			env.volumetric_fog_length = 40.0
			env.volumetric_fog_ambient_inject = 0.15
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.1
	return env

static func sun(w: int) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.rotation = Vector3(deg_to_rad(-58.0), deg_to_rad(28.0), 0.0)
	l.light_energy = 1.05
	l.light_color = data(w).sun
	var g := Kit.gfx()
	l.shadow_enabled = int(g.sun_shadow) > 0
	l.directional_shadow_max_distance = maxf(10.0, g.shadow_dist)
	# Une seule carte : la caméra reste à distance presque fixe, toute la scène tombait dans la même des quatre
	# cascades par défaut, mais chaque objet était redessiné dans plusieurs d'entre elles.
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	return l

## Particules d'ambiance réparties dans tout le volume de la salle.
static func particles(w: int, size: Vector3, center: Vector3) -> CPUParticles3D:
	var d := data(w)
	var p := CPUParticles3D.new()
	var b := BoxMesh.new()
	b.size = Vector3.ONE
	p.mesh = b
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(d.pc.r, d.pc.g, d.pc.b, 0.75)
	p.material_override = m
	p.amount = maxi(10, int(70 * GameData.particle_scale()))
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(size.x * 0.5, 1.6, size.z * 0.5)
	p.position = center + Vector3(0, 1.8, 0)
	p.scale_amount_min = 0.02
	p.scale_amount_max = 0.05
	p.direction = Vector3(0.4, 1, 0.2)
	p.spread = 60.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.2
	match str(d.part):
		"snow":
			p.gravity = Vector3(0.05, -0.25, 0)
			p.position.y += 2.0
		"ember":
			p.gravity = Vector3(0, 0.3, 0)
			p.scale_amount_max = 0.07
			p.position.y -= 1.2
		"ash":
			p.gravity = Vector3(0, 0.12, 0)
			p.scale_amount_max = 0.08
		"spore", "mote":
			p.scale_amount_max = 0.065
	return p

# ------------------------------------------------------------------ construction
class Deco:
	extends RefCounted
	var root: Node3D
	func part(mesh: Mesh, m: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var sc: Array = Kit.deco(mesh, m, hash(pos))       # gabarit sculpté, sinon forme simple
		mi.mesh = mesh if sc.is_empty() else sc[0]
		mi.material_override = m
		mi.position = pos
		mi.basis = Basis.from_euler(rot) * Basis.from_scale(scl) * (Basis.IDENTITY if sc.is_empty() else sc[1] as Basis)
		# Niveau de détail du décor : les menus éléments (cailloux, touffes, éclats) ne portent pas
		# d'ombre et s'effacent au loin ; plus près encore en qualité basse.
		var sz := mesh.get_aabb().size * scl
		var big := maxf(sz.x, maxf(sz.y, sz.z))
		if big < 0.45:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = float(Kit.gfx().small_range)
			mi.visibility_range_end_margin = 2.0
		root.add_child(mi)
		return mi
	func box(s: Vector3, m: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
		var b := BoxMesh.new()
		b.size = s
		return part(b, m, pos, rot)
	func cone(r: float, h: float, m: Material, pos: Vector3, rot := Vector3.ZERO, seg := 6, top := 0.0) -> MeshInstance3D:
		var c := CylinderMesh.new()
		c.top_radius = top
		c.bottom_radius = r
		c.height = h
		c.radial_segments = seg
		c.rings = 1
		return part(c, m, pos, rot)
	func ball(r: float, m: Material, pos: Vector3, scl := Vector3.ONE) -> MeshInstance3D:
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = 10
		s.rings = 5
		return part(s, m, pos, Vector3.ZERO, scl)
	func rod(p0: Vector3, p1: Vector3, r: float, m: Material) -> void:
		var v := p1 - p0
		var mi := cone(r, v.length(), m, (p0 + p1) * 0.5, Vector3.ZERO, 6, r * 0.6)
		var y := v.normalized()
		var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT).normalized()
		mi.basis = Basis(x, y, x.cross(y)) * mi.basis

## Décor complet d'une salle : architecture murale, éléments au sol, horizon.
## `r` : rectangle de la salle en mètres (x, z) ; `gaps` : milieux des portes [{side, at}].
static func decorate(parent: Node3D, w: int, r: Rect2, gaps: Array, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var k := Deco.new()
	k.root = Node3D.new()
	parent.add_child(k.root)
	_horizon(k, w, r, rng)
	var step := 2.6
	# Murs nord, est, ouest : un motif d'architecture tous les ~2,6 m, sauf devant les portes.
	var nx := int(r.size.x / step)
	for i in nx:
		var x := r.position.x + (i + 0.5) * r.size.x / nx
		if not _near_gap(gaps, "north", x):
			_wall_motif(k, w, Vector3(x, 0, r.position.y + 0.62), 0.0, rng, i)
	var nz := int(r.size.y / step)
	for i in nz:
		var z := r.position.y + (i + 0.5) * r.size.y / nz
		for side in ["west", "east"]:
			if not _near_gap(gaps, side, z):
				_wall_motif(k, w, Vector3(r.position.x + 0.62 if side == "west" else r.end.x - 0.62, 0, z), PI * 0.5 if side == "west" else -PI * 0.5, rng, i + 1)
	# Éléments bas éparpillés (contre les murs surtout) + détails au ras du sol.
	for i in int(Kit.gfx().decor):
		var edge := rng.randf() < 0.75
		var p := Vector3(rng.randf_range(r.position.x + 0.9, r.end.x - 0.9), 0, rng.randf_range(r.position.y + 0.9, r.end.y - 0.9))
		if edge:
			match rng.randi() % 4:
				0: p.z = r.position.y + rng.randf_range(0.75, 1.2)
				1: p.z = r.end.y - rng.randf_range(0.75, 1.1)
				2: p.x = r.position.x + rng.randf_range(0.75, 1.2)
				_: p.x = r.end.x - rng.randf_range(0.75, 1.2)
		if _blocks_gap(gaps, p):
			continue
		_floor_detail(k, w, p, rng, edge)
	if w <= 6:
		_centre_piece(k, w, r, seed_v)
	Kit.bake(k.root)

## Centre de salle : il restait nu. Une pièce posée À PLAT (6 cm au plus), pour ne jamais passer pour un
## obstacle : rosace de dalles dans les mondes bâtis, cercle de pierres plates dans la grotte et les ruines.
## Tirage à part, pour ne pas déplacer le reste du décor.
static func _centre_piece(k: Deco, w: int, r: Rect2, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v + 7919
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	var rad := clampf(minf(r.size.x, r.size.y) * 0.16, 0.9, 1.7)
	var spin := rng.randf() * TAU
	var m := stone(w, 0.62)
	var m2 := stone(w, 0.85)
	if w == 0 or w == 3:
		for i in 9:                                       # pierres plates en cercle, une manquante
			if i == rng.randi() % 9:
				continue
			var an := spin + TAU * i / 9.0
			k.ball(0.22, stone(w, 0.5), c + Vector3(sin(an), 0, cos(an)) * rad, Vector3(rng.randf_range(1.0, 1.5), 0.26, rng.randf_range(0.8, 1.2)))
		k.ball(0.34, m, c + Vector3(0.1, 0, -0.05), Vector3(1.3, 0.1, 1.0))
		if w == 3:
			var moss := _km(Color(0.17, 0.26, 0.1), "cloth", 1.0)
			for i in 4:
				var an := rng.randf() * TAU
				k.ball(0.3, moss, c + Vector3(sin(an), 0, cos(an)) * rad * rng.randf_range(0.3, 0.9), Vector3(1.4, 0.06, 1.0))
		return
	k.cone(rad, 0.02, m, c + Vector3(0, 0.01, 0), Vector3(0, spin, 0), 24, rad)                     # disque usé
	k.cone(rad * 0.9, 0.024, m2, c + Vector3(0, 0.012, 0), Vector3(0, spin, 0), 24, rad * 0.9)
	var accent: Material = m
	match w:
		2: accent = _km(Color(0.1, 0.07, 0.07), "metal", 0.35, 0.2)
		5: accent = _km(Color(0.95, 0.74, 0.3), "metal", 0.3, 0.7)
		6: accent = _km(Color(0.1, 0.08, 0.14), "stone", 0.6)      # pas de lueur : elle se lirait comme un sort
	for i in 8:                                           # rayons de la rosace
		var an := spin + TAU * i / 8.0
		k.box(Vector3(0.06, 0.03, rad * 0.62), accent, c + Vector3(sin(an), 0, cos(an)) * rad * 0.5 + Vector3(0, 0.015, 0), Vector3(0, an, 0))
	k.cone(rad * 0.22, 0.032, accent, c + Vector3(0, 0.016, 0), Vector3(0, spin, 0), 8, rad * 0.22)
	k.cone(rad * 0.14, 0.036, m2, c + Vector3(0, 0.018, 0), Vector3(0, spin + 0.39, 0), 8, rad * 0.14)
	if w == 1:                                            # le givre a mangé un bord
		k.ball(rad * 0.45, _km(Color(0.86, 0.93, 1.0), "stone", 0.55), c + Vector3(sin(spin), 0, cos(spin)) * rad * 0.7, Vector3(1.4, 0.05, 0.9))
	for i in 3:                                           # dalles fendues, éclats au ras du sol
		var an := rng.randf() * TAU
		k.box(Vector3(rng.randf_range(0.12, 0.22), 0.03, rng.randf_range(0.08, 0.16)), m, c + Vector3(sin(an), 0, cos(an)) * rad * rng.randf_range(1.05, 1.3) + Vector3(0, 0.015, 0), Vector3(0, rng.randf() * TAU, 0))

static func _near_gap(gaps: Array, side: String, v: float) -> bool:
	for g in gaps:
		if g.side == side and absf(g.at - v) < 2.1:
			return true
	return false

static func _blocks_gap(gaps: Array, p: Vector3) -> bool:
	for g in gaps:
		if Vector2(p.x, p.z).distance_to(g.pos) < 2.4:
			return true
	return false

const LIQUID := preload("res://scripts/next/next_liquid.gdshader")

## Autour de la salle : lac gelé, mer de lave, marais des ruines (surface animée).
static func _liquid(w: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = LIQUID
	m.set_shader_parameter("deep", [Color.BLACK, Color(0.05, 0.12, 0.2), Color(0.22, 0.03, 0.01), Color(0.03, 0.1, 0.07)][w])
	m.set_shader_parameter("crest", [Color.BLACK, Color(0.4, 0.65, 0.8), Color(1.0, 0.45, 0.08), Color(0.2, 0.4, 0.25)][w])
	m.set_shader_parameter("glow", 1.6 if w == 2 else 0.0)
	m.set_shader_parameter("speed", 0.15 if w == 1 else (0.5 if w == 2 else 1.0))
	return m

## Au-delà des murs : le monde continue (sol en contrebas, reliefs, ciel du biome).
static func _horizon(k: Deco, w: int, r: Rect2, rng: RandomNumberGenerator) -> void:
	var d := data(w)
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	var dark := stone(w, 0.35)
	var lit := glow_mat(d.glow, 1.4)
	if w != 4 and w != 6:     # abysse et néant : on flotte dans le vide
		var pm := PlaneMesh.new()
		pm.size = r.size + Vector2(60, 60)
		k.part(pm, _liquid(w) if w in [1, 2, 3] else ground(w, true), c + Vector3(0, -2.5, 0))
	for i in 34:
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a), 0, sin(a))
		if dir.z > 0.35:      # côté caméra : rien de haut
			continue
		var p := c + Vector3(dir.x * (r.size.x * 0.5 + rng.randf_range(2.0, 9.0)), -2.5, dir.z * (r.size.y * 0.5 + rng.randf_range(2.0, 9.0)))
		var h := rng.randf_range(3.5, 8.0)
		match w:
			0: k.cone(rng.randf_range(0.7, 1.7), h, dark, p + Vector3(0, h * 0.5, 0), Vector3(0, a, 0), 7, 0.15)
			1:
				k.cone(rng.randf_range(0.4, 1.0), h, dark if i % 2 == 0 else lit, p + Vector3(0, h * 0.5, 0), Vector3(rng.randf_range(-0.15, 0.15), a, 0), 5)
			2:
				k.cone(rng.randf_range(0.6, 1.4), h, dark, p + Vector3(0, h * 0.5, 0), Vector3(0, a, rng.randf_range(-0.2, 0.2)), 5)
				k.ball(rng.randf_range(0.3, 0.8), lit, p + Vector3(0.8, 0.1, 0.4), Vector3(1.6, 0.3, 1.6))
			3:
				k.cone(0.55, h * 0.8, dark, p + Vector3(0, h * 0.4, 0), Vector3(0, a, rng.randf_range(-0.12, 0.12)), 10, 0.5)
				k.ball(1.1, _km(Color(0.14, 0.26, 0.09), "cloth", 1.0), p + Vector3(0.6, 0.4, 0.5), Vector3(1.4, 0.8, 1.2))
			4:
				k.cone(rng.randf_range(0.2, 0.6), h * 0.4, lit if i % 3 == 0 else dark, p + Vector3(0, rng.randf_range(0.0, 5.0), 0), Vector3(rng.randf(), a, rng.randf()), 5)
				k.ball(0.06, glow_mat(Color(0.9, 0.95, 1.0), 3.0), p + Vector3(rng.randf_range(-3, 3), rng.randf_range(-4, 5), rng.randf_range(-3, 3)))
			5: k.cone(0.5, h + 1.0, stone(w, 0.8), p + Vector3(0, h * 0.5, 0), Vector3.ZERO, 14, 0.42)
			6:
				k.rod(p + Vector3(0, -3, 0), p + Vector3(rng.randf_range(-1, 1), h * 0.6, rng.randf_range(-1, 1)), 0.5, dark)
				if i % 3 == 0:
					k.ball(0.12, lit, p + Vector3(0, h * 0.65, 0))
			_: k.cone(1.2, h, _km(Color(0.09, 0.14, 0.1), "cloth", 1.0), p + Vector3(0, h * 0.5, 0), Vector3.ZERO, 8)

## Motif mural (repère local : +Z vers l'intérieur de la salle). `i` alterne les variantes.
static func _wall_motif(k: Deco, w: int, at: Vector3, yaw: float, rng: RandomNumberGenerator, i: int) -> void:
	var d := data(w)
	var b := Basis(Vector3.UP, yaw)
	var R := Vector3(0, yaw, 0)
	var P := func(x: float, y: float, z: float) -> Vector3: return at + b * Vector3(x, y, z)
	var st := stone(w, 0.75)
	var glow := glow_mat(d.glow, 2.0)
	match w:
		0:    # CAVERNES : étais de mine, stalagmites, filons
			if i % 3 == 0:
				var wood := _km(Color(0.36, 0.24, 0.14), "wood", 0.9)
				for s in [-0.8, 0.8]:
					k.box(Vector3(0.2, 2.6, 0.2), wood, P.call(s, 1.3, 0.1), R)
					k.rod(P.call(s * 0.98, 2.0, 0.12), P.call(s * 0.6, 2.45, 0.12), 0.06, wood)   # jambettes : l'étai porte vraiment
				k.box(Vector3(2.1, 0.24, 0.26), wood, P.call(0, 2.55, 0.1), R)
				k.box(Vector3(0.14, 0.2, 0.14), _km(Color(0.2, 0.2, 0.22), "metal", 0.4, 0.6), P.call(0.45, 2.3, 0.22), R)
				k.ball(0.07, glow_mat(Color(1.0, 0.7, 0.3), 1.6), P.call(0.45, 2.3, 0.22))
			else:
				for q in 3:
					var h := rng.randf_range(0.5, 1.7)
					k.cone(rng.randf_range(0.2, 0.36), h, st, P.call(rng.randf_range(-1, 1), h * 0.5, rng.randf_range(-0.05, 0.15)), Vector3(0, rng.randf() * 6.0, 0), 6, 0.04)
				if i % 2 == 0:    # filon : une veine de roche plaquée au mur, sertie d'éclats d'or
					var ox := rng.randf_range(-0.4, 0.4)
					var vein := [Vector3(ox - 0.5, 0.7, 0.0), Vector3(ox - 0.1, 1.15, 0.0), Vector3(ox + 0.2, 1.45, 0.0), Vector3(ox + 0.55, 1.95, 0.0)]
					for q in 9:                           # traînée de roche sombre aplatie contre le mur
						var t := q / 8.0 * 2.99
						var a: Vector3 = vein[int(t)].lerp(vein[int(t) + 1], t - int(t))
						k.ball(rng.randf_range(0.13, 0.19), stone(w, 0.5), P.call(a.x, a.y, 0.0), Vector3(1.2, 0.9, 0.35))
					for q in 6:
						var t := rng.randf() * 2.99
						var a: Vector3 = vein[int(t)].lerp(vein[int(t) + 1], t - int(t))
						k.ball(rng.randf_range(0.04, 0.07), glow_mat(Color(1.0, 0.75, 0.25), 1.2), P.call(a.x, a.y, 0.1), Vector3(1.0, 0.7, 0.5))
		1:    # CRYPTES GELÉES : niches voûtées à crâne, stalactites de glace
			if i % 2 == 0:
				k.box(Vector3(1.1, 1.5, 0.1), _km(Color(0.05, 0.06, 0.1)), P.call(0, 1.15, -0.02), R)
				for s in [-0.62, 0.62]:
					k.box(Vector3(0.18, 1.7, 0.26), st, P.call(s, 0.85, 0.04), R)
				k.box(Vector3(1.5, 0.22, 0.3), st, P.call(0, 1.85, 0.04), R)
				var bone := _km(Color(0.82, 0.84, 0.82), "wood", 0.8)
				k.ball(0.17, bone, P.call(0, 0.75, 0.1))
				for s in [-0.06, 0.06]:
					k.ball(0.035, glow, P.call(s, 0.78, 0.25))
				for q in 4:
					k.rod(P.call(-0.35, 0.42 + q * 0.06, 0.1), P.call(0.35, 0.46, 0.15), 0.045, bone)
			for q in 5:
				var h := rng.randf_range(0.3, 0.9)
				k.cone(0.09, h, glow_mat(Color(0.55, 0.82, 1.0), 0.5), P.call(-1.1 + q * 0.5, 2.25 - h * 0.5, 0.1), Vector3(PI, 0, 0), 5)
		2:    # ENFERS : coulées de lave, pieux d'obsidienne, chaînes
			if i % 3 == 0:
				var crust := _km(Color(0.12, 0.07, 0.06), "stone", 0.9)
				k.ball(0.34, crust, P.call(0, 2.15, 0.05), Vector3(1.3, 0.8, 0.6))                # bouche d'où sort la lave
				k.ball(0.2, glow_mat(Color(1.0, 0.55, 0.1), 3.0), P.call(0, 2.1, 0.17), Vector3(1.2, 0.6, 0.4))
				for q in 5:                                                                     # ruissellement qui s'élargit
					var y := 1.9 - q * 0.42
					var wd := 0.22 + q * 0.06
					k.ball(wd, glow_mat(Color(1.0, 0.42 + q * 0.02, 0.06), 2.6), P.call(sin(q * 1.9) * 0.08, y, 0.04), Vector3(1.0, 1.25, 0.25))
					for s in [-1, 1]:
						k.ball(0.07, crust, P.call(sin(q * 1.9) * 0.08 + s * (wd + 0.02), y, 0.06), Vector3(0.8, 2.6, 0.8))
				k.ball(0.62, glow_mat(Color(1.0, 0.5, 0.1), 2.2), P.call(0, 0.03, 0.15), Vector3(1.2, 0.08, 0.6))
				for s in [-0.5, 0.5]:
					k.box(Vector3(0.28, 2.4, 0.3), st, P.call(s, 1.2, 0.02), R)
			else:
				for q in 4:
					var h := rng.randf_range(0.7, 2.1)
					k.cone(0.19, h, _km(Color(0.09, 0.06, 0.07), "metal", 0.25, 0.3), P.call(-0.9 + q * 0.6, h * 0.5, 0.05), Vector3(0.12, rng.randf(), rng.randf_range(-0.2, 0.2)), 5)
		3:    # RUINES : colonnes brisées, lianes, fougères
			if i % 2 == 0:
				var h := rng.randf_range(1.0, 2.7)
				k.cone(0.34, 0.2, st, P.call(0, 0.1, 0.1), Vector3.ZERO, 12, 0.34)
				k.cone(0.27, h, stone(w, 0.95), P.call(0, h * 0.5 + 0.2, 0.1), Vector3.ZERO, 12, 0.24)
			var leaf := _km(Color(0.2, 0.42, 0.12), "cloth", 1.0)
			k.box(Vector3(2.5, 0.2, 0.34), stone(w, 0.85), P.call(0, 2.42, 0.08), R)          # corniche qui porte les lianes
			for q in 4:
				k.box(Vector3(0.3, 0.16, 0.3), stone(w, 0.7), P.call(-1.0 + q * 0.66 + rng.randf_range(-0.1, 0.1), 2.27, 0.12), Vector3(0, 0, rng.randf_range(-0.2, 0.2)))
			for q in 3:
				var x := rng.randf_range(-1.1, 1.1)
				k.rod(P.call(x, 2.36, 0.12), P.call(x + 0.05, 1.1, 0.12), 0.025, _km(Color(0.25, 0.3, 0.12), "wood", 1.0))
				var y := 2.25
				for s in 5:
					k.ball(0.11, leaf, P.call(x + sin(s * 1.7 + q) * 0.08, y, 0.12), Vector3(1.2, 0.7, 0.6))
					y -= rng.randf_range(0.2, 0.34)
			for q in 5:
				k.cone(0.05, 0.45, leaf, P.call(rng.randf_range(-1, 1), 0.2, 0.25), Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5)), 4)
		4:    # ABYSSE : grappes de cristaux, monolithes gravés
			if i % 3 == 0:
				k.box(Vector3(1.0, 0.18, 0.5), stone(w, 0.5), P.call(0, 0.09, 0.05), R)              # gradins
				k.box(Vector3(0.84, 0.16, 0.42), stone(w, 0.55), P.call(0, 0.26, 0.05), R)
				k.box(Vector3(0.7, 2.3, 0.3), stone(w, 0.6), P.call(0, 1.49, 0.05), R)
				k.cone(0.5, 0.36, stone(w, 0.6), P.call(0, 2.82, 0.05), Vector3(0, PI * 0.25, 0), 4)   # pointe en pyramide
				var faint := glow_mat(d.glow, 0.9)
				for q in 4:                               # glyphes : un trait, un anneau, une barre courte
					var gy := 0.75 + q * 0.5
					match (q + i) % 3:
						0: k.box(Vector3(0.05, 0.3, 0.02), glow, P.call(0, gy, 0.205), R); k.box(Vector3(0.26, 0.04, 0.02), faint, P.call(0, gy - 0.12, 0.205), R)
						1: k.cone(0.12, 0.02, glow, P.call(0, gy, 0.205), Vector3(PI * 0.5, 0, 0), 8, 0.12); k.ball(0.04, faint, P.call(0, gy, 0.22))
						_: for s in [-0.1, 0.1]: k.box(Vector3(0.04, 0.26, 0.02), glow, P.call(s, gy, 0.205), Vector3(0, 0, s * 3.0))
			else:
				for q in 5:
					var h := rng.randf_range(0.4, 1.7)
					k.cone(0.15, h, glow_mat(Color(0.45, 0.4, 0.95) if q % 2 == 0 else Color(0.3, 0.65, 1.0), 0.9), P.call(rng.randf_range(-0.8, 0.8), h * 0.4, 0.05), Vector3(rng.randf_range(-0.1, 0.4), 0, rng.randf_range(-0.4, 0.4)), 5)
		5:    # SANCTUAIRE : pilastres cannelés, bannières, soleils d'or
			var gold := _km(Color(0.95, 0.74, 0.3), "metal", 0.3, 0.7)
			if i % 2 == 0:
				k.cone(0.26, 2.7, stone(w, 1.0), P.call(0, 1.35, 0.1), Vector3.ZERO, 14, 0.24)
				for y in [0.1, 2.65]:
					k.box(Vector3(0.72, 0.2, 0.6), gold, P.call(0, y, 0.1), R)
			else:
				k.box(Vector3(0.95, 1.7, 0.05), _km(Color(0.62, 0.12, 0.16), "cloth", 0.9), P.call(0, 1.25, 0.06), R)
				k.box(Vector3(1.15, 0.09, 0.1), gold, P.call(0, 2.12, 0.08), R)
				k.ball(0.22, gold, P.call(0, 1.4, 0.09), Vector3(1, 1, 0.3))
				for q in 8:
					var an := TAU * q / 8.0
					k.ball(0.05, gold, P.call(sin(an) * 0.34, 1.4 + cos(an) * 0.34, 0.09))
		6:    # NÉANT : racines de nuit, yeux, éclats suspendus
			for q in 3:
				var x := rng.randf_range(-1.0, 1.0)
				k.rod(P.call(x, 0, 0.1), P.call(x + rng.randf_range(-0.5, 0.5), rng.randf_range(1.2, 2.6), -0.1), 0.17, _km(Color(0.1, 0.06, 0.15), "wood", 0.8))
			if i % 2 == 0:
				k.ball(0.2, _km(Color(0.06, 0.03, 0.09)), P.call(0, 1.5, 0.05))
				k.ball(0.13, glow_mat(Color(0.95, 0.25, 0.75), 2.4), P.call(0, 1.5, 0.17), Vector3(1.3, 0.7, 0.6))
			else:
				k.cone(0.14, 0.7, glow, P.call(0, 2.3, 0.1), Vector3(0.3, 0, 0.5), 4)
		_:    # CAMPEMENT : palissade, fanions
			var wood := _km(Color(0.34, 0.23, 0.14), "wood", 0.9)
			for q in 4:
				k.cone(0.2, 2.6 + 0.2 * (q % 2), wood, P.call(-0.95 + q * 0.63, 1.3, 0.0), Vector3.ZERO, 7, 0.17)
				k.cone(0.17, 0.35, wood, P.call(-0.95 + q * 0.63, 2.75 + 0.2 * (q % 2), 0.0), Vector3.ZERO, 7)
			if i % 3 == 0:
				var red := _km(Color(0.5, 0.12, 0.14), "cloth", 0.9)
				k.box(Vector3(0.6, 1.1, 0.04), red, P.call(0, 1.6, 0.25), R)
				k.box(Vector3(0.6, 0.18, 0.05), _km(Color(0.85, 0.7, 0.35), "cloth", 0.9), P.call(0, 1.95, 0.27), R)   # bande de couleur
				k.rod(P.call(-0.42, 2.2, 0.26), P.call(0.42, 2.2, 0.26), 0.035, wood)                                     # hampe
				for sx in [-0.42, 0.42]:
					k.ball(0.05, wood, P.call(sx, 2.2, 0.26))
				for q in 3:                                                                                                # pointes du bas
					k.cone(0.1, 0.18, red, P.call(-0.2 + q * 0.2, 0.98, 0.25), Vector3(PI, 0, 0), 3)

## Détail bas (≤ 0,35 m en zone de jeu) : jamais confondu avec un obstacle.
static func _floor_detail(k: Deco, w: int, p: Vector3, rng: RandomNumberGenerator, edge: bool) -> void:
	var d := data(w)
	var s := rng.randf_range(0.7, 1.3) * (1.0 if edge else 0.6)
	var rot := Vector3(0, rng.randf() * TAU, 0)
	match w:
		0:
			for q in 3:
				k.ball(0.13 * s, stone(w, 0.8), p + Vector3(rng.randf_range(-0.2, 0.2), 0.04, rng.randf_range(-0.2, 0.2)), Vector3(1.2, 0.7, 1))
			if rng.randf() < 0.3 and edge:
				k.cone(0.03, 0.2, _km(Color(0.85, 0.8, 0.65)), p + Vector3(0.2, 0.1, 0), Vector3.ZERO, 6, 0.03)
				k.ball(0.11, glow_mat(Color(0.35, 0.8, 1.0), 0.9), p + Vector3(0.2, 0.22, 0), Vector3(1, 0.5, 1))
		1:
			if rng.randf() < 0.5:
				k.ball(0.3 * s, _km(Color(0.82, 0.9, 0.98), "cloth", 0.7), p, Vector3(1.4, 0.22, 1.1))
			else:
				var bone := _km(Color(0.8, 0.8, 0.76), "wood", 0.8)
				k.rod(p + Vector3(-0.16, 0.04, 0), p + Vector3(0.16, 0.04, 0.08), 0.04, bone)
				k.ball(0.09, bone, p + Vector3(0.12, 0.07, -0.14))
		2:
			k.cone(0.12 * s, 0.3 * s, _km(Color(0.1, 0.07, 0.07), "stone", 0.5), p + Vector3(0, 0.12 * s, 0), Vector3(rng.randf_range(-0.4, 0.4), 0, 0.2), 5)
			if rng.randf() < 0.35:
				k.ball(0.1, glow_mat(d.glow, 2.0), p + Vector3(0.18, 0.0, 0.1), Vector3(1.5, 0.35, 1.2))
		3:
			var leaf := _km(Color(0.24, 0.48, 0.14), "cloth", 1.0)
			for q in 6:
				k.cone(0.03, rng.randf_range(0.16, 0.34) * s, leaf, p + Vector3(rng.randf_range(-0.16, 0.16), 0.1, rng.randf_range(-0.16, 0.16)), Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)), 4)
			if rng.randf() < 0.2:
				k.ball(0.05, glow_mat(Color(1.0, 0.9, 0.5), 0.9), p + Vector3(0, 0.26, 0))
		4:
			k.cone(0.07 * s, 0.32 * s, glow_mat(Color(0.5, 0.5, 1.0), 1.0), p + Vector3(0, 0.12, 0), Vector3(0.3, rot.y, 0.2), 5)
		5:
			if edge and rng.randf() < 0.5:
				k.cone(0.06, 0.3, _km(Color(0.95, 0.74, 0.3), "metal", 0.3, 0.7), p + Vector3(0, 0.15, 0), Vector3.ZERO, 8, 0.1)
				k.ball(0.07, glow_mat(Color(1.0, 0.85, 0.45), 2.2), p + Vector3(0, 0.36, 0))
			else:
				k.box(Vector3(0.16, 0.02, 0.05), glow_mat(Color(1.0, 0.95, 0.8), 0.5), p + Vector3(0, 0.02, 0), rot)
		6:
			k.rod(p, p + Vector3(rng.randf_range(-0.2, 0.2), 0.3 * s, rng.randf_range(-0.2, 0.2)), 0.06, _km(Color(0.12, 0.07, 0.18), "wood", 0.8))
		_:
			k.ball(0.1 * s, stone(w, 0.8), p, Vector3(1.2, 0.7, 1))

## Pilier (obstacle RÉEL de la simulation : l'emprise au sol est exactement celle de la collision).
static func pillar(pn: Node3D, w: int, size: Vector3, seed_v: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var k := Deco.new()
	var deco := Node3D.new()
	pn.add_child(deco)
	k.root = deco
	var m := stone(w, 1.7 if w in [4, 6] else 1.15)      # biomes sombres : obstacles lisibles
	var m2 := stone(w, 1.1 if w in [4, 6] else 0.7)
	var sx := size.x
	var sz := size.z
	if w == 0:      # grotte : la pierre sort du sol, pas d'un socle taillé
		k.ball(0.5, m2, Vector3(0, 0.1, 0), Vector3(sx * 1.12, 0.75, sz * 1.12))
	else:
		k.box(Vector3(sx, 0.35, sz), m2, Vector3(0, 0.175, 0))
	match w:
		0:
			for i in 5:
				var h := rng.randf_range(1.0, 2.3) if i > 0 else 2.5
				var o := Vector3.ZERO if i == 0 else Vector3(rng.randf_range(-0.3, 0.3) * sx, 0, rng.randf_range(-0.3, 0.3) * sz)
				k.cone(minf(sx, sz) * (0.46 if i == 0 else 0.26), h, m, o + Vector3(0, h * 0.5, 0), Vector3(0, rng.randf() * 6.0, 0), 7, 0.07)
		1:
			# Colonne de crypte prise dans la glace : fût octogonal à bague sculptée, chapiteau à degrés, givre au
			# sommet, glaçons sur les quatre faces et cristaux qui montent du pied (au lieu d'une boîte à frange).
			var r := minf(sx, sz)
			var ice := glow_mat(Color(0.5, 0.82, 1.0), 0.6)
			var rime := _km(Color(0.86, 0.93, 1.0), "stone", 0.55)
			k.box(Vector3(sx * 0.86, 0.16, sz * 0.86), m, Vector3(0, 0.43, 0))
			k.cone(r * 0.34, 1.55, m, Vector3(0, 1.28, 0), Vector3(0, PI / 8.0, 0), 8, r * 0.3)
			k.cone(r * 0.37, 0.12, m2, Vector3(0, 1.2, 0), Vector3(0, PI / 8.0, 0), 8, r * 0.37)
			k.cone(r * 0.3, 0.22, m, Vector3(0, 2.15, 0), Vector3(0, PI / 8.0, 0), 8, r * 0.44)
			k.box(Vector3(sx * 0.96, 0.16, sz * 0.96), m2, Vector3(0, 2.34, 0))
			k.ball(0.5, rime, Vector3(0.05, 2.43, -0.03), Vector3(sx * 0.82, 0.18, sz * 0.78))
			for side in 4:                                   # glaçons sous le tailloir, toutes faces
				var yaw := side * PI * 0.5
				var fw := Vector3(sin(yaw), 0, cos(yaw))
				var lat := Vector3(fw.z, 0, -fw.x)
				for i in 3:
					var t := (i - 1) * 0.3 + rng.randf_range(-0.06, 0.06)
					k.cone(0.06, rng.randf_range(0.22, 0.5), ice, fw * r * 0.46 + lat * t * sx + Vector3(0, 2.2, 0), Vector3(PI, 0, 0), 5)
			for i in 5:                                      # cristaux qui gagnent le pied, d'un seul côté
				var an := rng.randf_range(-0.9, 0.9) + 0.6
				var h := rng.randf_range(0.45, 1.0) * (1.0 if i > 0 else 1.4)
				k.cone(r * 0.09, h, ice, Vector3(sin(an) * r * 0.42, 0.3 + h * 0.4, cos(an) * r * 0.42), Vector3(cos(an) * 0.45, 0, -sin(an) * 0.45), 5)
		2:
			var obs := _km(Color(0.12, 0.08, 0.08), "metal", 0.3, 0.2)
			for i in 5:
				var h := 2.4 - 0.3 * i
				k.cone(minf(sx, sz) * 0.36, h, obs, Vector3(rng.randf_range(-0.25, 0.25) * sx, h * 0.5, rng.randf_range(-0.25, 0.25) * sz), Vector3(rng.randf_range(-0.12, 0.12), rng.randf(), rng.randf_range(-0.12, 0.12)), 5)
			# Lave qui affleure au pied des aiguilles, sous une croûte craquelée : le carré orange uni se lisait
			# comme une case dangereuse.
			var pool := PlaneMesh.new()
			pool.size = Vector2(sx, sz)
			k.part(pool, lava_crust(), Vector3(0, 0.365, 0))
		3:
			k.cone(minf(sx, sz) * 0.4, 1.9, m, Vector3(0, 1.2, 0), Vector3.ZERO, 12, minf(sx, sz) * 0.35)
			k.box(Vector3(sx * 0.95, 0.22, sz * 0.95), m2, Vector3(0.05, 2.15, 0), Vector3(0.05, 0.1, 0.06))
			var moss := _km(Color(0.15, 0.23, 0.09), "cloth", 1.0)
			k.ball(0.4, moss, Vector3(-0.1, 2.24, 0), Vector3(sx * 0.9, 0.3, sz * 0.9))
			for i in 4:
				k.ball(0.15, moss, Vector3(sx * 0.3, 1.9 - i * 0.34, sz * 0.36), Vector3(1, 1.2, 0.6))
		4:
			for i in 6:
				var h := rng.randf_range(1.2, 2.6)
				var cm := glow_mat(Color(0.42, 0.36, 0.9) if i % 2 == 0 else Color(0.25, 0.55, 0.95), 0.7)
				k.cone(minf(sx, sz) * 0.24, h, cm, Vector3(rng.randf_range(-0.28, 0.28) * sx, h * 0.45, rng.randf_range(-0.28, 0.28) * sz), Vector3(rng.randf_range(-0.2, 0.2), rng.randf(), rng.randf_range(-0.2, 0.2)), 5)
		5:
			var gold := _km(Color(0.95, 0.74, 0.3), "metal", 0.3, 0.7)
			k.cone(minf(sx, sz) * 0.38, 2.0, m, Vector3(0, 1.3, 0), Vector3.ZERO, 16, minf(sx, sz) * 0.34)
			# Chapiteau : corbeille dorée évasée, tailloir de pierre, filets et rosace (au lieu d'une dalle d'or nue).
			var r := minf(sx, sz)
			k.box(Vector3(sx * 0.9, 0.08, sz * 0.9), gold, Vector3(0, 0.39, 0))
			k.cone(r * 0.34, 0.26, gold, Vector3(0, 2.14, 0), Vector3.ZERO, 16, r * 0.46)
			k.box(Vector3(sx * 0.98, 0.05, sz * 0.98), gold, Vector3(0, 2.28, 0))
			k.box(Vector3(sx, 0.16, sz), m, Vector3(0, 2.38, 0))
			k.box(Vector3(sx * 0.62, 0.03, sz * 0.62), gold, Vector3(0, 2.47, 0))
			k.box(Vector3(sx * 0.5, 0.04, sz * 0.5), m2, Vector3(0, 2.475, 0))
			k.cone(r * 0.12, 0.08, gold, Vector3(0, 2.52, 0), Vector3.ZERO, 8, r * 0.06)
		6:
			# Monolithe : trois blocs empilés et décalés, pointe brisée, une veine qui fend la pierre de haut en
			# bas avec ses ramures, un éclat suspendu et des gravats (au lieu d'un bloc à tirets).
			var rune := glow_mat(Color(0.65, 0.2, 1.0), 2.0)
			var y := 0.35
			var drift := Vector3.ZERO
			var zig := [-0.07, 0.06, -0.04, 0.05]
			for i in 3:
				var h: float = [0.95, 0.75, 0.55][i]
				var wd: float = [0.82, 0.72, 0.6][i]
				drift += Vector3(rng.randf_range(-0.04, 0.04), 0, rng.randf_range(-0.03, 0.03))
				k.box(Vector3(sx * wd, h, sz * wd), m if i != 1 else m2, drift + Vector3(0, y + h * 0.5, 0), Vector3(0, rng.randf_range(-0.06, 0.06), 0))
				var fz := drift.z + sz * wd * 0.5 + 0.012               # veine collée à la face de CE bloc
				var p0 := Vector3(drift.x + zig[i], y + 0.04, fz)
				var p1 := Vector3(drift.x + zig[i + 1], y + h - 0.04, fz)
				k.rod(p0, p1, 0.026, rune)
				if i < 2:                                               # une ramure par bloc, en travers de la face
					k.rod(p0.lerp(p1, 0.5), Vector3(drift.x + sx * wd * (0.38 if i == 0 else -0.38), y + h * 0.75, fz), 0.017, rune)
				y += h
			k.cone(sx * 0.3, 0.55, m, drift + Vector3(0.05, y + 0.22, 0), Vector3(0.12, PI / 4.0, -0.1), 4, sx * 0.08)
			# éclat suspendu : deux pointes soudées par leur base, un seul cristal
			k.cone(0.11, 0.3, rune, drift + Vector3(0.0, y + 0.85, 0.0), Vector3(0, 0.5, 0), 4, 0.0)
			k.cone(0.11, 0.2, rune, drift + Vector3(0.0, y + 0.6, 0.0), Vector3(PI, 0.5, 0), 4, 0.0)
			for i in 4:                                      # gravats au pied
				var an := rng.randf() * TAU
				k.box(Vector3.ONE * rng.randf_range(0.12, 0.24), m2, Vector3(sin(an) * sx * 0.55, 0.42, cos(an) * sz * 0.55), Vector3(rng.randf(), rng.randf(), rng.randf()))
		_:
			k.box(Vector3(sx * 0.9, 1.7, sz * 0.9), m, Vector3(0, 1.0, 0))
	# Matériaux propres à CE pilier (il devient translucide quand il masque le héros).
	var own := {}
	for c in deco.get_children():
		var src: Material = c.material_override
		if not own.has(src):
			own[src] = src.duplicate()
		c.material_override = own[src]
	var mats: Array = own.values()
	Kit.bake(deco)
	return mats

## Cadre de porte TOUJOURS visible (ouverte ou fermée) : montants, linteau, clé de voûte, seuil.
static func door_frame(parent: Node3D, w: int, side: String, center: Vector3, span: float) -> void:
	var k := Deco.new()
	k.root = Node3D.new()
	k.root.position = center
	k.root.rotation.y = {"north": 0.0, "south": PI, "west": PI * 0.5, "east": -PI * 0.5}[side]
	parent.add_child(k.root)
	var m := stone(w, 1.15)
	var m2 := stone(w, 0.55)
	var lamp := glow_mat(data(w).fire, 2.6)
	var low := side == "south"       # côté caméra : encadrement bas pour ne rien masquer
	var h := 0.95 if low else 2.9
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.5, h, 0.95), m, Vector3(s * (span * 0.5 + 0.2), h * 0.5, 0))
		k.box(Vector3(0.64, 0.22, 1.1), m2, Vector3(s * (span * 0.5 + 0.2), 0.11, 0))
		k.box(Vector3(0.62, 0.18, 1.05), m2, Vector3(s * (span * 0.5 + 0.2), h, 0))
		k.ball(0.13, lamp, Vector3(s * (span * 0.5 + 0.2), h + 0.24 if low else 1.9, 0.0 if low else 0.56))
	if not low:
		k.box(Vector3(span + 1.0, 0.5, 0.95), m, Vector3(0, 3.1, 0))
		k.box(Vector3(span + 1.3, 0.16, 1.1), m2, Vector3(0, 3.42, 0))
		k.cone(0.34, 0.6, lamp, Vector3(0, 3.1, 0.42), Vector3(PI, PI / 4, 0), 4, 0.2)
		# Passage sombre au-delà du seuil (on « voit » que ça continue).
		var black := StandardMaterial3D.new()
		black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		black.albedo_color = Color(0.01, 0.008, 0.015)
		k.box(Vector3(span, 2.85, 0.04), black, Vector3(0, 1.42, -0.7))
	var pm := PlaneMesh.new()
	pm.size = Vector2(span, 1.5)
	k.part(pm, ground(w), Vector3(0, 0.012, -0.2))
	Kit.bake(k.root)
