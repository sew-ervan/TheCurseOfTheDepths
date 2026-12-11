extends CanvasLayer
## SCÈNE 3D du NEXT Mode (Option A) : couche de RENDU indépendante posée sur la simulation 2D.
## - Ne s'active que si : réglage Rendu = NEXT, et (hub, coop donjon partagé, coop énigmes, ou) (salle dont TOUT le contenu est
##   représentable en 3D — Phase 2, cf. NextBridge.room_supported — ou boss DONT LE MODÈLE 3D
##   EXISTE). Sinon : rien n'est créé, l'image OG reste affichée telle quelle.
## - Activée : la 2D du monde est masquée (la SIMULATION continue de tourner, intacte : collisions,
##   IA, réseau, sauvegardes), le HUD (CanvasLayers) reste visible par-dessus, et une SubViewport 3D
##   (monde 3D PROPRE, own_world_3d) affiche l'arène + les acteurs synchronisés via NextBridge.
## - Désactivée (sortie de salle, autre réglage, menu) : viewport 3D LIBÉRÉ, 2D ré-affichée.
## Aucune ressource OG n'est modifiée ni remplacée.

const Bridge := preload("res://scripts/next/NextBridge.gd")
const Actor := preload("res://scripts/next/NextActor.gd")
const RoomRender := preload("res://scripts/next/NextRoom.gd")
const HubRender := preload("res://scripts/next/NextHub.gd")
const Biome := preload("res://scripts/next/NextBiome.gd")
const Kit := preload("res://scripts/next/NextKit.gd")
const Fx := preload("res://scripts/next/NextFx.gd")
const SpatialHud := preload("res://scripts/next/NextHud.gd")
var _hud3d: Control = null

## Boss disposant d'un modèle 3D (indice de monde) : 0 Roi Gobelin (Phase 0), 1 Roi Liche (Phase 1).
const BOSS_MODELS := [0, 1, 2, 3, 4, 5, 6]   # + Le Reflet (drapeau « reflection », tout monde)

var main: Node = null
var _active := false
var _ok := false               # l'image 3D précédente est allée au bout (cf. _process)
var _bad_key := 0              # salle que la 3D n'a pas su rendre : elle reste en 2D
var _first := true             # 1re image de la salle : caméra posée d'emblée sur le héros
var _shake := 0.0
var _cam_base := Vector3.ZERO
var _hidden_world: Node2D = null
var _hidden_layers: Array = []
var _container: SubViewportContainer
var _vp: SubViewport
var _root3d: Node3D
var _cam: Camera3D
var _actors := {}              # key -> NextActor
var _hazards := {}             # key -> MeshInstance3D
var _cam_focus := Vector3.ZERO
var _room3d: Node3D = null     # décor de salle (Phase 2) ; null en arène de boss générique
var _room_id := 0              # salle rendue (reconstruction au changement de salle)
var _room_node: Node = null
var _skip_walls := false       # les vrais murs (avec portes) viennent du décor de salle
var _hub_mode := false         # Phase 3 : le hub (campement) est rendu en 3D
var _hub3d: Node3D = null
var _shared_mode := false      # Phase 4 : coop « donjon partagé » (SharedWorld)
var _puzzle_mode := false      # coop « énigmes » (CoopWorld) : salle du héros local
var _puzzle_idx := 0
var _blasts := {}              # explosions récentes (GameData.next_blasts) -> MeshInstance3D

func _ready() -> void:
	layer = -1                 # sous le HUD et les menus ; la 2D du monde est masquée pendant l'activité
	process_mode = Node.PROCESS_MODE_PAUSABLE

static func boss_has_model(world_idx: int) -> bool:
	return world_idx in BOSS_MODELS

func _world() -> Node:
	if main == null or not is_instance_valid(main):
		return null
	var w = main.get("_current")
	if w == null or not is_instance_valid(w) or not w.is_in_group("world"):
		return null
	return w

func _process(delta: float) -> void:
	var w := _world()
	var want := false
	var snap := {}
	var room: Node = null
	var room_ok := false
	var key := 0                   # identité de la salle rendue (changement -> décor reconstruit)
	var cur: Node = main.get("_current") if main != null and is_instance_valid(main) else null
	var next_on := GameData.render_mode == GameData.RenderMode.NEXT
	var hub_ok := next_on and not NetManager.active and Bridge.is_hub(cur)
	# Phase 4 : coop « donjon partagé » (hôte ET clients : chaque poste rend SA réplique locale,
	# positions déjà interpolées par la synchro réseau -> le rendu n'a rien à savoir du réseau).
	var shared_ok := next_on and not hub_ok and Bridge.is_shared(cur)
	var puzzle_ok := next_on and not hub_ok and not shared_ok and Bridge.is_puzzle(cur)
	var pidx := Bridge.puzzle_room(cur) if puzzle_ok else 0
	if hub_ok:
		# Phase 3 : le hub entier (statues, forge, feu de camp, porte) est représentable.
		snap = Bridge.sample(cur)
		want = true
		room = cur
		key = cur.get_instance_id()
	elif shared_ok:
		snap = Bridge.sample(cur)
		want = true
		room_ok = true
		room = cur
		var g: Vector2i = cur.get("_grid")
		# (PB6) la clé inclut les PORTES : le décor 3D pouvait être construit AVANT que net_setup_room
		# (RPC) ne crée les portes de la salle -> même case, même clé -> jamais reconstruit : salle de
		# départ sans aucune porte en 3D (visible seulement pour un poste resté en 2D).
		var dk: Array = (cur.get("_doors") as Dictionary).keys()
		dk.sort()
		key = hash([cur.get_instance_id(), g.x, g.y, dk])
	elif puzzle_ok:
		# Coop « énigmes » : chaque poste rend la salle où se trouve SON héros (comme sa caméra 2D).
		snap = Bridge.sample(cur)
		snap.room = Bridge.puzzle_rect(pidx)
		want = true
		room_ok = true
		room = cur
		key = hash([cur.get_instance_id(), pidx])
	elif next_on and w != null and not NetManager.active:
		snap = Bridge.sample(w)
		room = w.get("_room")
		# Phase 2 : toute salle dont le contenu est ENTIÈREMENT représentable en 3D.
		room_ok = Bridge.room_supported(room)
		want = room_ok
		key = room.get_instance_id() if room != null and is_instance_valid(room) else 0
		for e in snap.entities:
			if e.kind == "boss" and (boss_has_model(int(e.get("world", -1))) or bool(e.get("reflection", false))):
				want = true
	# Filet de sécurité : si l'image 3D précédente n'est pas allée au bout (erreur de script), on rend
	# la main à la 2D pour cette salle plutôt que de laisser un écran 3D VIDE sur un monde masqué.
	if _active and not _ok:
		_bad_key = _room_id
		GameData.launch_step("NEXT : rendu 3D interrompu -> salle affichée en 2D")
		push_warning("NEXT : rendu 3D interrompu, repli 2D")
		_deactivate()
	if want and key != 0 and key == _bad_key:
		want = false
	_ok = false
	# Changement de salle : on reconstruit le décor (la salle précédente est libérée).
	if _active and want and room != null and key != _room_id:
		_deactivate()
	_skip_walls = room_ok
	if want and not _active:
		_hub_mode = hub_ok
		_shared_mode = shared_ok
		_puzzle_mode = puzzle_ok
		_puzzle_idx = pidx
		_room_id = key
		_activate(cur if (hub_ok or shared_ok or puzzle_ok) else w, snap)
		_room_node = room
		_room_id = key
		if room_ok:
			_room3d = RoomRender.new()
			_root3d.add_child(_room3d)
			var lay: Dictionary = Bridge.shared_layout(room) if shared_ok else (Bridge.puzzle_layout(room, pidx) if puzzle_ok else Bridge.room_layout(room))
			_room3d.build(lay, _biome_color(int(snap.world)), int(snap.world))
		elif hub_ok:
			_hub3d = HubRender.new()
			_root3d.add_child(_hub3d)
			_hub3d.build_hub(Bridge.hub_layout(cur))
	elif not want and _active:
		_deactivate()
	if _active:
		if _room3d and is_instance_valid(_room_node):
			var pr: Dictionary = Bridge.shared_props(_room_node) if _shared_mode else (Bridge.puzzle_props(_room_node, _puzzle_idx) if _puzzle_mode else Bridge.room_props(_room_node))
			_room3d.sync(pr, delta, _hero_pos())
		elif _hub3d and is_instance_valid(_room_node):
			var hp := Bridge.hub_props(_room_node)
			hp["hero"] = _hero_pos()            # fondu de la porte si elle masque le héros
			_hub3d.sync_hub(hp, delta)
		_sync(snap, delta)
	else:
		_ok = true

func _activate(w: Node, snap: Dictionary) -> void:
	_active = true
	GameData.next_active = true    # l'onde de choc 2D (écran) serait mal placée : la 3D la rend
	_hidden_world = w
	w.visible = false
	# Couches 2D d'AMBIANCE du monde (brume, post-traitement : layer < 5) masquées aussi ; le HUD et
	# les dialogues (layer >= 5) restent par-dessus la 3D.
	_hidden_layers.clear()
	# (Hub : son unique CanvasLayer EST le HUD — indications, panneau de classe — jamais masqué.)
	for c in ([] if _hub_mode else w.get_children()):
		if c is CanvasLayer and c.layer < 5 and c.visible:
			c.visible = false
			_hidden_layers.append(c)
	_container = SubViewportContainer.new()
	_container.stretch = true
	_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_container)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	var q := GameData.next_quality
	_vp.msaa_3d = Viewport.MSAA_4X if q >= 2 else (Viewport.MSAA_2X if q == 1 else Viewport.MSAA_DISABLED)
	_vp.mesh_lod_threshold = [5.0, 2.0, 1.0][clampi(q, 0, 2)]      # niveaux de détail des modèles sculptés
	if q <= 0:
		_vp.scaling_3d_scale = 0.75        # basse : moins de pixels 3D, le HUD reste net
	_vp.positional_shadow_atlas_size = 0 if q <= 0 else 2048
	_first = true
	_last_hero = Vector3.INF
	_lead = Vector3.ZERO
	_vp.handle_input_locally = false
	_container.add_child(_vp)
	_root3d = Node3D.new()
	_vp.add_child(_root3d)
	_build_arena(snap.room, int(snap.world))
	_hud3d = SpatialHud.new()
	_hud3d.stage = self
	add_child(_hud3d)

func _deactivate() -> void:
	_active = false
	if _hidden_world and is_instance_valid(_hidden_world):
		_hidden_world.visible = true
	for c in _hidden_layers:
		if is_instance_valid(c):
			c.visible = true
	_hidden_layers.clear()
	_hidden_world = null
	if _container:
		_container.queue_free()
	_container = null
	if _hud3d:
		_hud3d.queue_free()
	_hud3d = null
	_vp = null
	_root3d = null
	_cam = null
	_actors.clear()
	_hazards.clear()
	_room3d = null
	_hub3d = null
	_hub_mode = false
	_shared_mode = false
	_puzzle_mode = false
	_blasts.clear()
	GameData.next_active = false
	_room_node = null
	_room_id = 0

func _exit_tree() -> void:
	if _active:
		_deactivate()

# ------------------------------------------------------------------ arène
func _biome_color(w: int) -> Color:
	if _hub_mode:
		return Color(0.36, 0.33, 0.4)   # pierre du campement (ni biome ni donjon)
	var cols := [Color(0.42, 0.4, 0.36), Color(0.36, 0.38, 0.44), Color(0.46, 0.26, 0.22),
		Color(0.4, 0.38, 0.3), Color(0.34, 0.36, 0.5), Color(0.5, 0.46, 0.38), Color(0.24, 0.2, 0.3)]
	return cols[clampi(w, 0, cols.size() - 1)]

func _build_arena(room: Rect2, w: int) -> void:
	var bw := 7 if _hub_mode else clampi(w, 0, 6)
	var we := WorldEnvironment.new()
	we.environment = Biome.environment(bw)
	_root3d.add_child(we)
	_root3d.add_child(Biome.sun(bw))
	var size_m := room.size / Bridge.PX_PER_M
	var center := Bridge.to_3d(room.get_center())
	# Sol : dalles procédurales (shader original), teinte du biome.
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size_m
	floor_mi.mesh = pm
	_floor_mat = Biome.ground(bw)
	floor_mi.material_override = _floor_mat
	_waves.clear()
	Fx.shocks.clear()
	floor_mi.position = center
	_root3d.add_child(floor_mi)
	# Murs + piliers + braseros (lumière chaude vacillante = repères de bord d'arène).
	_root3d.add_child(Biome.particles(bw, Vector3(size_m.x, 0, size_m.y), center))
	var wall_mat: Material = Biome.ground(bw, true)
	var fire_col: Color = Biome.data(bw).fire
	var h := 2.2
	for side in (0 if _skip_walls else 4):   # salle réelle : murs à portes construits par NextRoom
		var horiz := side < 2
		h = 0.55 if side == 1 else 2.2      # côté caméra : muret bas
		var bm := BoxMesh.new()
		bm.size = Vector3(size_m.x + 1.0, h, 0.6) if horiz else Vector3(0.6, h, size_m.y + 1.0)
		var wm := MeshInstance3D.new()
		wm.mesh = bm
		wm.material_override = wall_mat
		var off := Vector3(0, h * 0.5, (-size_m.y * 0.5 - 0.3) if side == 0 else (size_m.y * 0.5 + 0.3)) if horiz \
			else Vector3((-size_m.x * 0.5 - 0.3) if side == 2 else (size_m.x * 0.5 + 0.3), h * 0.5, 0)
		wm.position = center + off
		if Kit.wall(_root3d, bw, bm.size, wm.position, wall_mat, ["north", "south", "west", "east"][side]):
			wm.free()
		else:
			_root3d.add_child(wm)
	for cx in [-1, 1]:
		for cz in [-1, 1]:
			var p := center + Vector3(cx * (size_m.x * 0.5 - 0.8), 0, cz * (size_m.y * 0.5 - 0.8))
			var pil := MeshInstance3D.new()
			var cm := CylinderMesh.new(); cm.top_radius = 0.35; cm.bottom_radius = 0.45; cm.height = 2.6
			pil.mesh = cm
			pil.material_override = wall_mat
			pil.position = p + Vector3(0, 1.3, 0)
			var sc: Array = Kit.deco(cm, Biome.stone(bw), cx + cz)
			if not sc.is_empty():
				pil.mesh = sc[0]
				pil.basis = sc[1]
			_root3d.add_child(pil)
			var fire := OmniLight3D.new()
			fire.light_color = fire_col
			fire.light_energy = 1.6
			fire.omni_range = 9.0
			fire.position = p + Vector3(0, 2.9, 0)
			fire.set_meta("flicker", randf() * 10.0)
			_root3d.add_child(fire)
			var flame := MeshInstance3D.new()
			var fm := SphereMesh.new(); fm.radius = 0.16; fm.height = 0.4
			flame.mesh = fm
			var fmat := StandardMaterial3D.new()
			fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			fmat.albedo_color = fire_col.lightened(0.3)
			fmat.emission_enabled = true
			fmat.emission = fire_col
			fmat.emission_energy_multiplier = 3.0
			flame.material_override = fmat
			flame.position = p + Vector3(0, 2.75, 0)
			_root3d.add_child(flame)
	_cam = Camera3D.new()
	_cam.fov = 46.0
	_cam.far = 120.0
	_root3d.add_child(_cam)
	_cam_focus = center
	_cam.position = center + Vector3(0, 13.0, 10.5)
	_cam.look_at(center)

# ------------------------------------------------------------------ synchronisation
func _sync(snap: Dictionary, delta: float) -> void:
	if _root3d == null:
		return
	var seen := {}
	var player_pos := Vector3.INF
	var boss_pos := Vector3.INF
	var boss_h := 3.0           # hauteur visuelle du boss (forme finale ×1.6, Reflet…)
	for e in snap.entities:
		seen[e.key] = true
		var a = _actors.get(e.key)
		# Classe changée (statue du hub) : le héros est reconstruit avec la nouvelle tenue/arme.
		if a != null and is_instance_valid(a) and e.kind == "player" and int(a.get_meta("cls", -1)) != int(e.get("cls", 0)) * 10 + int(e.get("weapon", 0)):
			a.queue_free()
			a = null
		if a == null or not is_instance_valid(a):
			a = Actor.create(e)
			a.set_meta("cls", int(e.get("cls", 0)) * 10 + int(e.get("weapon", 0)))
			a.set_meta("local", bool(e.get("local", false)))
			_root3d.add_child(a)
			_actors[e.key] = a
			if e.kind == "proj":
				_shooter_strikes(e, snap)
		if e.kind == "player" and e.get("aim", Vector2.ZERO) != Vector2.ZERO:
			a._aim = e.aim
			a._aim_t = 0.15
		elif e.kind == "enemy" or e.kind == "boss":
			e["look"] = _nearest_hero(e.pos, snap) - Vector2(e.pos)
		a.apply(e, delta)
		if e.kind == "player" and e.get("local", false):
			player_pos = a.position
		elif e.kind == "boss":
			boss_pos = a.position
			boss_h = float(a.get("_height")) * a.scale.y if a != null else 3.0
	for k in _actors.keys():
		if not seen.has(k):
			var a = _actors[k]
			if is_instance_valid(a):
				if a.kind == "proj" and _room3d != null:
					_room3d.chip(a.position)
				a.vanish()
			_actors.erase(k)
	_sync_hazards(snap.hazards)
	_sync_blasts()
	_sync_shocks(player_pos, delta)
	# Torches vacillantes.
	for n in _root3d.get_children():
		if n is OmniLight3D and n.has_meta("flicker"):
			var ph: float = n.get_meta("flicker")
			n.light_energy = 1.5 + 0.25 * sin(Time.get_ticks_msec() * 0.011 + ph) + 0.1 * sin(Time.get_ticks_msec() * 0.037 + ph)
	_update_camera(player_pos, boss_pos, boss_h, snap, delta)
	# Atteint seulement si tout s'est construit et synchronisé (cf. filet de sécurité de _process).
	if _hud3d:
		_hud3d.feed(snap, delta)
	_ok = _cam != null and (_room3d == null or _room3d.built)

## Caméra 3/4 : suit le héros (avec une légère avance dans le sens du déplacement) ; face à un boss,
## cadre le duel ENTIER (recul selon la distance et la taille du boss). Bornée à la salle pour ne pas
## montrer le vide, posée d'emblée au changement de salle (aucun balayage), secouée par les impacts.
func _update_camera(hero: Vector3, boss: Vector3, boss_h: float, snap: Dictionary, delta: float) -> void:
	if hero == Vector3.INF:
		return
	var focus := hero
	var dist := 0.0
	if boss != Vector3.INF:
		dist = hero.distance_to(boss)
		focus = hero.lerp(boss, 0.36)
	elif _last_hero != Vector3.INF:
		var v := (hero - _last_hero) / maxf(delta, 0.001)
		_lead = _lead.lerp(v.limit_length(6.0) * 0.16, clampf(delta * 2.0, 0.0, 1.0))
		focus += _lead
	_last_hero = hero
	var back := 7.0 + clampf(dist * 0.34, 0.0, 6.0) + (clampf((boss_h - 2.6) * 1.1, 0.0, 6.0) if boss != Vector3.INF else 0.0)
	if _hub_mode:
		back = 9.6                 # campement : statues, forge et porte tiennent dans l'image
	elif boss != Vector3.INF:
		back += 0.8
	var r: Rect2 = snap.room
	var lo := Bridge.to_3d(r.position)
	var hi := Bridge.to_3d(r.end)
	var mx := minf(4.2, (hi.x - lo.x) * 0.5)
	var mz := minf(2.6, (hi.z - lo.z) * 0.5)
	focus.x = clampf(focus.x, lo.x + mx, hi.x - mx)
	focus.z = clampf(focus.z, lo.z + mz, hi.z - mz)
	var k := 1.0 if _first else clampf(delta * 5.0, 0.0, 1.0)
	_cam_focus = _cam_focus.lerp(focus, k)
	_cam_base = _cam_base.lerp(_cam_focus + Vector3(0, back * 1.12, back), k)
	_first = false
	_shake = maxf(0.0, _shake - delta * 1.6)
	var jit := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.16 * _shake * _shake * (GameData.shake_intensity / 100.0) if GameData.screen_shake else Vector3.ZERO
	_cam.position = _cam_base + jit
	_cam.look_at(_cam_focus + Vector3(0, 0.7, -0.7) + jit * 0.5)

var _last_hero := Vector3.INF
var _lead := Vector3.ZERO

## Zones de danger : disque teinté + contour net AU RAYON EXACT des dégâts + remplissage qui grandit
## jusqu'au bord à l'instant de l'impact (on lit le temps restant d'un coup d'œil), puis déflagration.
func _sync_hazards(list: Array) -> void:
	var seen := {}
	for h in list:
		seen[h.key] = true
		var n: Node3D = _hazards.get(h.key)
		var r: float = float(h.radius) / Bridge.PX_PER_M
		if n == null or not is_instance_valid(n):
			n = Node3D.new()
			var c: Color = h.color
			for q in ["disc", "fill"]:
				var mi := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 1.0; cm.bottom_radius = 1.0; cm.height = 0.02; cm.radial_segments = 40; cm.rings = 1
				mi.mesh = cm
				mi.material_override = Fx.glow(c, 0.2, false)
				mi.name = q
				mi.position.y = 0.02 if q == "disc" else 0.03
				n.add_child(mi)
			var rg := MeshInstance3D.new()
			var tor := TorusMesh.new()
			tor.inner_radius = 0.95; tor.outer_radius = 1.0; tor.rings = 48; tor.ring_segments = 6
			rg.mesh = tor
			rg.material_override = Fx.glow(c.lightened(0.25), 0.95)
			rg.name = "edge"
			n.add_child(rg)
			n.set_meta("total", maxf(0.2, float(h.left)))
			_root3d.add_child(n)
			_hazards[h.key] = n
		n.position = Bridge.to_3d(h.pos, 0.02)
		n.set_meta("col", h.color)
		n.set_meta("r", r)
		var f := 1.0 - clampf(float(h.left) / float(n.get_meta("total")), 0.0, 1.0)
		n.set_meta("f", f)
		n.get_node("disc").scale = Vector3(r, 1, r)
		n.get_node("edge").scale = Vector3(r, 0.6, r)
		n.get_node("fill").scale = Vector3(maxf(0.01, r * f), 1, maxf(0.01, r * f))
		((n.get_node("fill") as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = 0.25 + 0.3 * f
		((n.get_node("edge") as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.001 * (8.0 + 22.0 * f))
	for k in _hazards.keys():
		if not seen.has(k):
			var n = _hazards[k]
			if is_instance_valid(n):
				if float(n.get_meta("f", 0.0)) > 0.7:     # arrivée à terme : impact
					var rad: float = n.get_meta("r")
					Fx.ring(_root3d, n.position, n.get_meta("col"), rad, 0.35)
					Fx.burst(_root3d, n.position + Vector3(0, 0.15, 0), n.get_meta("col"), 14, 5.0, 0.5, 0.1)
					Fx.shock(n.position, 0.55)
					Fx.scorch(_root3d, n.position, rad * 0.8)
				n.queue_free()
			_hazards.erase(k)

var _floor_mat: ShaderMaterial = null
var _waves: Array = []          # ondes visibles dans le sol (flaques, veines) : [pos, âge, force]
var _step_t := 0.0
var _step_pos := Vector3.INF

## Le DÉCOR réagit : secousse, poussière et gravats, caisses qui sautent (NextRoom.shock), ondes dans
## le sol (rides des flaques, embrasement des veines) ; chaque pas du héros ride aussi l'eau.
func _sync_shocks(hero: Vector3, delta: float) -> void:
	for s in Fx.shocks:
		shake(0.65 * float(s.force))
		if _room3d != null and _room3d.built:
			_room3d.shock(s.pos, float(s.force))
		_waves.append([s.pos, 0.0, float(s.force)])
	Fx.shocks.clear()
	_step_t -= delta
	if hero != Vector3.INF and _step_t <= 0.0:
		_step_t = 0.28
		if _step_pos != Vector3.INF and _step_pos.distance_to(hero) > 0.4:
			_waves.append([hero, 0.0, 0.12])
		_step_pos = hero
	var live: Array = []
	for w in _waves:
		w[1] += delta
		if w[1] < 1.6:
			live.append(w)
	_waves = live.slice(maxi(0, live.size() - 6))
	if _floor_mat != null:
		var v := PackedVector4Array()
		for i in 6:
			v.append(Vector4(_waves[i][0].x, _waves[i][0].z, _waves[i][1], _waves[i][2]) if i < _waves.size() else Vector4(0, 0, 9.0, 0))
		_floor_mat.set_shader_parameter("waves", v)

func shake(amount: float) -> void:
	_shake = minf(1.0, _shake + amount)

## Explosions (kamikazes, boss, coop) : boule de feu 3D qui gonfle et s'éteint en ~0,45 s, à la
## position MONDE de l'explosion (remplace l'onde de choc 2D, calculée en coordonnées écran 2D).
func _sync_blasts() -> void:
	var now := Time.get_ticks_msec()
	var seen := {}
	for b in GameData.next_blasts:
		var age := (now - int(b.t)) / 1000.0
		if age > 0.45:
			continue
		var k := "%d_%d_%d" % [int(b.t), int(b.pos.x), int(b.pos.y)]
		seen[k] = true
		var mi: MeshInstance3D = _blasts.get(k)
		if mi == null or not is_instance_valid(mi):
			mi = MeshInstance3D.new()
			var sm := SphereMesh.new(); sm.radius = 1.0; sm.height = 2.0; sm.radial_segments = 16; sm.rings = 8
			mi.mesh = sm
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			var kc: Dictionary = preload("res://scripts/fx/BombFx.gd").colors(str(b.get("kind", "")))
			var fc: Color = kc.fire if str(b.get("kind", "")) != "" else Color(1.0, 0.55, 0.2)
			m.albedo_color = Color(fc.r, fc.g, fc.b, 0.9)
			# (PB4) anneau de choc AU SOL qui s'étend jusqu'au rayon des dégâts
			var rg := MeshInstance3D.new()
			var tor := TorusMesh.new(); tor.inner_radius = 0.9; tor.outer_radius = 1.0; tor.rings = 48; tor.ring_segments = 6
			rg.mesh = tor
			var rmat := m.duplicate() as StandardMaterial3D
			rg.material_override = rmat
			rg.name = "ring"
			mi.add_child(rg)
			mi.material_override = m
			mi.position = Bridge.to_3d(b.pos, 0.6)
			_root3d.add_child(mi)
			_blasts[k] = mi
			Fx.burst(_root3d, mi.position, fc, 22, 7.0, 0.7, 0.13)
			Fx.burst(_root3d, mi.position, Color(0.2, 0.18, 0.18), 10, 2.4, 1.1, 0.3)
			Fx.flash(_root3d, mi.position + Vector3(0, 0.8, 0), fc, 8.0, 0.4)
			Fx.shock(mi.position, 0.9)
			Fx.scorch(_root3d, mi.position, 1.8)
		var f := clampf(age / 0.45, 0.0, 1.0)
		# rayon réel (px -> m) quand il est connu (bombes, explosifs) ; ancienne taille sinon
		var rr: float = float(b.get("radius", 0.0)) / Bridge.PX_PER_M
		var full: float = rr if rr > 0.0 else 2.4
		mi.scale = Vector3.ONE * (lerpf(0.2, 0.55, sqrt(f)) * full if rr > 0.0 else lerpf(0.4, 2.4, sqrt(f)))
		var rg3: MeshInstance3D = mi.get_node("ring")
		# l'anneau (enfant) : rayon monde = full * ease ; compense l'échelle de la boule
		var ring_r: float = full * (1.0 - pow(1.0 - f, 3.0))
		rg3.scale = Vector3(ring_r, 0.15 * full, ring_r) / maxf(0.01, mi.scale.x)
		rg3.position.y = -0.55 / maxf(0.01, mi.scale.x)
		(rg3.material_override as StandardMaterial3D).albedo_color.a = 0.9 * (1.0 - f)
		(mi.material_override as StandardMaterial3D).albedo_color.a = 0.9 * (1.0 - f)
	for k in _blasts.keys():
		if not seen.has(k):
			if is_instance_valid(_blasts[k]):
				_blasts[k].queue_free()
			_blasts.erase(k)

## Position 3D du héros LOCAL (fondu des piliers qui le masqueraient ; en coop, le sien).
func _hero_pos() -> Vector3:
	var any := Vector3.INF
	for k in _actors:
		var a = _actors[k]
		if is_instance_valid(a) and a.kind == "player":
			if bool(a.get_meta("local", false)):
				return a.position
			any = a.position
	return any

## Un projectile vient d'apparaître : le personnage le plus proche de son départ joue son tir (aucune
## donnée réseau nécessaire -> identique chez l'hôte et les clients).
func _shooter_strikes(pr: Dictionary, snap: Dictionary) -> void:
	var best = null
	var bd := 150.0
	for e in snap.entities:
		var ok: bool = e.kind == "player" if pr.friendly else (e.kind == "enemy" or e.kind == "boss")
		if ok and _actors.has(e.key):
			var d: float = Vector2(e.pos).distance_to(pr.pos)
			if d < bd:
				bd = d
				best = _actors[e.key]
	if best != null and is_instance_valid(best):
		best.strike(pr.get("dir", Vector2.ZERO))

func _nearest_hero(pos: Vector2, snap: Dictionary) -> Vector2:
	var best := pos
	var bd := INF
	for e in snap.entities:
		if e.kind == "player" and not bool(e.get("dead", false)):
			var d: float = pos.distance_to(e.pos)
			if d < bd:
				bd = d
				best = e.pos
	return best
