extends Node3D
## DÉCOR 3D d'une salle (NEXT Mode, Phase 2). Construit à partir du contrat du pont :
##   build(layout, world)  : murs (avec les vraies ouvertures de portes), piliers, pièges fixes ;
##   sync(props, delta)    : herses, seuils verts, murs secrets, pics rétractables, sol qui
##                           s'effondre, caisses, coffres, butin, bombes posées.
## Tout est procédural (aucun asset tiers), sans lumière dynamique par objet (coût mobile nul).
## Lecture seule : la simulation 2D reste la seule vérité (collisions, dégâts, ramassage).

const Bridge := preload("res://scripts/next/NextBridge.gd")
const Biome := preload("res://scripts/next/NextBiome.gd")
const Fx := preload("res://scripts/next/NextFx.gd")
const Kit := preload("res://scripts/next/NextKit.gd")
const WALL_H := 2.2
var built := false                # décor entièrement construit (cf. filet de sécurité de NextStage)
var _bounds := Rect2()           # emprise de la salle (m)
var _w := 0                       # biome (monde ; 7 = campement)
var _signs: Array = []            # chevrons flottants au-dessus des portes ouvertes

var _biome := Color(0.42, 0.4, 0.36)
var _gates: Array = []            # MeshInstance3D (herses) — visibles tant que la salle est fermée
var _thresholds: Array = []       # seuils verts (portes franchissables)
var _secrets: Array = []          # Node3D par mur secret (même ordre que la simulation)
var _mspikes: Array = []          # [{plate, spikes}]
var _collapse: Array = []         # {tile, cracks, glow, base} par dalle
var _pillars: Array = []          # [{node, mats, half}] (fondu quand ils masquent le héros)
var _props := {}                  # key -> Node3D (caisses, coffres, butin, bombes)
var _t := 0.0
var _pedestal: Node3D = null
var _altar: Node3D = null
var _portal: Node3D = null
var _pads: Array = []             # MeshInstance3D par dalle d'énigme
var _pz_levers: Array = []        # coop « énigmes » : Node3D par levier (enfants "arm", "lamp")
var _pz_gates: Array = []         # Node3D par herse interne (s'enfonce dans le sol à l'ouverture)
var _pz_key: Node3D = null
var _pz_goal: MeshInstance3D = null

# ------------------------------------------------------------------ matériaux
## `kind` (pierre, bois, métal, étoffe) : matière texturée, et forme sculptée correspondante.
func _mat(col: Color, rough := 0.85, metal := 0.0, kind := "") -> StandardMaterial3D:
	if kind != "":
		return Kit.mat(col, kind, rough, metal, 0.9)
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
	_carve(mi, bm, mat, pos, rot)
	parent.add_child(mi)
	return mi

func _mesh_at(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	_carve(mi, mesh, mat, pos, rot)
	parent.add_child(mi)
	return mi

## Pose la forme, ou son gabarit sculpté (NextKit.deco) quand il existe.
func _carve(mi: MeshInstance3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3) -> void:
	var sc: Array = Kit.deco(mesh, mat, hash(pos))
	mi.mesh = mesh if sc.is_empty() else sc[0]
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	if not sc.is_empty():
		mi.basis = Basis.from_euler(rot) * (sc[1] as Basis)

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
func build(lay: Dictionary, biome: Color, w := 0) -> void:
	_biome = biome
	_w = w
	var wall_mat := Biome.ground(w, true)
	var cap_mat := Biome.stone(w, 1.1)
	# Emprise de la salle (m) d'après ses murs + milieux des portes -> architecture du biome.
	var rr := Rect2()
	for q in lay.walls:
		rr = q if rr.size == Vector2.ZERO else rr.merge(q)
	if rr.size == Vector2.ZERO:
		rr = Rect2(Vector2.ZERO, GameData.ROOM_SIZE)
	var s_m := Rect2(rr.position / Bridge.PX_PER_M, rr.size / Bridge.PX_PER_M)
	var gaps: Array = []
	for dir in lay.doors:
		var c: Vector2 = (lay.doors[dir] as Rect2).get_center() / Bridge.PX_PER_M
		gaps.append({"side": dir, "at": c.x if dir in ["north", "south"] else c.y, "pos": c})
	_bounds = s_m
	Biome.decorate(self, w, s_m, gaps, hash([w, int(rr.position.x), lay.pillars.size(), gaps.size()]))
	var s_line := GameData.ROOM_SIZE.y - 60.0
	for r in lay.walls:
		var g = _r3(r)
		# Mur SUD (côté caméra 3/4) : muret bas, sinon il cacherait le héros près du bord.
		var h: float = 0.55 if r.position.y >= s_line else WALL_H
		var rc: Vector2 = r.get_center() - rr.get_center()
		var side := ("north" if rc.y < 0.0 else "south") if r.size.x >= r.size.y else ("west" if rc.x < 0.0 else "east")
		if not Kit.wall(self, w, Vector3(g[1].x, h, g[1].z), g[0] + Vector3(0, h * 0.5, 0), wall_mat, side):
			_box_at(self, Vector3(g[1].x, h, g[1].z), wall_mat, g[0] + Vector3(0, h * 0.5, 0))
		elif w in [0, 2, 4, 6]:
			continue            # roche brute : crête irrégulière, pas de chaperon
		_box_at(self, Vector3(g[1].x + 0.06, 0.12, g[1].z + 0.06), cap_mat, g[0] + Vector3(0, h + 0.06, 0))   # chaperon
	# Piliers : blocs de pierre (taille de collision exacte), base et chapiteau plus larges.
	for r in lay.pillars:
		var g = _r3(r)
		var pn := Node3D.new()
		pn.position = g[0]
		add_child(pn)
		var ms := Biome.pillar(pn, w, g[1], hash([int(r.position.x), int(r.position.y)]))
		_pillars.append({"node": pn, "mats": ms, "half": g[1] * 0.5})
	# Portes : herse (fermée tant que la salle n'est pas nettoyée) + seuil vert (franchissable).
	for dir in lay.doors:
		var g = _r3(lay.doors[dir])
		var vertical: bool = dir == "north" or dir == "south"
		Biome.door_frame(self, w, dir, g[0], g[1].x if vertical else g[1].z)
		var th := _mesh_at(self, PlaneMesh.new(), _threshold_mat(), g[0] + Vector3(0, 0.02, 0))
		(th.mesh as PlaneMesh).size = Vector2(g[1].x, g[1].z)
		th.visible = false
		_thresholds.append(th)
		# Chevron lumineux qui indique la sortie (visible seulement porte ouverte).
		var inward := Vector3(0, 0, 1) if dir == "north" else (Vector3(0, 0, -1) if dir == "south" else (Vector3(1, 0, 0) if dir == "west" else Vector3(-1, 0, 0)))
		var sg := Node3D.new()
		sg.position = g[0] + inward * 1.1
		sg.rotation.y = atan2(-inward.x, -inward.z)
		add_child(sg)
		for q in 2:
			var ch := PrismMesh.new(); ch.size = Vector3(0.75, 0.4, 0.03)
			_mesh_at(sg, ch, _threshold_mat(), Vector3(0, 0.05, 0.5 * q), Vector3(PI / 2, 0, 0))
		sg.set_meta("out", -inward)
		sg.set_meta("base", sg.position)
		_signs.append(sg)
		var gate := Node3D.new()
		var bar_mat := _mat(Color(0.22, 0.2, 0.2), 0.45, 0.8)
		var span: float = g[1].x if vertical else g[1].z
		var gh: float = 0.9 if dir == "south" else WALL_H   # côté caméra : herse basse (lisibilité)
		var n := int(span / 0.32)
		var edge := Vector3(0, 0, -g[1].z * 0.5) if dir == "north" else (Vector3(0, 0, g[1].z * 0.5) if dir == "south" \
			else (Vector3(-g[1].x * 0.5, 0, 0) if dir == "west" else Vector3(g[1].x * 0.5, 0, 0)))
		var bar := _cyl(0.045, 0.045, gh)
		for i in n + 1:
			var o := -span * 0.5 + span * float(i) / float(maxi(n, 1))
			var p := Vector3(o, gh * 0.5, 0) if vertical else Vector3(0, gh * 0.5, o)
			_mesh_at(gate, bar, bar_mat, p)
		Kit.lots(gate)
		_box_at(gate, Vector3(span, 0.12, 0.12) if vertical else Vector3(0.12, 0.12, span), bar_mat, Vector3(0, gh * 0.75, 0))
		gate.position = g[0] + edge * 0.6
		add_child(gate)
		_gates.append(gate)
	# Pics fixes : plaque rouille + cônes (dégâts au contact, toujours actifs).
	var plate := _mat(Color(0.15, 0.085, 0.08), 0.9, 0.0, "stone")
	var steel := _mat(Color(0.78, 0.78, 0.82), 0.35, 0.8, "metal")
	for r in lay.spikes:
		var g = _r3(r)
		_box_at(self, Vector3(g[1].x, 0.04, g[1].z), plate, g[0] + Vector3(0, 0.02, 0))
		_trap_frame(g)
		var fixed := Node3D.new()
		add_child(fixed)
		_spike_grid(fixed, g, steel, 0.0)
	# Flaques de poison : surface trouble et vivante (next_danger, mode 1) + bulles en volume.
	for p in lay.poison:
		var r: float = float(p.radius) / Bridge.PX_PER_M
		var d := preload("res://scripts/next/NextFx.gd").ground_mark(1, Color(0.32, 0.85, 0.25), r)
		d.position = Bridge.to_3d(p.center, 0.025)
		add_child(d)
		d.set_meta("poison", true)
		for i in 4:
			var b := _mesh_at(self, _sphere(0.08), _glow(Color(0.5, 1.0, 0.45), 1.5),
				Bridge.to_3d(p.center) + Vector3(randf_range(-r, r) * 0.6, 0.1, randf_range(-r, r) * 0.6))
			b.set_meta("bubble", randf() * TAU)
	# Tourelles : socle de pierre + œil rouge (source des tirs ennemis de la salle).
	for tp in lay.turrets:
		var base := Bridge.to_3d(tp)
		_mesh_at(self, _cyl(0.32, 0.42, 0.7), _mat(Color(0.28, 0.3, 0.34), 0.8, 0.2, "stone"), base + Vector3(0, 0.35, 0))
		_mesh_at(self, _sphere(0.2), _glow(Color(0.95, 0.3, 0.2), 2.5), base + Vector3(0, 0.82, 0))
	# Pics rétractables : sortent quand dangereux, rentrent sinon. Le danger se lit aux pics dressés et aux bagues
	# qui rougeoient comme du métal chauffé ; la plaque reste en pierre (avant : tout le carré virait au rouge uni).
	for r in lay.mspikes:
		var g = _r3(r)
		_box_at(self, Vector3(g[1].x, 0.05, g[1].z), _mat(Color(0.3, 0.28, 0.25), 0.9, 0.0, "stone"), g[0] + Vector3(0, 0.025, 0))
		_trap_frame(g)
		var sp := Node3D.new()
		add_child(sp)
		var heat := _mat(Color(0.42, 0.16, 0.1), 0.8, 0.4)
		heat.emission_enabled = true
		heat.emission = Color(1.0, 0.3, 0.1)
		heat.emission_energy_multiplier = 0.0
		_spike_grid(sp, g, steel, 0.0, heat)
		_mspikes.append({"heat": heat, "spikes": sp})
	# Sol qui s'effondre : dalle de la pierre du monde, fendue. Avant l'effondrement, seules les fissures rougeoient
	# et la dalle tremble ; ensuite elle tombe et laisse un trou. Avant : carrés sombres unis qui clignotaient en entier.
	var stone_c: Color = Biome.data(w).a
	for r in lay.collapse:
		var g = _r3(r)
		var base: Vector3 = g[0] + Vector3(0, 0.03, 0)
		var tm := _mat(stone_c.darkened(0.12), 0.95, 0.0, "stone")
		var tile := _box_at(self, Vector3(g[1].x * 0.94, 0.06, g[1].z * 0.94), tm, base)
		var glow := _mat(Color(0.08, 0.06, 0.05), 0.9)
		glow.emission_enabled = true
		glow.emission = Color(1.0, 0.35, 0.12)
		glow.emission_energy_multiplier = 0.0
		var st := SurfaceTool.new()          # toutes les fissures d'une dalle en un seul maillage (un appel)
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(base)
		var half: float = minf(g[1].x, g[1].z) * 0.47
		var a0 := rng.randf() * TAU
		for i in rng.randi_range(2, 3):      # fissures brisées : deux segments coudés, partis d'un point décentré
			var p := Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15)) * half * 2.0
			var an := a0 + TAU * i / 3.0 + rng.randf_range(-0.5, 0.5)
			for seg in 2:
				var ln := half * rng.randf_range(0.35, 0.55)
				var q := p + Vector3(cos(an), 0, sin(an)) * ln
				q.x = clampf(q.x, -half, half)
				q.z = clampf(q.z, -half, half)
				var mid := (p + q) * 0.5
				var l2 := p.distance_to(q)
				if l2 > 0.04:
					var bm := BoxMesh.new()
					bm.size = Vector3(l2, 0.012, 0.022 - 0.008 * seg)
					st.append_from(bm, 0, Transform3D(Basis.from_euler(Vector3(0, -atan2(q.z - p.z, q.x - p.x), 0)), mid + Vector3(0, 0.031, 0)))
				p = q
				an += rng.randf_range(-0.9, 0.9)
		var cracks := MeshInstance3D.new()
		cracks.mesh = st.commit()
		cracks.material_override = glow
		cracks.position = base
		cracks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cracks)
		var pit := _box_at(self, Vector3(g[1].x * 0.94, 0.01, g[1].z * 0.94), _mat(Color(0.02, 0.02, 0.03), 1.0), g[0] + Vector3(0, 0.006, 0))
		pit.visible = false
		_collapse.append({"tile": tile, "cracks": cracks, "glow": glow, "base": base, "pit": pit})
	if lay.has("camp"):
		_build_camp(Bridge.to_3d(lay.camp))
	if lay.has("merchant"):
		_build_merchant(Bridge.to_3d(lay.merchant))
	if lay.has("puzzle"):
		_build_puzzle(lay.puzzle)
	if lay.has("casino"):
		_build_casino(Bridge.to_3d(lay.casino))
	built = true

## CAMP de la salle de départ (mêmes positions que scripts/fx/StartCamp.gd) : feu vivant, tentes, sacs.
func _build_camp(p: Vector3) -> void:
	var C := preload("res://scripts/fx/StartCamp.gd")
	var wood := preload("res://scripts/next/NextKit.gd").mat(Color(0.34, 0.22, 0.12), "wood", 0.9)
	var hide := preload("res://scripts/next/NextKit.gd").mat(Color(0.5, 0.34, 0.24), "cloth", 1.0)
	var rug := preload("res://scripts/next/NextKit.gd").mat(Color(0.42, 0.12, 0.12), "cloth", 1.0)
	_mesh_at(self, _cyl(2.0, 2.0, 0.02, 32), rug, p + Vector3(0, 0.015, 0))
	var tor := TorusMesh.new(); tor.inner_radius = 1.75; tor.outer_radius = 1.9; tor.rings = 32
	_mesh_at(self, tor, _mat(Color(0.8, 0.6, 0.28), 0.7), p + Vector3(0, 0.02, 0)).scale = Vector3(1, 0.1, 1)
	for i in 9:
		var a := TAU * i / 9.0
		_mesh_at(self, _sphere(0.17), Biome.stone(_w, 0.8), p + Vector3(cos(a) * 0.65, 0.08, sin(a) * 0.65))
	for i in 3:
		_mesh_at(self, _cyl(0.07, 0.09, 1.0, 8), wood, p + Vector3(0, 0.16, 0), Vector3(PI / 2, i * PI / 3.0, 0))
	for i in 3:
		var f := _mesh_at(self, _cyl(0.0, 0.24 - i * 0.06, 0.9 - i * 0.2, 8), _glow([Color(1.0, 0.4, 0.1), Color(1.0, 0.62, 0.2), Color(1.0, 0.9, 0.5)][i], 3.2), p + Vector3(0, 0.5 - i * 0.05, 0))
		f.set_meta("camp_flame", i * 1.7)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.62, 0.28)
	l.light_energy = 2.4
	l.omni_range = 8.0
	l.position = p + Vector3(0, 1.1, 0)
	add_child(l)
	for t in C.TENTS:
		var q: Vector3 = p + Bridge.to_3d(t)
		var tent := PrismMesh.new(); tent.size = Vector3(2.4, 1.8, 2.0)
		_mesh_at(self, tent, hide, q + Vector3(0, 0.9, 0))
		var door := PrismMesh.new(); door.size = Vector3(0.8, 1.2, 0.05)
		_mesh_at(self, door, _mat(Color(0.05, 0.04, 0.04)), q + Vector3(0, 0.6, 1.0))
		_mesh_at(self, _cyl(0.05, 0.05, 2.3), wood, q + Vector3(0, 1.8, 0), Vector3(PI / 2, 0, 0))
	for b in C.PACKS:
		var q: Vector3 = p + Bridge.to_3d(b)
		_box_at(self, Vector3(0.7, 0.45, 0.5), wood, q + Vector3(0, 0.22, 0), Vector3(0, q.x, 0))
		_box_at(self, Vector3(0.74, 0.1, 0.54), _mat(Color(0.8, 0.62, 0.3), 0.4, 0.6), q + Vector3(0, 0.34, 0), Vector3(0, q.x, 0))

# ------------------------------------------------------------------ interactifs (fin de Phase 2)
## MARCHAND : étal (comptoir, auvent rayé, lanterne, marchandises) + marchand encapuchonné derrière.
func _build_merchant(p: Vector3) -> void:
	var n := Node3D.new()
	n.position = p
	add_child(n)
	var wood := _mat(Color(0.45, 0.3, 0.17), 0.9, 0.0, "wood")
	var wood_dk := _mat(Color(0.3, 0.2, 0.12), 0.9, 0.0, "wood")
	_box_at(n, Vector3(2.6, 0.9, 0.7), wood, Vector3(0, 0.45, 0.5))                       # comptoir
	_box_at(n, Vector3(2.7, 0.08, 0.8), wood_dk, Vector3(0, 0.92, 0.5))
	for sx in [-1.25, 1.25]:                                                                # poteaux
		_box_at(n, Vector3(0.12, 2.6, 0.12), wood_dk, Vector3(sx, 1.3, 0.85))
		_box_at(n, Vector3(0.12, 2.6, 0.12), wood_dk, Vector3(sx, 1.3, -0.6))
	for i in 6:                                                                             # auvent rayé
		var col := Color(0.7, 0.18, 0.16) if i % 2 == 0 else Color(0.9, 0.82, 0.6)
		_box_at(n, Vector3(0.46, 0.06, 1.7), _mat(col, 0.9, 0.0, "cloth"), Vector3(-1.15 + 0.46 * i, 2.6, 0.12), Vector3(0.25, 0, 0))
	# Marchand : robe + capuche, deux yeux qui luisent, mains sur le comptoir.
	var robe := _mat(Color(0.25, 0.22, 0.32), 0.85, 0.0, "cloth")
	_mesh_at(n, _cyl(0.28, 0.45, 1.3), robe, Vector3(0, 0.65, -0.15))
	_mesh_at(n, _sphere(0.3), robe, Vector3(0, 1.45, -0.15))
	_mesh_at(n, _sphere(0.05), _glow(Color(1.0, 0.85, 0.4), 3.0), Vector3(-0.09, 1.45, 0.12))
	_mesh_at(n, _sphere(0.05), _glow(Color(1.0, 0.85, 0.4), 3.0), Vector3(0.09, 1.45, 0.12))
	# Marchandises : fioles colorées + sac d'or sur le comptoir.
	for i in 4:
		var c: Color = [Color(0.9, 0.2, 0.25), Color(0.3, 0.6, 1.0), Color(0.4, 0.95, 0.4), Color(0.8, 0.5, 1.0)][i]
		_mesh_at(n, _cyl(0.06, 0.09, 0.22), _glow(c, 1.2), Vector3(-0.9 + 0.3 * i, 1.07, 0.55))
	_mesh_at(n, _sphere(0.16), _mat(Color(0.6, 0.45, 0.25)), Vector3(0.85, 1.1, 0.5))
	var lantern := _mesh_at(n, _sphere(0.12), _glow(Color(1.0, 0.75, 0.35), 3.5), Vector3(1.1, 2.25, 0.85))
	lantern.set_meta("sway", 0.0)

## CASINO : bandit manchot MAUDIT (caisse sombre, trois rouleaux lumineux, levier, crâne au fronton).
func _build_casino(p: Vector3) -> void:
	var n := Node3D.new()
	n.position = p
	add_child(n)
	var body := _mat(Color(0.2, 0.08, 0.12), 0.5, 0.3, "metal")
	var gold := _mat(Color(0.9, 0.7, 0.3), 0.3, 0.8)
	_box_at(n, Vector3(1.4, 2.0, 0.9), body, Vector3(0, 1.0, 0))
	_box_at(n, Vector3(1.5, 0.12, 1.0), gold, Vector3(0, 2.05, 0))
	_box_at(n, Vector3(1.1, 0.45, 0.05), _mat(Color(0.05, 0.03, 0.04)), Vector3(0, 1.3, 0.46))   # vitre
	for i in 3:   # rouleaux (symboles qui défilent dans sync)
		var r := _box_at(n, Vector3(0.3, 0.36, 0.04), _glow(Color(1.0, 0.85, 0.3), 1.6), Vector3(-0.36 + 0.36 * i, 1.3, 0.49))
		r.set_meta("reel", i)
	_mesh_at(n, _sphere(0.2), _mat(Color(0.85, 0.82, 0.72)), Vector3(0, 2.35, 0))                 # crâne
	_mesh_at(n, _sphere(0.045), _glow(Color(1.0, 0.25, 0.2), 3.0), Vector3(-0.07, 2.37, 0.17))
	_mesh_at(n, _sphere(0.045), _glow(Color(1.0, 0.25, 0.2), 3.0), Vector3(0.07, 2.37, 0.17))
	_mesh_at(n, _cyl(0.04, 0.04, 0.8), gold, Vector3(0.82, 1.4, 0))                                 # levier
	_mesh_at(n, _sphere(0.11), _glow(Color(0.9, 0.15, 0.2), 1.5), Vector3(0.82, 1.85, 0))

## PIÉDESTAL : colonne de pierre + relique flottante (dorée ; grise si verrouillée par l'énigme ;
## disparaît une fois prise).
func _make_pedestal(c: Vector2) -> Node3D:
	var n := Node3D.new()
	n.position = Bridge.to_3d(c)
	add_child(n)
	var stone := _mat(_biome.lightened(0.15), 0.9, 0.0, "stone")
	_mesh_at(n, _cyl(0.45, 0.55, 0.2), stone, Vector3(0, 0.1, 0))
	_mesh_at(n, _cyl(0.3, 0.35, 0.9), stone, Vector3(0, 0.65, 0))
	_mesh_at(n, _cyl(0.45, 0.35, 0.15), stone, Vector3(0, 1.15, 0))
	var relic := Node3D.new()
	relic.name = "relic"
	relic.position = Vector3(0, 1.65, 0)
	n.add_child(relic)
	var rm := _glow(Color(1.0, 0.8, 0.35), 2.2)
	rm.metallic = 0.7
	_mesh_at(relic, _cyl(0.0, 0.22, 0.32, 4), rm, Vector3(0, 0.16, 0))
	_mesh_at(relic, _cyl(0.22, 0.0, 0.32, 4), rm, Vector3(0, -0.16, 0))
	return n

## AUTEL DÉMONIAQUE (pacte) : bloc de pierre rouge sombre, cornes, bougies, rune au sol qui pulse.
func _make_altar(c: Vector2) -> Node3D:
	var n := Node3D.new()
	n.position = Bridge.to_3d(c)
	add_child(n)
	var stone := _mat(Color(0.35, 0.08, 0.1), 0.85, 0.0, "stone")
	var horn := _mat(Color(0.85, 0.8, 0.7), 0.6)
	_box_at(n, Vector3(1.7, 0.9, 1.1), stone, Vector3(0, 0.45, 0))
	_box_at(n, Vector3(1.9, 0.12, 1.3), _mat(Color(0.2, 0.05, 0.06), 0.85, 0.0, "stone"), Vector3(0, 0.96, 0))
	for sx in [-1.0, 1.0]:
		_mesh_at(n, _cyl(0.0, 0.12, 0.7, 8), horn, Vector3(0.75 * sx, 1.35, 0), Vector3(0, 0, -0.5 * sx))
		_mesh_at(n, _cyl(0.0, 0.08, 0.4, 8), horn, Vector3(1.0 * sx, 1.75, 0), Vector3(0, 0, -1.3 * sx))
	for i in 4:
		var x := -0.6 + 0.4 * i
		_mesh_at(n, _cyl(0.05, 0.05, 0.22), _mat(Color(0.9, 0.88, 0.8)), Vector3(x, 1.13, 0.35))
		var fl := _mesh_at(n, _sphere(0.04), _glow(Color(1.0, 0.55, 0.2), 4.0), Vector3(x, 1.28, 0.35))
		fl.name = "flame%d" % i
	var tor := TorusMesh.new(); tor.inner_radius = 1.35; tor.outer_radius = 1.45; tor.rings = 32
	var rune := _mesh_at(n, tor, _glow(Color(0.9, 0.15, 0.2), 1.6), Vector3(0, 0.02, 0))
	rune.scale = Vector3(1, 0.05, 1)
	rune.name = "rune"
	return n

## PORTAIL de sortie (après le boss) : anneau vertical vert lumineux, disque tourbillonnant au sol.
func _make_portal(c: Vector2) -> Node3D:
	var n := Node3D.new()
	n.position = Bridge.to_3d(c)
	add_child(n)
	var tor := TorusMesh.new(); tor.inner_radius = 1.1; tor.outer_radius = 1.3; tor.rings = 40
	var ring := _mesh_at(n, tor, _glow(Color(0.4, 1.0, 0.55), 2.5), Vector3(0, 1.4, 0), Vector3(PI / 2, 0, 0))
	ring.name = "ring"
	var veil := StandardMaterial3D.new()
	veil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	veil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	veil.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	veil.cull_mode = BaseMaterial3D.CULL_DISABLED
	veil.albedo_color = Color(0.5, 1.0, 0.7, 0.45)
	var disc := _mesh_at(n, _cyl(1.1, 1.1, 0.02, 32), veil, Vector3(0, 1.4, 0), Vector3(PI / 2, 0, 0))
	disc.name = "veil"
	for i in 3:      # spirale intérieure + pierres gravées : le portail se lit de loin
		var t2 := TorusMesh.new(); t2.inner_radius = 0.78 - 0.25 * i; t2.outer_radius = 0.84 - 0.25 * i; t2.rings = 28
		_mesh_at(n, t2, _glow(Color(0.5, 1.0, 0.75), 2.0), Vector3(0, 1.4, 0.04 + 0.03 * i), Vector3(PI / 2, 0, 0))
	for s in [-1.0, 1.0]:
		_box_at(n, Vector3(0.45, 3.0, 0.5), Biome.stone(_w, 1.1), Vector3(1.55 * s, 1.5, -0.1), Vector3(0, 0, -0.06 * s))
		_box_at(n, Vector3(0.2, 0.9, 0.04), _glow(Color(0.4, 1.0, 0.55), 2.0), Vector3(1.55 * s, 1.6, 0.17), Vector3(0, 0, -0.06 * s))
	Fx.aura(n, Color(0.4, 1.0, 0.6), 1.2, 2.6)
	var pl := OmniLight3D.new()
	pl.light_color = Color(0.4, 1.0, 0.6)
	pl.light_energy = 2.2
	pl.omni_range = 7.0
	pl.position = Vector3(0, 1.5, 0.6)
	n.add_child(pl)
	var floor := _mesh_at(n, _cyl(1.6, 1.6, 0.02, 32), _threshold_mat(), Vector3(0, 0.02, 0))
	floor.name = "floor"
	return n

func _threshold_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0.35, 1.0, 0.45, 0.45)
	return m

## Cadre de fer d'un piège à pointes : la trappe se lit comme un mécanisme scellé dans le dallage.
func _trap_frame(g: Array) -> void:
	var iron := _mat(Color(0.34, 0.31, 0.3), 0.5, 0.7, "metal")
	for k in [-1.0, 1.0]:
		_box_at(self, Vector3(g[1].x, 0.09, 0.07), iron, g[0] + Vector3(0, 0.045, (g[1].z * 0.5 - 0.035) * k))
		_box_at(self, Vector3(0.07, 0.09, g[1].z), iron, g[0] + Vector3((g[1].x * 0.5 - 0.035) * k, 0.045, 0))

func _spike_grid(parent: Node3D, g: Array, mat: Material, y: float, ring_mat: Material = null) -> void:
	var nx := maxi(2, int(g[1].x / 0.28))
	var nz := maxi(2, int(g[1].z / 0.28))
	var cone := _cyl(0.0, 0.06, 0.4, 6)
	var ring := _cyl(0.07, 0.085, 0.07, 8)
	var rust: Material = ring_mat if ring_mat != null else _mat(Color(0.42, 0.16, 0.1), 0.8, 0.4, "metal")
	for ix in nx:
		for iz in nz:
			var p: Vector3 = g[0] + Vector3((float(ix) + 0.5) / nx * g[1].x - g[1].x * 0.5, y + 0.2,
				(float(iz) + 0.5) / nz * g[1].z - g[1].z * 0.5)
			_mesh_at(parent, cone, mat, p, Vector3(0.12 * sin(ix * 2.3 + iz), 0, 0.12 * cos(ix + iz * 1.7)))
			_mesh_at(parent, ring, rust, p + Vector3(0, -0.14, 0))
	Kit.lots(parent)

# ------------------------------------------------------------------ synchronisation dynamique
func sync(pr: Dictionary, delta: float, hero := Vector3.INF) -> void:
	_t += delta
	_fade_occluders(hero, delta)
	for gt in _gates:
		gt.visible = pr.gates_closed
	for th in _thresholds:
		th.visible = not pr.gates_closed
		(th.material_override as StandardMaterial3D).albedo_color.a = 0.35 + 0.15 * sin(_t * 3.0)
	for sg in _signs:
		sg.visible = not pr.gates_closed
		sg.position = (sg.get_meta("base") as Vector3) + (sg.get_meta("out") as Vector3) * (0.18 * sin(_t * 4.0))
	for c in get_children():
		if c.has_meta("camp_flame"):
			var cf: float = c.get_meta("camp_flame")
			c.scale = Vector3(1.0 + 0.14 * sin(_t * 11.0 + cf), 1.0 + 0.3 * sin(_t * 8.0 + cf), 1.0 + 0.14 * cos(_t * 10.0 + cf))
	# Murs secrets (créés à la volée : un événement « cache » peut en ajouter).
	for i in pr.secrets.size():
		if i >= _secrets.size():
			_secrets.append(_make_secret(pr.secrets[i].rect))
		if _secrets[i].visible and pr.secrets[i].broken and _t > 0.5:      # mur secret qui cède
			Fx.debris(self, _secrets[i].position + Vector3(0, 0.8, 0), Biome.data(_w).a, 26, 6.0, 0.34, Vector3(0.6, 0.6, 0.3))
		_secrets[i].visible = not pr.secrets[i].broken
	for ms in _mspikes:
		var on: bool = pr.mspikes_on
		ms.spikes.position.y = lerpf(ms.spikes.position.y, 0.0 if on else -0.42, clampf(delta * 14.0, 0.0, 1.0))
		ms.heat.emission_energy_multiplier = lerpf(ms.heat.emission_energy_multiplier, 2.2 if on else 0.0, clampf(delta * 8.0, 0.0, 1.0))
	for i in mini(_collapse.size(), pr.collapse.size()):
		var cd: Dictionary = _collapse[i]
		var tile: MeshInstance3D = cd.tile
		var gone: bool = pr.collapse[i] == "gone"
		match pr.collapse[i]:
			"warn":
				cd.glow.emission_energy_multiplier = 1.6 + 1.4 * sin(_t * 18.0)
				tile.position = cd.base + Vector3(sin(_t * 61.0), 0, cos(_t * 53.0)) * 0.015
			"gone":           # la dalle tombe puis disparaît ; reste le trou
				tile.position.y = lerpf(tile.position.y, -1.2, clampf(delta * 6.0, 0.0, 1.0))
			_:
				cd.glow.emission_energy_multiplier = 0.0
				tile.position = cd.base
		tile.visible = not gone or tile.position.y > -1.0
		cd.pit.visible = gone
		cd.cracks.visible = not gone
	# Bulles de poison / butin : petites animations.
	for c in get_children():
		if c.has_meta("bubble"):
			var ph: float = c.get_meta("bubble")
			c.position.y = 0.05 + fposmod(_t * 0.5 + ph, 1.0) * 0.35
			c.scale = Vector3.ONE * (1.0 - fposmod(_t * 0.5 + ph, 1.0))
	_sync_interactives(pr, delta)
	if pr.has("puzzle"):
		_sync_puzzle(pr.puzzle, delta)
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
				_prop_gone(str(k), _props[k])
				_props[k].queue_free()
			_props.erase(k)
	# Objets secoués par un choc : petit bond amorti.
	for k in _jolt.keys():
		var n = _props.get(k)
		_jolt[k] -= delta
		if n == null or not is_instance_valid(n) or _jolt[k] <= 0.0:
			if n != null and is_instance_valid(n):
				n.position.y = 0.0
				n.rotation.z = 0.0
			_jolt.erase(k)
			continue
		var j: float = _jolt[k] / 0.4
		n.position.y = sin((1.0 - j) * PI) * 0.35 * float(n.get_meta("jolt_f", 0.5))
		n.rotation.z = sin(j * 18.0) * 0.12 * j
	for p in _pillars:
		var sh: float = p.get("shake", 0.0)
		if sh > 0.0:
			p["shake"] = maxf(0.0, sh - delta)
			(p.node as Node3D).rotation.z = sin(_t * 55.0) * 0.02 * float(p["shake"]) / 0.4

var _jolt := {}                 # clé d'objet -> temps de secousse restant

## Un objet du décor vient de disparaître : caisse brisée (échardes), butin ramassé (éclat).
func _prop_gone(key: String, n: Node3D) -> void:
	match key.left(2):
		"c_":
			Fx.debris(self, n.position + Vector3(0, 0.4, 0), Color(0.45, 0.3, 0.17), 16, 5.0, 0.24)
			Fx.burst(self, n.position + Vector3(0, 0.4, 0), Color(0.22, 0.18, 0.14), 8, 2.0, 0.6, 0.2)
		"p_":
			Fx.burst(self, n.position + Vector3(0, 0.6, 0), Color(1.0, 0.9, 0.5), 8, 2.5, 0.4, 0.05)

## Le décor encaisse un choc : caisses et coffres sautent, piliers tremblent et s'effritent, des
## gravats tombent du mur le plus proche.
func shock(pos: Vector3, force: float) -> void:
	var reach := 3.0 + 5.0 * force
	for k in _props:
		var n = _props[k]
		if is_instance_valid(n) and str(k).left(2) in ["c_", "k_"] and n.position.distance_to(pos) < reach:
			_jolt[k] = 0.4
			n.set_meta("jolt_f", force)
	var dust: Color = (Biome.data(_w).a as Color).darkened(0.1)
	var budget := 4
	for p in _pillars:
		var n: Node3D = p.node
		if budget > 0 and n.visible and Vector2(n.position.x - pos.x, n.position.z - pos.z).length() < reach:
			p["shake"] = 0.4
			budget -= 1
			Fx.debris(self, n.position + Vector3(0, 2.0, 0), dust, int(4 + 8 * force), 1.5, 0.16, Vector3(p.half.x, 0.2, p.half.z), true)
	if force >= 0.5 and _bounds.size != Vector2.ZERO:      # chute de pierres le long du mur du fond
		var x := clampf(pos.x, _bounds.position.x + 1.0, _bounds.end.x - 1.0)
		Fx.debris(self, Vector3(x, 2.4, _bounds.position.y + 0.7), dust, int(16 * force), 1.0, 0.18, Vector3(2.0, 0.1, 0.2), true)
		Fx.burst(self, Vector3(x, 1.6, _bounds.position.y + 0.7), Color(0.2, 0.19, 0.18), 10, 1.2, 0.9, 0.22)

## Impact d'un projectile : éclats si un pilier est tout près.
func chip(pos: Vector3) -> void:
	for p in _pillars:
		var d: Vector3 = ((p.node as Node3D).position - pos).abs()
		if (p.node as Node3D).visible and d.x < p.half.x + 0.45 and d.z < p.half.z + 0.45:
			Fx.debris(self, pos + Vector3(0, 0.8, 0), Biome.data(_w).a, 6, 3.0, 0.11, Vector3.ONE * 0.05)
			p["shake"] = 0.15
			return

func _make_secret(r: Rect2) -> Node3D:
	var n := Node3D.new()
	var g = _r3(r)
	var stone := Biome.stone(_w, 0.85).duplicate() as StandardMaterial3D
	# Éboulis : deux assises qui ne tombent pas d'aplomb, blocs tombés au pied. L'emprise reste celle du mur.
	var sx: float = g[1].x
	var sz: float = g[1].z
	_box_at(n, Vector3(sx, 0.95, sz), stone, Vector3(0, 0.47, 0))
	_box_at(n, Vector3(sx * 0.82, 0.62, sz * 0.8), stone, Vector3(-sx * 0.03, 1.2, 0), Vector3(0, 0.22, 0.05))
	_box_at(n, Vector3(sx * 0.42, 0.34, sz * 0.4), stone, Vector3(sx * 0.14, 1.62, sz * 0.05), Vector3(0.1, 0.7, -0.08))
	for k in [-1.0, 1.0]:
		_box_at(n, Vector3(0.34, 0.26, 0.3), stone, Vector3(sx * 0.5 * k, 0.13, sz * 0.38 * k), Vector3(0.1, 0.6 * k, 0.1))
	# Fissure en éclair, braise au fond (indice : cassable à la bombe).
	var crack := _mat(Color(0.07, 0.05, 0.05), 0.95, 0.0, "")
	var ember := _glow(Color(1.0, 0.55, 0.2), 1.3)
	for face in 2:
		var pv := Node3D.new()
		pv.rotation.y = face * PI * 0.5
		n.add_child(pv)
		var z := (sz if face == 0 else sx) * 0.5
		var pts := [Vector2(-0.06, 0.06), Vector2(0.12, 0.3), Vector2(-0.1, 0.5), Vector2(0.06, 0.72), Vector2(-0.04, 0.92), Vector2(0.3, 0.46), Vector2(-0.3, 0.68)]
		for s in [[0, 1], [1, 2], [2, 3], [3, 4], [1, 5], [2, 6]]:
			var p0: Vector2 = pts[s[0]]
			var p1: Vector2 = pts[s[1]]
			var c := (p0 + p1) * 0.5
			var rot := Vector3(0, 0, -(p1 - p0).angle_to(Vector2.UP) + PI)
			_box_at(pv, Vector3(0.065, p0.distance_to(p1) + 0.04, 0.05), crack, Vector3(c.x, c.y, z + 0.01), rot)
			_box_at(pv, Vector3(0.018, p0.distance_to(p1), 0.06), ember, Vector3(c.x, c.y, z + 0.012), rot)
	n.position = g[0]
	_pillars.append({"node": n, "mats": [stone, crack, ember], "half": g[1] * 0.5})   # fondu comme un pilier
	add_child(n)
	return n

func _make_prop(kind: String, it: Dictionary) -> Node3D:
	var n := Node3D.new()
	var wood := _mat(Color(0.5, 0.33, 0.18), 0.9, 0.0, "wood")
	var iron := _mat(Color(0.32, 0.32, 0.36), 0.45, 0.7, "metal")
	var gold := _mat(Color(0.95, 0.75, 0.3), 0.3, 0.8)
	match kind:
		"crates":
			# Trois formes tirées de la clé (même choix chez tous les joueurs), dans l'emprise de la caisse :
			# caisse cerclée, tonneau, caisse à croisillon coiffée d'un sac. Avant, toutes étaient identiques.
			var h := absi(hash(str(it.key)))
			n.rotation.y = float(h % 628) * 0.01
			var band := iron if it.get("iron", false) else _mat(Color(0.35, 0.22, 0.12), 0.9, 0.0, "wood")
			var plank := _mat(Color(0.5, 0.33, 0.18).darkened(float(h / 7 % 4) * 0.06), 0.9, 0.0, "wood")
			match h % 3:
				0:
					_box_at(n, Vector3(0.8, 0.8, 0.8), plank, Vector3(0, 0.4, 0))
					_box_at(n, Vector3(0.88, 0.11, 0.88), band, Vector3(0, 0.15, 0))
					_box_at(n, Vector3(0.88, 0.11, 0.88), band, Vector3(0, 0.65, 0))
				1:
					_mesh_at(n, _cyl(0.34, 0.34, 0.86, 14), plank, Vector3(0, 0.43, 0))
					_mesh_at(n, _cyl(0.41, 0.41, 0.4, 14), plank, Vector3(0, 0.43, 0))      # panse
					for y in [0.1, 0.76]:
						_mesh_at(n, _cyl(0.38, 0.38, 0.06, 14), band, Vector3(0, y, 0))
					_mesh_at(n, _cyl(0.3, 0.3, 0.02, 14), plank, Vector3(0, 0.865, 0))
				_:
					_box_at(n, Vector3(0.8, 0.7, 0.8), plank, Vector3(0, 0.35, 0))
					for s in [-1.0, 1.0]:                       # croisillon sur deux faces
						_box_at(n, Vector3(0.08, 0.84, 0.04), band, Vector3(0, 0.35, 0.41 * s), Vector3(0, 0, 0.72))
						_box_at(n, Vector3(0.04, 0.84, 0.08), band, Vector3(0.41 * s, 0.35, 0), Vector3(0.72, 0, 0))
					var sack := Node3D.new()                    # support mis à l'échelle : le gabarit sculpté impose la sienne
					sack.position = Vector3(0.14, 0.76, -0.12)
					sack.scale = Vector3(1.15, 0.6, 0.85)
					n.add_child(sack)
					_mesh_at(sack, _sphere(0.3), _mat(Color(0.62, 0.52, 0.36), 1.0, 0.0, "cloth"), Vector3.ZERO)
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
			# (PB4) corps à part (rebond de pose / gonflement) + cercle de danger au RAYON EXACT des
			# dégâts, affiché pendant l'alerte (même lecture que l'OG : la zone vue = la hitbox).
			var r: float = float(it.get("radius", 240.0)) / Bridge.PX_PER_M
			var ring := MeshInstance3D.new()
			var tor := TorusMesh.new(); tor.inner_radius = r - 0.06; tor.outer_radius = r; tor.rings = 48; tor.ring_segments = 6
			ring.mesh = tor
			var rm := _glow(Color(1.0, 0.3, 0.2), 2.5)
			rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			ring.material_override = rm
			ring.position.y = 0.04
			ring.scale = Vector3(1, 0.2, 1)
			ring.name = "ring"
			ring.visible = false
			n.add_child(ring)
			var disc := MeshInstance3D.new()
			var pm := PlaneMesh.new(); pm.size = Vector2(r * 2.0, r * 2.0)
			disc.mesh = pm
			var dm := StandardMaterial3D.new()
			dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			dm.albedo_texture = GameData.light_texture()
			dm.albedo_color = Color(1.0, 0.25, 0.15, 0.0)
			disc.material_override = dm
			disc.position.y = 0.03
			disc.name = "disc"
			n.add_child(disc)
			n.set_meta("age", 0.0)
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
			# pose : chute + rebond (0,2 s) ; alerte : gonflement + tremblement, cercle de danger.
			var age: float = float(n.get_meta("age", 0.0)) + delta
			n.set_meta("age", age)
			var drop := clampf(age / 0.2, 0.0, 1.0)
			var y := (1.0 - (1.0 - pow(1.0 - drop, 3.0))) * 0.45 + sin(drop * PI) * (1.0 - drop) * 0.2
			var w := clampf((0.6 - f) / 0.6, 0.0, 1.0)
			var sw := 1.0 + 0.18 * w + (0.05 * sin(_t * 40.0) if w > 0.0 else 0.0)
			for c in n.get_children():
				if c.name != "ring" and c.name != "disc":
					c.position.y = (0.24 if c.name != "fuse" else 0.52) * sw + y
					c.scale = Vector3.ONE * sw
			var ring: MeshInstance3D = n.get_node("ring")
			ring.visible = w > 0.0
			(ring.material_override as StandardMaterial3D).albedo_color.a = 0.45 + 0.4 * (0.5 + 0.5 * sin(_t * 26.0))
			(n.get_node("disc").material_override as StandardMaterial3D).albedo_color.a = 0.28 * w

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

## Piédestal / autel / dalles d'énigme / portail : créés à la volée (ils peuvent apparaître en cours
## de salle : portail après le boss, autel ou piédestal d'un événement), état suivi chaque image.
func _sync_interactives(pr: Dictionary, delta: float) -> void:
	if pr.has("pedestal"):
		if _pedestal == null:
			_pedestal = _make_pedestal(pr.pedestal.center)
		var relic: Node3D = _pedestal.get_node("relic")
		relic.visible = not pr.pedestal.used
		relic.rotation.y += delta * 1.5
		relic.position.y = 1.65 + sin(_t * 2.0) * 0.08
		var locked: bool = pr.pedestal.locked
		for c in relic.get_children():
			var m: StandardMaterial3D = c.material_override
			m.albedo_color = Color(0.5, 0.5, 0.55) if locked else Color(1.0, 0.8, 0.35)
			m.emission_energy_multiplier = 0.2 if locked else 2.2
	if pr.has("altar"):
		if _altar == null:
			_altar = _make_altar(pr.altar.center)
		var used: bool = pr.altar.used
		var rune: MeshInstance3D = _altar.get_node("rune")
		rune.visible = not used
		(rune.material_override as StandardMaterial3D).emission_energy_multiplier = 1.2 + 0.8 * sin(_t * 2.5)
		for i in 4:
			var f: MeshInstance3D = _altar.get_node("flame%d" % i)
			f.visible = not used                       # pacte scellé : bougies éteintes
			f.scale = Vector3.ONE * (1.0 + 0.25 * sin(_t * 9.0 + i))
	# Dalles de l'énigme : couleur EXACTE de la simulation (éteinte / allumée), plus un relief lumineux.
	for i in pr.pads.size():
		if i >= _pads.size():
			var g = _r3(pr.pads[i].rect)
			_pads.append(_box_at(self, Vector3(g[1].x * 0.94, 0.08, g[1].z * 0.94), _glow(Color.BLACK, 0.0), g[0] + Vector3(0, 0.04, 0)))
		var c: Color = pr.pads[i].color
		var base: Color = pr.pads[i].base
		var m: StandardMaterial3D = _pads[i].material_override
		m.albedo_color = c
		var lit := c.get_luminance() > base.darkened(0.3).get_luminance()
		m.emission = base
		m.emission_energy_multiplier = 2.0 if lit else 0.0
		_pads[i].position.y = 0.04 if lit else 0.0
	if pr.has("portal"):
		if _portal == null:
			_portal = _make_portal(pr.portal)
		_portal.get_node("ring").rotation.y += delta * 0.8
		var v: MeshInstance3D = _portal.get_node("veil")
		(v.material_override as StandardMaterial3D).albedo_color.a = 0.35 + 0.15 * sin(_t * 3.0)
		_portal.get_node("floor").scale = Vector3.ONE * (1.0 + 0.08 * sin(_t * 3.4))
	# Animations d'ambiance des décors fixes (rouleaux du casino, lanterne du marchand).
	for c in get_children():
		for cc in c.get_children():
			if cc.has_meta("reel"):
				var k: int = cc.get_meta("reel")
				(cc.material_override as StandardMaterial3D).emission_energy_multiplier = 1.0 + 0.8 * absf(sin(_t * 2.0 + k * 1.3))
			elif cc.has_meta("sway"):
				cc.position.x = 1.1 + sin(_t * 1.5) * 0.04

# ------------------------------------------------------------------ coop « énigmes »
## Leviers (socle + bras qui bascule + lampe rouge/verte), herses internes pleine largeur (barreaux
## de fer, s'enfoncent dans le sol quand elles s'ouvrent), clé d'équipe dorée flottante, zone
## d'arrivée lumineuse. Les herses portent le NUMÉRO de la salle dont le levier les ouvre.
func _build_puzzle(pz: Dictionary) -> void:
	var wood := _mat(Color(0.4, 0.28, 0.16), 0.9)
	var iron := _mat(Color(0.3, 0.3, 0.33), 0.45, 0.8)
	for li in pz.levers.size():
		var c = pz.levers[li]
		var pc: Color = pz.get("lever_cols", [])[li] if li < pz.get("lever_cols", []).size() else Color(0.95, 0.25, 0.2)
		var n := Node3D.new()
		n.position = Bridge.to_3d(c)
		add_child(n)
		_box_at(n, Vector3(0.7, 0.35, 0.5), _mat(_biome.darkened(0.2), 0.95, 0.0, "stone"), Vector3(0, 0.175, 0))
		var arm := Node3D.new()
		arm.name = "arm"
		arm.position = Vector3(0, 0.35, 0)
		arm.rotation.z = 0.6                       # levier relevé (non tiré)
		n.add_child(arm)
		_mesh_at(arm, _cyl(0.05, 0.05, 0.9), wood, Vector3(0, 0.45, 0))
		_mesh_at(arm, _sphere(0.11), iron, Vector3(0, 0.92, 0))
		var lamp := _mesh_at(n, _sphere(0.1), _glow(pc, 2.5), Vector3(0.3, 0.45, 0.2))
		lamp.set_meta("pair", pc)                   # (PB7) même couleur que la herse ouverte ailleurs
		lamp.name = "lamp"
		_pz_levers.append(n)
	for gi in pz.gates.size():
		var g = _r3(pz.gates[gi])
		var gate := Node3D.new()
		gate.position = g[0]
		add_child(gate)
		var span: float = g[1].z
		var nb := int(span / 0.34)
		var bar := _cyl(0.05, 0.05, WALL_H)
		for i in nb + 1:
			var z := -span * 0.5 + span * float(i) / float(maxi(nb, 1))
			_mesh_at(gate, bar, iron, Vector3(0, WALL_H * 0.5, z))
		Kit.lots(gate)
		for y in [0.5, WALL_H - 0.3]:
			_box_at(gate, Vector3(0.12, 0.12, span), iron, Vector3(0, y, 0))
		# Plaque rouge au sol (verrou) et numéro de la salle qui détient le levier.
		var gcol: Color = pz.get("gate_cols", [])[gi] if gi < pz.get("gate_cols", []).size() else Color(0.85, 0.2, 0.2)
		var lock := _box_at(gate, Vector3(0.5, 0.04, span), _glow(gcol, 1.2), Vector3(0, 0.02, 0))
		lock.name = "lock"
		var lb := Label3D.new()
		lb.name = "dep"
		var gnm: String = str(pz.get("gate_names", [])[gi]) if gi < pz.get("gate_names", []).size() else ""
		lb.text = ("← " + gnm) if gnm != "" else "%d" % (int(pz.deps[gi]) + 1)   # qui doit tirer le levier
		lb.font_size = 96 if gnm == "" else 64
		lb.outline_size = 18
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.modulate = gcol.lerp(Color.WHITE, 0.35)
		lb.position = Vector3(0, WALL_H + 0.45, -span * 0.5 + 0.8)   # bout NORD : visible en vue 3/4
		gate.add_child(lb)
		_pz_gates.append(gate)
	var goal = _r3(pz.goal)
	var gm := _glow(Color(0.3, 0.85, 0.35), 1.2)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color.a = 0.5
	_pz_goal = _box_at(self, Vector3(goal[1].x, 0.03, goal[1].z), gm, goal[0] + Vector3(0, 0.02, 0))
	_pz_key = Node3D.new()
	_pz_key.position = Bridge.to_3d(pz.key, 0.9)
	add_child(_pz_key)
	var gold := _glow(Color(1.0, 0.8, 0.3), 1.8)
	gold.metallic = 0.8
	var tor := TorusMesh.new(); tor.inner_radius = 0.12; tor.outer_radius = 0.2
	_mesh_at(_pz_key, tor, gold, Vector3(0, 0.25, 0), Vector3(PI / 2, 0, 0))
	_box_at(_pz_key, Vector3(0.07, 0.5, 0.07), gold, Vector3(0, -0.15, 0))
	_box_at(_pz_key, Vector3(0.16, 0.06, 0.07), gold, Vector3(0.08, -0.32, 0))
	var kl := OmniLight3D.new()
	kl.light_color = Color(1.0, 0.8, 0.35)
	kl.light_energy = 1.2
	kl.omni_range = 2.5
	_pz_key.add_child(kl)

func _sync_puzzle(pz: Dictionary, delta: float) -> void:
	var k := clampf(delta * 8.0, 0.0, 1.0)
	for i in mini(_pz_levers.size(), pz.pulled.size()):
		var on: bool = pz.pulled[i]
		var arm: Node3D = _pz_levers[i].get_node("arm")
		arm.rotation.z = lerpf(arm.rotation.z, -0.6 if on else 0.6, k)
		var lm: StandardMaterial3D = (_pz_levers[i].get_node("lamp") as MeshInstance3D).material_override
		var pcol: Color = _pz_levers[i].get_node("lamp").get_meta("pair", Color(0.95, 0.25, 0.2))
		lm.albedo_color = pcol if on else pcol.darkened(0.55) * (0.75 + 0.25 * sin(_t * 4.0))   # pulse tant que non tiré
		lm.emission = lm.albedo_color
	for i in mini(_pz_gates.size(), pz.open.size()):
		var open: bool = pz.open[i]
		var gate: Node3D = _pz_gates[i]
		var target := -WALL_H - 0.1 if open else 0.0      # s'enfonce dans le sol
		gate.position.y = move_toward(gate.position.y, target, delta * 3.0)
		gate.visible = gate.position.y > -WALL_H
	if _pz_key:
		_pz_key.visible = not bool(pz.key)
		_pz_key.rotation.y += delta * 1.6
		_pz_key.position.y = 0.9 + sin(_t * 2.2) * 0.1
	if _pz_goal:
		(_pz_goal.material_override as StandardMaterial3D).albedo_color.a = 0.4 + 0.15 * sin(_t * 3.0)
