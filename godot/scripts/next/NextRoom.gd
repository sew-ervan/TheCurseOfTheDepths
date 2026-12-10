extends Node3D
## DÉCOR 3D d'une salle (NEXT Mode, Phase 2). Construit à partir du contrat du pont :
##   build(layout, world)  : murs (avec les vraies ouvertures de portes), piliers, pièges fixes ;
##   sync(props, delta)    : herses, seuils verts, murs secrets, pics rétractables, sol qui
##                           s'effondre, caisses, coffres, butin, bombes posées.
## Tout est procédural (aucun asset tiers), sans lumière dynamique par objet (coût mobile nul).
## Lecture seule : la simulation 2D reste la seule vérité (collisions, dégâts, ramassage).

const Bridge := preload("res://scripts/next/NextBridge.gd")
const WALL_H := 2.2

var _biome := Color(0.42, 0.4, 0.36)
var _gates: Array = []            # MeshInstance3D (herses) — visibles tant que la salle est fermée
var _thresholds: Array = []       # seuils verts (portes franchissables)
var _secrets: Array = []          # Node3D par mur secret (même ordre que la simulation)
var _mspikes: Array = []          # [{plate, spikes}]
var _collapse: Array = []         # MeshInstance3D par dalle
var _pillars: Array = []          # [{node, mats, half}] (fondu quand ils masquent le héros)
var _props := {}                  # key -> Node3D (caisses, coffres, butin, bombes)
var _t := 0.0

# ------------------------------------------------------------------ matériaux
func _mat(col: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _glow(col: Color, energy := 2.0) -> StandardMaterial3D:
	var m := _mat(col)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m

func _box_at(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _mesh_at(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _cyl(top: float, bottom: float, h: float, seg := 12) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = top; c.bottom_radius = bottom; c.height = h; c.radial_segments = seg
	return c

func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new(); s.radius = r; s.height = r * 2.0; s.radial_segments = 12; s.rings = 6
	return s

## Rectangle 2D (px) -> centre 3D au sol + taille en mètres.
func _r3(r: Rect2) -> Array:
	return [Bridge.to_3d(r.get_center()), Vector3(r.size.x, 0, r.size.y) / Bridge.PX_PER_M]

# ------------------------------------------------------------------ construction statique
func build(lay: Dictionary, biome: Color) -> void:
	_biome = biome
	var wall_mat := _mat(biome.darkened(0.35), 0.95)
	var cap_mat := _mat(biome.darkened(0.15), 0.9)
	var s_line := GameData.ROOM_SIZE.y - 60.0
	for r in lay.walls:
		var g = _r3(r)
		# Mur SUD (côté caméra 3/4) : muret bas, sinon il cacherait le héros près du bord.
		var h: float = 0.55 if r.position.y >= s_line else WALL_H
		_box_at(self, Vector3(g[1].x, h, g[1].z), wall_mat, g[0] + Vector3(0, h * 0.5, 0))
		_box_at(self, Vector3(g[1].x + 0.06, 0.12, g[1].z + 0.06), cap_mat, g[0] + Vector3(0, h + 0.06, 0))   # chaperon
	# Piliers : blocs de pierre (taille de collision exacte), base et chapiteau plus larges.
	var pil_mat := _mat(biome.lightened(0.05), 0.95)
	for r in lay.pillars:
		var g = _r3(r)
		var pn := Node3D.new()
		pn.position = g[0]
		add_child(pn)
		var pm: StandardMaterial3D = pil_mat.duplicate()
		var bm: StandardMaterial3D = wall_mat.duplicate()
		_box_at(pn, Vector3(g[1].x, 1.9, g[1].z), pm, Vector3(0, 0.95, 0))
		_box_at(pn, Vector3(g[1].x + 0.16, 0.2, g[1].z + 0.16), bm, Vector3(0, 0.1, 0))
		_box_at(pn, Vector3(g[1].x + 0.12, 0.16, g[1].z + 0.12), bm, Vector3(0, 1.9, 0))
		_pillars.append({"node": pn, "mats": [pm, bm], "half": g[1] * 0.5})
	# Portes : herse (fermée tant que la salle n'est pas nettoyée) + seuil vert (franchissable).
	for dir in lay.doors:
		var g = _r3(lay.doors[dir])
		var vertical: bool = dir == "north" or dir == "south"
		var th := _mesh_at(self, PlaneMesh.new(), _threshold_mat(), g[0] + Vector3(0, 0.02, 0))
		(th.mesh as PlaneMesh).size = Vector2(g[1].x, g[1].z)
		th.visible = false
		_thresholds.append(th)
		var gate := Node3D.new()
		var bar_mat := _mat(Color(0.22, 0.2, 0.2), 0.45, 0.8)
		var span: float = g[1].x if vertical else g[1].z
		var gh: float = 0.9 if dir == "south" else WALL_H   # côté caméra : herse basse (lisibilité)
		var n := int(span / 0.32)
		var edge := Vector3(0, 0, -g[1].z * 0.5) if dir == "north" else (Vector3(0, 0, g[1].z * 0.5) if dir == "south" \
			else (Vector3(-g[1].x * 0.5, 0, 0) if dir == "west" else Vector3(g[1].x * 0.5, 0, 0)))
		for i in n + 1:
			var o := -span * 0.5 + span * float(i) / float(maxi(n, 1))
			var p := Vector3(o, gh * 0.5, 0) if vertical else Vector3(0, gh * 0.5, o)
			_mesh_at(gate, _cyl(0.045, 0.045, gh), bar_mat, p)
		_box_at(gate, Vector3(span, 0.12, 0.12) if vertical else Vector3(0.12, 0.12, span), bar_mat, Vector3(0, gh * 0.75, 0))
		gate.position = g[0] + edge * 0.6
		add_child(gate)
		_gates.append(gate)
	# Pics fixes : plaque rouille + cônes (dégâts au contact, toujours actifs).
	var plate := _mat(Color(0.32, 0.18, 0.18), 0.9)
	var steel := _mat(Color(0.7, 0.7, 0.74), 0.35, 0.8)
	for r in lay.spikes:
		var g = _r3(r)
		_box_at(self, Vector3(g[1].x, 0.05, g[1].z), plate, g[0] + Vector3(0, 0.025, 0))
		_spike_grid(self, g, steel, 0.0)
	# Flaques de poison : disque vert translucide luisant + bulles.
	for p in lay.poison:
		var pm := _glow(Color(0.3, 0.85, 0.3), 0.8)
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.albedo_color.a = 0.55
		var r: float = float(p.radius) / Bridge.PX_PER_M
		var d := _mesh_at(self, _cyl(r, r, 0.03, 28), pm, Bridge.to_3d(p.center, 0.02))
		d.set_meta("poison", true)
		for i in 4:
			var b := _mesh_at(self, _sphere(0.08), _glow(Color(0.5, 1.0, 0.45), 1.5),
				Bridge.to_3d(p.center) + Vector3(randf_range(-r, r) * 0.6, 0.1, randf_range(-r, r) * 0.6))
			b.set_meta("bubble", randf() * TAU)
	# Tourelles : socle de pierre + œil rouge (source des tirs ennemis de la salle).
	for tp in lay.turrets:
		var base := Bridge.to_3d(tp)
		_mesh_at(self, _cyl(0.32, 0.42, 0.7), _mat(Color(0.28, 0.3, 0.34), 0.8, 0.2), base + Vector3(0, 0.35, 0))
		_mesh_at(self, _sphere(0.2), _glow(Color(0.95, 0.3, 0.2), 2.5), base + Vector3(0, 0.82, 0))
	# Pics rétractables : sortent quand dangereux (rouge), rentrent sinon.
	for r in lay.mspikes:
		var g = _r3(r)
		var pl := _box_at(self, Vector3(g[1].x, 0.05, g[1].z), _mat(Color(0.3, 0.28, 0.25)), g[0] + Vector3(0, 0.025, 0))
		var sp := Node3D.new()
		add_child(sp)
		_spike_grid(sp, g, steel, 0.0)
		_mspikes.append({"plate": pl, "spikes": sp})
	# Sol qui s'effondre : dalles sombres (fissure -> clignote -> trou).
	for r in lay.collapse:
		var g = _r3(r)
		_collapse.append(_box_at(self, Vector3(g[1].x * 0.96, 0.06, g[1].z * 0.96), _mat(Color(0.22, 0.2, 0.17), 0.95), g[0] + Vector3(0, 0.03, 0)))

func _threshold_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0.35, 1.0, 0.45, 0.45)
	return m

func _spike_grid(parent: Node3D, g: Array, mat: Material, y: float) -> void:
	var nx := maxi(2, int(g[1].x / 0.28))
	var nz := maxi(2, int(g[1].z / 0.28))
	var cone := _cyl(0.0, 0.07, 0.28, 6)
	for ix in nx:
		for iz in nz:
			var p: Vector3 = g[0] + Vector3((float(ix) + 0.5) / nx * g[1].x - g[1].x * 0.5, y + 0.14,
				(float(iz) + 0.5) / nz * g[1].z - g[1].z * 0.5)
			_mesh_at(parent, cone, mat, p)

# ------------------------------------------------------------------ synchronisation dynamique
func sync(pr: Dictionary, delta: float, hero := Vector3.INF) -> void:
	_t += delta
	_fade_occluders(hero, delta)
	for gt in _gates:
		gt.visible = pr.gates_closed
	for th in _thresholds:
		th.visible = not pr.gates_closed
		(th.material_override as StandardMaterial3D).albedo_color.a = 0.35 + 0.15 * sin(_t * 3.0)
	# Murs secrets (créés à la volée : un événement « cache » peut en ajouter).
	for i in pr.secrets.size():
		if i >= _secrets.size():
			_secrets.append(_make_secret(pr.secrets[i].rect))
		_secrets[i].visible = not pr.secrets[i].broken
	for ms in _mspikes:
		var on: bool = pr.mspikes_on
		ms.spikes.position.y = lerpf(ms.spikes.position.y, 0.0 if on else -0.3, clampf(delta * 14.0, 0.0, 1.0))
		(ms.plate.material_override as StandardMaterial3D).albedo_color = Color(0.75, 0.2, 0.2) if on else Color(0.3, 0.28, 0.25)
	for i in mini(_collapse.size(), pr.collapse.size()):
		var mi: MeshInstance3D = _collapse[i]
		var m: StandardMaterial3D = mi.material_override
		match pr.collapse[i]:
			"warn":
				m.albedo_color = Color(0.85, 0.35, 0.3) if int(_t * 12.0) % 2 == 0 else Color(0.55, 0.4, 0.2)
			"gone":
				m.albedo_color = Color(0.02, 0.02, 0.03)
				mi.position.y = -0.04
			_:
				m.albedo_color = Color(0.22, 0.2, 0.17)
	# Bulles de poison / butin : petites animations.
	for c in get_children():
		if c.has_meta("bubble"):
			var ph: float = c.get_meta("bubble")
			c.position.y = 0.05 + fposmod(_t * 0.5 + ph, 1.0) * 0.35
			c.scale = Vector3.ONE * (1.0 - fposmod(_t * 0.5 + ph, 1.0))
	var seen := {}
	for list_name in ["crates", "chests", "pickups", "bombs"]:
		for it in pr[list_name]:
			seen[it.key] = true
			var n: Node3D = _props.get(it.key)
			if n == null or not is_instance_valid(n):
				n = _make_prop(list_name, it)
				add_child(n)
				_props[it.key] = n
			_update_prop(list_name, n, it, delta)
	for k in _props.keys():
		if not seen.has(k):
			if is_instance_valid(_props[k]):
				_props[k].queue_free()
			_props.erase(k)

func _make_secret(r: Rect2) -> Node3D:
	var n := Node3D.new()
	var g = _r3(r)
	var stone := _mat(Color(0.3, 0.28, 0.24), 0.95)
	_box_at(n, Vector3(g[1].x, 1.7, g[1].z), stone, Vector3(0, 0.85, 0))
	var crack := _mat(Color(0.1, 0.08, 0.07))
	for i in 3:   # fissures visibles (indice : cassable à la bombe)
		_box_at(n, Vector3(0.05, 0.6, g[1].z + 0.02), crack, Vector3(-0.4 + 0.4 * i, 0.9, 0), Vector3(0, 0, -0.5 + 0.5 * i))
		_box_at(n, Vector3(g[1].x + 0.02, 0.5, 0.05), crack, Vector3(0, 0.7 + 0.25 * i, -0.3 + 0.3 * i), Vector3(0.4 * i - 0.4, 0, 0))
	n.position = g[0]
	_pillars.append({"node": n, "mats": [stone, crack], "half": g[1] * 0.5})   # fondu comme un pilier
	add_child(n)
	return n

func _make_prop(kind: String, it: Dictionary) -> Node3D:
	var n := Node3D.new()
	var wood := _mat(Color(0.5, 0.33, 0.18), 0.9)
	var iron := _mat(Color(0.32, 0.32, 0.36), 0.45, 0.7)
	var gold := _mat(Color(0.95, 0.75, 0.3), 0.3, 0.8)
	match kind:
		"crates":
			_box_at(n, Vector3(0.8, 0.8, 0.8), wood, Vector3(0, 0.4, 0), Vector3(0, randf() * 0.6, 0))
			var band := iron if it.get("iron", false) else _mat(Color(0.35, 0.22, 0.12), 0.9)
			_box_at(n, Vector3(0.84, 0.1, 0.84), band, Vector3(0, 0.15, 0))
			_box_at(n, Vector3(0.84, 0.1, 0.84), band, Vector3(0, 0.65, 0))
		"chests":
			var trim := gold if it.get("rare", false) else iron
			_box_at(n, Vector3(1.1, 0.55, 0.7), wood, Vector3(0, 0.28, 0))
			_box_at(n, Vector3(1.14, 0.08, 0.74), trim, Vector3(0, 0.55, 0))
			var lid := Node3D.new()
			lid.name = "lid"
			lid.position = Vector3(0, 0.58, -0.35)
			n.add_child(lid)
			_box_at(lid, Vector3(1.1, 0.25, 0.7), wood, Vector3(0, 0.12, 0.35))
			_box_at(lid, Vector3(0.16, 0.18, 0.06), trim, Vector3(0, 0.0, 0.72))   # serrure
			var glow := _mesh_at(n, _sphere(0.25), _glow(Color(1.0, 0.85, 0.4), 2.5), Vector3(0, 0.55, 0))
			glow.name = "glow"
			glow.visible = false
		"pickups":
			var spin := Node3D.new()
			spin.name = "spin"
			n.add_child(spin)
			match str(it.kind):
				"heal":
					var red := _glow(Color(0.95, 0.2, 0.25), 0.8)
					_mesh_at(spin, _sphere(0.14), red, Vector3(-0.1, 0.06, 0))
					_mesh_at(spin, _sphere(0.14), red, Vector3(0.1, 0.06, 0))
					_mesh_at(spin, _cyl(0.0, 0.2, 0.26, 4), red, Vector3(0, -0.1, 0), Vector3(PI, PI / 4, 0))
				"key":
					var tor := TorusMesh.new(); tor.inner_radius = 0.07; tor.outer_radius = 0.12
					_mesh_at(spin, tor, gold, Vector3(0, 0.18, 0), Vector3(PI / 2, 0, 0))
					_mesh_at(spin, _cyl(0.03, 0.03, 0.32), gold, Vector3(0, -0.05, 0))
					_box_at(spin, Vector3(0.1, 0.05, 0.04), gold, Vector3(0.05, -0.17, 0))
				"bomb":
					_mesh_at(spin, _sphere(0.17), _mat(Color(0.12, 0.12, 0.15), 0.4, 0.3), Vector3.ZERO)
					_mesh_at(spin, _sphere(0.04), _glow(Color(1.0, 0.6, 0.2), 3.0), Vector3(0, 0.2, 0))
				_:   # or
					_mesh_at(spin, _cyl(0.15, 0.15, 0.04, 16), _glow(Color(1.0, 0.8, 0.3), 0.6), Vector3.ZERO, Vector3(PI / 2, 0, 0))
			spin.position.y = 0.45
		"bombs":
			_mesh_at(n, _sphere(0.24), _mat(Color(0.1, 0.1, 0.12), 0.4, 0.3), Vector3(0, 0.24, 0))
			var fuse := _mesh_at(n, _sphere(0.06), _glow(Color(1.0, 0.5, 0.15), 4.0), Vector3(0, 0.52, 0))
			fuse.name = "fuse"
	n.position = Bridge.to_3d(it.pos)
	return n

func _update_prop(kind: String, n: Node3D, it: Dictionary, delta: float) -> void:
	match kind:
		"chests":
			var lid: Node3D = n.get_node("lid")
			var open: bool = it.opened
			lid.rotation.x = lerpf(lid.rotation.x, -1.9 if open else 0.0, clampf(delta * 8.0, 0.0, 1.0))
			n.get_node("glow").visible = open and lid.rotation.x < -0.3 and lid.rotation.x > -1.85   # éclat bref à l'ouverture
		"pickups":
			n.position = n.position.lerp(Bridge.to_3d(it.pos), clampf(delta * 18.0, 0.0, 1.0))   # aimantation suivie
			var s: Node3D = n.get_node("spin")
			s.rotation.y += delta * 2.5
			s.position.y = 0.45 + sin(_t * 3.0 + n.position.x) * 0.06
		"bombs":
			# Mèche qui clignote de plus en plus vite avant l'explosion (même lecture que l'OG).
			var f: float = it.fuse
			n.get_node("fuse").visible = int(_t * (6.0 + (1.6 - f) * 14.0)) % 2 == 0
			n.scale = Vector3.ONE * (1.0 + 0.12 * maxf(0.0, 0.6 - f))

## Pilier ENTRE la caméra (3/4, au sud) et le héros : il devient translucide pour ne jamais cacher
## le héros (la 2D, vue de dessus, n'a pas ce problème -> aucune perte d'information en NEXT).
func _fade_occluders(hero: Vector3, delta: float) -> void:
	for p in _pillars:
		var n: Node3D = p.node
		var half: Vector3 = p.half
		var occl := false
		if hero != Vector3.INF:
			var dz := n.position.z - hero.z        # > 0 : pilier plus près de la caméra que le héros
			occl = dz > -half.z and dz < 4.0 and absf(n.position.x - hero.x) < half.x + 0.7
		var target := 0.3 if occl else 1.0
		for m in p.mats:
			var mat: StandardMaterial3D = m
			var a := move_toward(mat.albedo_color.a, target, delta * 4.0)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS if a < 0.999 else BaseMaterial3D.TRANSPARENCY_DISABLED
			mat.albedo_color.a = a
