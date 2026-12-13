extends Node2D
## Salle de jeu. Portage condensé de src/Room.{h,cpp}.
## Construit le sol, les murs (avec ouvertures aux portes), fait apparaître les
## ennemis, applique les coups de mêlée du joueur et détecte le passage des portes.

signal door_entered(direction: String)
signal room_cleared

const ENEMY_SCENE := preload("res://scenes/enemies/Enemy.tscn")
const BOSS_SCENE := preload("res://scenes/enemies/Boss.tscn")
const PROJECTILE_SCENE := preload("res://scenes/Projectile.tscn")
const DOOR_GAP := 160.0        # largeur de l'ouverture d'une porte
const WALL_THICK := 40.0

var room_data: Dictionary
var player: Node2D
var _cleared := false
var _door_rects: Dictionary = {}   # "north" -> Rect2
var _gates: Array = []             # grilles bloquant les portes tant que non nettoyée
var _door_markers: Dictionary = {} # dir -> ColorRect (indicateur vert = passable)
var _door_armed := false           # front montant : n'ouvre qu'en ENTRANT dans la zone

# Butin & interactifs (nœuds créés en code, collision manuelle comme le reste).
var _pickups: Array = []           # [{node, kind, value}]  kind = "gold"/"heal"/"key"
var _crates: Array = []            # [{rect, node, hp}]
var _chests: Array = []            # [{rect, node, opened}]
var _has_merchant := false
var _glass := false                # événement « Fil du rasoir » : + dégâts ennemis / + or
var _merchant_rect := Rect2()
var _has_casino := false
var _casino_rect := Rect2()
var _has_portal := false
var _portal_center := Vector2.ZERO
var _pedestal: Dictionary = {}     # {center, node, used}  relique gratuite (salle trésor)
var _altar: Dictionary = {}        # {center, node, used}  pacte (salle démoniaque)
var _spikes: Array = []            # [{rect}]  pièges à pics (dégâts au contact)
var _spike_cd := 0.0
var _bombs_active: Array = []      # [{node, pos, fuse}] bombes posées par le joueur
const BOMB_FX := preload("res://scripts/fx/BombFx.gd")
const BOMB_FUSE := 1.6                 # mèche (s)
const BOMB_RADIUS := 240.0             # rayon des dégâts (px) = cercle de danger affiché
var _secret_walls: Array = []      # [{center, body, broken}] murs cassables (secret)
var _poison: Array = []            # [{center, radius}] flaques de poison (DoT)
var _turrets: Array = []           # [{pos, cd}] tourelles qui tirent
var _moving_spikes: Array = []     # [{rect, node}] pics rétractables (on/off cyclique)
var _ms_t := 0.0
var _collapse: Array = []          # [{rect, node, state, timer}] sol qui s'effondre
# --- Énigme « Simon » (salle trésor) : reproduire la séquence de dalles pour déverrouiller ---
var _pz_active := false
var _pz_solved := false
var _pz_pads: Array = []           # [{rect, node:ColorRect, base:Color}]
var _pz_seq: Array = []            # indices de dalles à reproduire
var _pz_input: Array = []          # saisie en cours
var _pz_show := true               # phase démonstration (sinon phase saisie)
var _pz_show_i := 0
var _pz_t := 0.0
var _pz_last_pad := -1             # anti-répétition (détection d'entrée sur dalle)

@onready var _projectiles: Node2D = $Projectiles

func setup(data: Dictionary, p: Node2D) -> void:
	room_data = data
	player = p

func _ready() -> void:
	_build_floor()
	_build_walls()
	_build_hazards()
	_build_secrets()
	if int(room_data.get("type", -1)) == WorldGenerator.RoomType.START:
		var camp: Node2D = preload("res://scripts/fx/StartCamp.gd").new()
		camp.position = Vector2(GameData.ROOM_SIZE.x * 0.5, GameData.ROOM_SIZE.y * 0.32)
		camp.z_index = -5
		camp.name = "StartCamp"
		add_child(camp)
	_spawn_contents()
	_apply_room_event()
	_cleared = _count_enemies() == 0
	# (PB3) Boss déjà vaincu (retour dans la salle, reprise de run) : le portail est un ÉTAT de la
	# progression — salle du boss nettoyée => portail ouvert — et non un objet créé une seule fois
	# à la mort du boss (il disparaissait dès qu'on changeait de salle).
	if int(room_data.get("type", -1)) == WorldGenerator.RoomType.BOSS and _cleared \
			and (bool(room_data.get("cleared", false)) or bool(room_data.get("portal", false))) and not _has_portal:
		room_data["portal"] = true
		_spawn_exit_portal()
	if _cleared:
		room_data["cleared"] = true
		_open_gates()
		room_cleared.emit()

func _build_floor() -> void:
	var s := GameData.ROOM_SIZE
	var biome: int = GameData.current_world()
	# Sol : tuile procédurale répétée sur toute la salle.
	_add_tiled(GameData.floor_tile(biome), Vector2.ZERO, s, -10)
	# Bordures en pierre (décor ; la collision est gérée par _build_walls).
	var wall := GameData.wall_tile(biome)
	_add_tiled(wall, Vector2.ZERO, Vector2(s.x, WALL_THICK), -9)                       # haut
	_add_tiled(wall, Vector2(0, s.y - WALL_THICK), Vector2(s.x, WALL_THICK), -9)        # bas
	_add_tiled(wall, Vector2.ZERO, Vector2(WALL_THICK, s.y), -9)                        # gauche
	_add_tiled(wall, Vector2(s.x - WALL_THICK, 0), Vector2(WALL_THICK, s.y), -9)        # droite

## Sprite2D qui répète une petite tuile sur une zone (via region + texture_repeat).
func _add_tiled(tex: Texture2D, pos: Vector2, size: Vector2, z: int) -> void:
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = false
	spr.position = pos
	spr.z_index = z
	spr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	spr.region_enabled = true
	spr.region_rect = Rect2(Vector2.ZERO, size)
	# Relief : géré par les VRAIES normal maps (CanvasTexture) + torches quand l'éclairage
	# dynamique est actif. Le shader de relief approximatif hérité n'est plus appliqué (il
	# assombrissait les tuiles plates sous le pipeline HDR sans torche -> donjon noir).
	add_child(spr)

func _build_walls() -> void:
	var s := GameData.ROOM_SIZE
	var cx := s.x * 0.5
	var cy := s.y * 0.5
	# Chaque côté : mur plein, ou deux segments encadrant l'ouverture si porte.
	_wall_side("north", Vector2(0, 0), Vector2(s.x, WALL_THICK), true, cx)
	_wall_side("south", Vector2(0, s.y - WALL_THICK), Vector2(s.x, WALL_THICK), true, cx)
	_wall_side("west", Vector2(0, 0), Vector2(WALL_THICK, s.y), false, cy)
	_wall_side("east", Vector2(s.x - WALL_THICK, 0), Vector2(WALL_THICK, s.y), false, cy)

func _wall_side(dir: String, pos: Vector2, size: Vector2, horizontal: bool, center: float) -> void:
	var has_door: bool = room_data.get(dir, false)
	if has_door:
		var gap_a := center - DOOR_GAP * 0.5
		var gap_b := center + DOOR_GAP * 0.5
		if horizontal:
			_add_wall(pos, Vector2(gap_a - pos.x, size.y))
			_add_wall(Vector2(gap_b, pos.y), Vector2(pos.x + size.x - gap_b, size.y))
			_add_gate(Vector2(gap_a, pos.y), Vector2(DOOR_GAP, size.y))
		else:
			_add_wall(pos, Vector2(size.x, gap_a - pos.y))
			_add_wall(Vector2(pos.x, gap_b), Vector2(size.x, pos.y + size.y - gap_b))
			_add_gate(Vector2(pos.x, gap_a), Vector2(size.x, DOOR_GAP))
		# Zone de détection de la porte, juste à l'intérieur de l'ouverture.
		var s := GameData.ROOM_SIZE
		match dir:
			"north": _door_rects[dir] = Rect2(gap_a, 0, DOOR_GAP, 70)
			"south": _door_rects[dir] = Rect2(gap_a, s.y - 70, DOOR_GAP, 70)
			"west": _door_rects[dir] = Rect2(0, gap_a, 70, DOOR_GAP)
			"east": _door_rects[dir] = Rect2(s.x - 70, gap_a, 70, DOOR_GAP)
		# Indicateur VERT au seuil si la salle est déjà nettoyée (porte franchissable).
		if room_data.get("cleared", false):
			_add_door_marker(dir)
	else:
		_add_wall(pos, size)

## Marqueur vert au seuil d'une porte franchissable (style SFML : vert = passable).
func _add_door_marker(dir: String) -> void:
	if not _door_rects.has(dir) or _door_markers.has(dir):
		return
	var rect: Rect2 = _door_rects[dir]
	# Seuil lumineux dégradé (vert = franchissable, nuancé biome) au lieu du bloc vert plat.
	var biome: int = GameData.current_world()
	var vertical := dir == "north" or dir == "south"
	var m := Sprite2D.new()
	m.texture = GameData.threshold_glow_texture(vertical, biome)
	m.centered = false
	m.position = rect.position
	# Le halo est clair côté mur : on le retourne pour les portes sud/est (mur côté opposé).
	m.flip_v = dir == "south"
	m.flip_h = dir == "east"
	m.z_index = -1
	add_child(m)
	_door_markers[dir] = m

func _add_wall(pos: Vector2, size: Vector2) -> void:
	if size.x <= 0 or size.y <= 0:
		return
	var body := StaticBody2D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	body.position = pos + size * 0.5
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	add_child(body)

## Grille qui ferme physiquement une porte tant que la salle n'est pas nettoyée.
func _add_gate(pos: Vector2, size: Vector2) -> void:
	if room_data.get("cleared", false):
		return   # salle déjà nettoyée (départ, revisite) : portes ouvertes d'emblée
	var body := StaticBody2D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	body.position = pos + size * 0.5
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	# HERSE de fer (porte verrouillée) : vrais barreaux ombrés, teintés par biome, au lieu
	# du rectangle rouge plat. Barreaux verticaux pour les portes nord/sud, horizontaux est/ouest.
	var biome: int = GameData.current_world()
	var vertical := size.x > size.y
	var bars := Sprite2D.new()
	bars.texture = GameData.gate_bars_texture(vertical, biome)
	bars.centered = true
	bars.z_index = 1
	body.add_child(bars)
	# Léger reflet rougeâtre résiduel (lecture « verrouillé ») via une modulation discrète.
	bars.modulate = Color(1.0, 0.86, 0.84)
	add_child(body)
	_gates.append(body)

func _open_gates() -> void:
	for g in _gates:
		if is_instance_valid(g):
			g.queue_free()
	_gates.clear()
	# La salle est nettoyée : les portes deviennent VERTES (franchissables).
	for dir in _door_rects.keys():
		_add_door_marker(dir)

## Level design : obstacles (piliers) + pièges à pics. Déterministe par salle (graine)
## pour que la même salle garde la même disposition à la revisite.
func _build_hazards() -> void:
	var type: int = room_data.get("type", WorldGenerator.RoomType.NORMAL)
	if type != WorldGenerator.RoomType.NORMAL and type != WorldGenerator.RoomType.CHALLENGE \
			and type != WorldGenerator.RoomType.CURSED:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d,%d,%d" % [room_data.get("gx", 0), room_data.get("gy", 0), GameData.run_seed])
	_build_pillars(rng.randi() % 5, rng)
	# Un hazard varié par salle (ou aucun, pour respirer).
	match rng.randi() % 6:
		0: _build_spikes(rng)
		1: _build_poison(rng)
		2: _build_turrets(rng)
		3: _build_moving_spikes(rng)
		4: _build_collapse(rng)
		_: pass

func _build_pillars(pattern: int, rng: RandomNumberGenerator) -> void:
	var s := GameData.ROOM_SIZE
	var cx := s.x * 0.5
	var cy := s.y * 0.5
	match pattern:
		1:  # quatre piliers en carré
			for p in [Vector2(0.3, 0.32), Vector2(0.7, 0.32), Vector2(0.3, 0.68), Vector2(0.7, 0.68)]:
				_add_pillar(Vector2(s.x * p.x, s.y * p.y), Vector2(96, 96))
		2:  # bloc central
			for off in [Vector2(-80, -80), Vector2(80, -80), Vector2(-80, 80), Vector2(80, 80)]:
				_add_pillar(Vector2(cx, cy) + off, Vector2(90, 90))
		3:  # éparpillés
			for i in rng.randi_range(3, 5):
				_add_pillar(Vector2(rng.randf_range(400, s.x - 400), rng.randf_range(300, s.y - 300)), Vector2(80, 80))
		4:  # deux rangées
			for yy in [0.3, 0.5, 0.7]:
				_add_pillar(Vector2(s.x * 0.34, s.y * yy), Vector2(84, 84))
				_add_pillar(Vector2(s.x * 0.66, s.y * yy), Vector2(84, 84))
		_:
			pass

func _add_pillar(center: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	body.position = center
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	# Visuel = vrai bloc de pierre dessiné (assets/textures/pillar.png, 64x64) étiré à la taille
	# de collision. Remplace l'ancien ColorRect gris (relief/joints/mousse dessinés).
	var vis := Sprite2D.new()
	vis.texture = load("res://assets/textures/pillar.png")
	vis.scale = Vector2(size.x / 64.0, size.y / 64.0)
	body.add_child(vis)                 # centré sur le corps (origine = centre)
	GameData.add_occluder(body, size)   # ombre portée de la torche
	add_child(body)

func _build_spikes(rng: RandomNumberGenerator) -> void:
	var s := GameData.ROOM_SIZE
	var origin := Vector2(rng.randf_range(300, s.x - 500), rng.randf_range(250, s.y - 450))
	var cols := rng.randi_range(3, 5)
	var rows := rng.randi_range(2, 3)
	for r in rows:
		for c in cols:
			var pos := origin + Vector2(c * 70, r * 70)
			var vis := ColorRect.new()
			vis.color = Color(0.55, 0.3, 0.32)
			vis.size = Vector2(60, 60)
			vis.position = pos
			vis.z_index = -8
			add_child(vis)
			_spikes.append(Rect2(pos, Vector2(60, 60)))

## Flaques de poison : dégâts sur la durée quand on est dedans.
func _build_poison(rng: RandomNumberGenerator) -> void:
	var s := GameData.ROOM_SIZE
	for i in rng.randi_range(2, 4):
		var c := Vector2(rng.randf_range(320, s.x - 320), rng.randf_range(320, s.y - 320))
		var radius := rng.randf_range(90, 140)
		var spr := Sprite2D.new()
		spr.texture = GameData.light_texture()          # blob radial doux
		spr.position = c
		spr.modulate = Color(0.35, 0.9, 0.35, 0.55)
		spr.scale = Vector2(radius / 128.0, radius / 128.0)
		spr.z_index = -8
		add_child(spr)
		_poison.append({"center": c, "radius": radius})

## Tourelles fixes qui tirent sur le joueur périodiquement.
func _build_turrets(rng: RandomNumberGenerator) -> void:
	var s := GameData.ROOM_SIZE
	for i in rng.randi_range(1, 3):
		var pos := Vector2(rng.randf_range(120, s.x - 120), [140.0, s.y - 140.0][rng.randi() % 2])
		var vis := ColorRect.new()
		vis.color = Color(0.28, 0.3, 0.34)
		vis.size = Vector2(54, 54)
		vis.position = pos - Vector2(27, 27)
		var eye := ColorRect.new()
		eye.color = Color(0.9, 0.3, 0.2)
		eye.size = Vector2(20, 20)
		eye.position = pos - Vector2(10, 10)
		add_child(vis); add_child(eye)
		_turrets.append({"pos": pos, "cd": rng.randf_range(0.4, 2.4)})

## Pics rétractables : dangereux 1 s sur 2 (télégraphié par la couleur).
func _build_moving_spikes(rng: RandomNumberGenerator) -> void:
	var s := GameData.ROOM_SIZE
	var origin := Vector2(rng.randf_range(300, s.x - 500), rng.randf_range(280, s.y - 400))
	for c in rng.randi_range(4, 6):
		var pos := origin + Vector2(c * 68, 0)
		var vis := ColorRect.new()
		vis.size = Vector2(60, 60)
		vis.position = pos
		vis.z_index = -8
		add_child(vis)
		_moving_spikes.append({"rect": Rect2(pos, Vector2(60, 60)), "node": vis})

## Sol qui s'effondre : se fissure quand on marche dessus, puis cède.
func _build_collapse(rng: RandomNumberGenerator) -> void:
	var s := GameData.ROOM_SIZE
	var origin := Vector2(rng.randf_range(300, s.x - 500), rng.randf_range(280, s.y - 400))
	var cols := rng.randi_range(3, 5)
	var rows := rng.randi_range(2, 3)
	for r in rows:
		for c in cols:
			var pos := origin + Vector2(c * 72, r * 72)
			var vis := ColorRect.new()
			vis.color = Color(0.22, 0.2, 0.17)
			vis.size = Vector2(66, 66)
			vis.position = pos
			vis.z_index = -8
			add_child(vis)
			_collapse.append({"rect": Rect2(pos, Vector2(66, 66)), "node": vis, "state": "idle", "timer": 0.0})

## Mur cassable (à la bombe) cachant une récompense, dans ~40% des salles éligibles.
func _build_secrets() -> void:
	var type: int = room_data.get("type", WorldGenerator.RoomType.NORMAL)
	if type != WorldGenerator.RoomType.NORMAL and type != WorldGenerator.RoomType.CHALLENGE \
			and type != WorldGenerator.RoomType.TREASURE:
		return
	if room_data.get("cleared", false):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("secret,%d,%d,%d" % [room_data.get("gx", 0), room_data.get("gy", 0), GameData.run_seed])
	if rng.randf() >= 0.4:
		return
	var s := GameData.ROOM_SIZE
	var center := Vector2(rng.randf_range(320, s.x - 320), rng.randf_range(320, s.y - 320))
	_spawn_secret_wall(center, rng)

## Crée un mur cassable (à la bombe) cachant une récompense, à `center`.
func _spawn_secret_wall(center: Vector2, rng: RandomNumberGenerator) -> void:
	var size := Vector2(110, 110)
	var body := StaticBody2D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	body.position = center
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	# (PB2) Visuel : le MÊME bloc de pierre que les piliers, mais FISSURÉ (secret_wall.png, généré par
	# tools/gen_secret_wall.gd) — remplace l'ancien carré uni + 3 barres sombres (ébauche).
	var vis := Sprite2D.new()
	vis.texture = load("res://assets/textures/secret_wall.png")
	vis.scale = size / 64.0
	vis.flip_h = rng.randf() < 0.5               # variété d'une salle à l'autre
	body.add_child(vis)
	# Indice discret : quelques grains de poussière tombent des fissures.
	var dust := CPUParticles2D.new()
	dust.amount = maxi(1, int(4 * GameData.particle_scale()))
	dust.lifetime = 1.4
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(size.x * 0.35, 4)
	dust.position = Vector2(0, -size.y * 0.15)
	dust.direction = Vector2.DOWN
	dust.spread = 10.0
	dust.gravity = Vector2(0, 60)
	dust.initial_velocity_min = 5.0; dust.initial_velocity_max = 15.0
	dust.scale_amount_min = 1.5; dust.scale_amount_max = 2.5
	dust.color = Color(0.7, 0.65, 0.55, 0.7)
	body.add_child(dust)
	GameData.add_occluder(body, size)            # ombre portée comme les piliers
	add_child(body)
	_secret_walls.append({"center": center, "body": body, "broken": false})

func _spawn_contents() -> void:
	var type: int = room_data.get("type", WorldGenerator.RoomType.NORMAL)
	if room_data.get("cleared", false):
		return   # revisite : salle déjà nettoyée & lootée
	match type:
		WorldGenerator.RoomType.BOSS:
			_spawn_boss()
		WorldGenerator.RoomType.NORMAL:
			for i in randi_range(3, 6): _spawn_enemy()
			for i in randi_range(1, 3): _spawn_crate()
			if randf() < 0.25: _spawn_chest()
		WorldGenerator.RoomType.CHALLENGE:
			# Arène : vagues renforcées, récompense garantie au nettoyage.
			for i in randi_range(7, 10): _spawn_enemy()
		WorldGenerator.RoomType.CURSED:
			# Salle maudite : ennemis ÉLITE, meilleure récompense au nettoyage.
			for i in randi_range(4, 6): _spawn_enemy(true)
		WorldGenerator.RoomType.TREASURE:
			for i in randi_range(1, 2): _spawn_chest()
			_spawn_relic_pedestal()          # relique gratuite (E)
		WorldGenerator.RoomType.DEVIL_DEAL:
			_spawn_devil_altar()             # pacte : PV max contre pouvoir (E)
		WorldGenerator.RoomType.SHOP:
			_spawn_merchant()
			_spawn_casino()

## Applique l'événement de la salle (variété). Les combats se greffent SUR le contenu existant ;
## les événements structurels (marchand, autel, bénédiction) n'apparaissent que s'il n'y en a
## pas déjà. Ne se déclenche jamais sur une salle déjà nettoyée (revisite).
func _apply_room_event() -> void:
	if room_data.get("cleared", false):
		return
	var ev: String = room_data.get("event", "")
	if ev == "":
		return
	match ev:
		"ambush", "dark":
			for i in randi_range(2, 3): _spawn_enemy()
		"horde":
			for i in 4: _spawn_enemy()
		"elite_pack":
			_spawn_enemy(true)
			for i in 2: _spawn_enemy()
		"cache":
			var s := GameData.ROOM_SIZE
			var rng := RandomNumberGenerator.new()
			rng.seed = hash("cache,%d,%d,%d" % [room_data.get("gx", 0), room_data.get("gy", 0), GameData.run_seed])
			_spawn_secret_wall(Vector2(rng.randf_range(340, s.x - 340), rng.randf_range(340, s.y - 340)), rng)
		"lore":
			_event_lore()
		"merchant":
			if not _has_merchant: _spawn_merchant()
		"blessing":
			if _pedestal.is_empty(): _spawn_relic_pedestal()
		"gilded":
			for i in 3: _spawn_crate()
		"bargain":
			if _altar.is_empty(): _spawn_devil_altar()
		"glass":
			_glass = true                     # or en plus ; +40 % de dégâts ennemis : cf. RoomFx
		"volatile":
			for c in get_children():
				if c.is_in_group("enemies"):
					c.affix = Enemy.Affix.EXPLOSIVE
	# Bannière de feedback (identité de l'événement), au centre-haut de la salle.
	var lbl := GameData.event_label(ev)
	# NEXT : l'encart d'effet du HUD porte déjà ce nom, le répéter au centre couvrirait le héros.
	if lbl != "" and not (GameData.next_active and GameData.rfx.active()):
		var s := GameData.ROOM_SIZE
		GameData.spawn_floating_text(self, Vector2(s.x * 0.5, s.y * 0.4), lbl, GameData.event_color(ev), 32)

## Événement « Murmure ancien » : découvre un fragment de lore du biome courant.
func _event_lore() -> void:
	var id := "world_%d" % GameData.current_world()
	if not GameData.has_lore(id):
		GameData.discover_lore(id)

func _spawn_enemy(is_elite: bool = false) -> void:
	var e := ENEMY_SCENE.instantiate()
	var s := GameData.ROOM_SIZE
	e.global_position = Vector2(randf_range(200, s.x - 200), randf_range(200, s.y - 200))
	# Pool varié selon le monde en cours (plus de types aux mondes profonds).
	var pool := [Enemy.Type.CHASER, Enemy.Type.WALKER, Enemy.Type.SHOOTER, Enemy.Type.SLIME]
	if GameData.current_world() >= 1:
		pool += [Enemy.Type.KAMIKAZE, Enemy.Type.SORCERER]
	if GameData.current_world() >= 2:
		pool += [Enemy.Type.NECROMANCER]
	e.enemy_type = pool[randi() % pool.size()]
	# Élite imposé (salle maudite) OU mini-boss aléatoire : chance montante avec la
	# profondeur / la boucle NG+, plafonnée. Pas d'élite au tout premier monde.
	var make_elite := is_elite
	if not make_elite and GameData.current_world() >= 1:
		var chance := 0.06 + 0.03 * GameData.current_world() + 0.04 * GameData.loop_count
		if GameData.has_ng_mod("elites"):
			chance += 0.15                      # modificateur NG+ « Invasion d'élites »
		if randf() < min(chance, 0.4):
			make_elite = true
	e.elite = make_elite
	# Affixe aléatoire (véloce/explosif/vampirique/blindé) sur un ennemi NON élite :
	# varie les combats et hausse la difficulté avec la profondeur.
	if not make_elite and GameData.current_world() >= 1:
		var afx_chance: float = min(0.05 + 0.03 * GameData.current_world() + 0.03 * GameData.loop_count, 0.3)
		if randf() < afx_chance:
			e.affix = 1 + randi() % 4
	e.target = player
	e.projectile_parent = _projectiles
	e.died.connect(func(p):
		GameData.stat_add("kills")
		GameData.register_kill()          # combo de kills
		GameData.meta_add("total_kills")  # compteur persistant (succès)
		# Passif PALADIN « Lumière » : soin à chaque élimination.
		if player and is_instance_valid(player) and player.player_class == GameData.PlayerClass.PALADIN:
			player.heal(4)
		if make_elite:
			GameData.stat_add("elites")
			GameData.meta_add("total_elite_kills")
		_drop_loot(p, false, make_elite))
	add_child(e)

var _boss: Node = null
func _spawn_boss() -> void:
	var b := BOSS_SCENE.instantiate()
	b.world_idx = GameData.current_world()
	# Monde nocturne : le boss est « Le Reflet » (le joueur corrompu), pas le boss du monde.
	if GameData.nightmare_mode:
		b.reflection = true
		b.reflection_class = GameData.selected_class
	b.target = player
	b.projectile_parent = _projectiles
	b.global_position = Vector2(GameData.ROOM_SIZE.x * 0.5, 320)
	b.active = false                 # dormant : le joueur doit le DÉFIER (E) pour lancer le combat
	b.died.connect(func(p):
		_drop_loot(p, true)
		GameData.register_boss_beaten(GameData.current_world(), GameData.boss_no_hit)  # succès boss
		if not NetManager.active:    # slow-mo cinématique à la chute du boss (solo ; time_scale global)
			GameData.do_hit_stop(0.25, 0.55))
	# Second souffle : chaque changement de phase laisse deux soins près du boss (combats plus longs).
	b.phase_reward.connect(func(p: Vector2):
		for k in [-1, 1]:
			_spawn_pickup(p + Vector2(110.0 * k, 90.0), "heal", 20))
	add_child(b)
	_boss = b

## Vrai si un boss est présent et pas encore réveillé (pour l'objectif / l'interaction).
func boss_dormant() -> bool:
	return _boss != null and is_instance_valid(_boss) and not _boss.active

## Boss réveillé (pour la barre de vie du HUD), sinon null.
func get_active_boss() -> Node:
	if _boss != null and is_instance_valid(_boss) and _boss.active:
		return _boss
	return null

## Réveille le boss (déclenche le combat). Renvoie true si un boss dormant a été activé.
func activate_boss() -> bool:
	if boss_dormant():
		_boss.active = true
		GameData.boss_no_hit = true      # réinitialise le suivi « sans dégât » pour ce combat
		if _boss.has_method("start_intro"):
			_boss.start_intro()          # cinématique d'éveil (boss invulnérable le temps de l'anim)
		return true
	return false

func _spawn_sprite(tex_path: String, pos: Vector2, scale: float) -> Sprite2D:
	var spr := Sprite2D.new()
	spr.texture = load(tex_path)
	spr.position = pos
	spr.scale = Vector2(scale, scale)
	add_child(spr)
	return spr

## Variante prenant une Texture2D directe (pour les icônes procédurales de GameData).
func _spawn_sprite_tex(tex: Texture2D, pos: Vector2, scale: float) -> Sprite2D:
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.position = pos
	spr.scale = Vector2(scale, scale)
	add_child(spr)
	return spr

func _spawn_crate() -> void:
	var s := GameData.ROOM_SIZE
	var pos := Vector2(randf_range(150, s.x - 150), randf_range(150, s.y - 150))
	# Vraie caisse dessinée, variante aléatoire (bois / cerclée de fer) pour varier les salles.
	var tex_path := "res://assets/textures/crate_iron.png" if randf() < 0.35 else "res://assets/textures/crate.png"
	var node := _spawn_sprite(tex_path, pos, 1.6)
	_crates.append({"pos": pos, "node": node})

## Sprite de coffre : le PNG contient 2 frames (fermé | ouvert) → on n'affiche que la
## frame fermée, et on passe à la frame ouverte à l'ouverture.
func _make_chest_sprite(pos: Vector2, rare: bool = false) -> Sprite2D:
	var spr := Sprite2D.new()
	# Coffre dessiné : bois (commun) ou couvercle doré (rare). 2 frames (fermé | ouvert).
	spr.texture = load("res://assets/textures/chest_gold.png" if rare else "res://assets/textures/chest.png")
	spr.hframes = 2
	spr.frame = 0                   # 0 = fermé, 1 = ouvert
	spr.position = pos
	spr.scale = Vector2(2.6, 2.6)
	add_child(spr)
	return spr

func _spawn_chest() -> void:
	var s := GameData.ROOM_SIZE
	var pos := Vector2(randf_range(250, s.x - 250), randf_range(250, s.y - 250))
	var rare := randf() < 0.25                   # coffre rare (doré) occasionnel
	var node := _make_chest_sprite(pos, rare)
	_chests.append({"pos": pos, "node": node, "opened": false, "rare": rare})

func _spawn_merchant() -> void:
	var pos := Vector2(GameData.ROOM_SIZE.x * 0.5, GameData.ROOM_SIZE.y * 0.5)
	# Étal dessiné (auvent/comptoir/lanterne/enseigne) DERRIÈRE le marchand détouré → décor
	# et identité propres, distincts du casino.
	var stall := _spawn_sprite("res://assets/textures/merchant_stall.png", pos + Vector2(0, 6), 2.0)
	stall.z_index = 0
	var m := _spawn_sprite("res://assets/textures/merchant.png", pos - Vector2(0, 30), 1.9)
	m.z_index = 1                                  # marchand au-dessus du comptoir
	_has_merchant = true
	_merchant_rect = Rect2(pos - Vector2(100, 120), Vector2(200, 220))
	# (PB5-B) on ne traverse plus le marchand : comptoir solide (interaction à 110 px du centre
	# toujours atteignable par devant ou derrière : bords du corps à -10 / +70 px).
	GameData.add_npc_blocker(self, pos + Vector2(0, 30), Vector2(200, 80))

## Bandit manchot (port SFML) : parier 10 or (E) pour un résultat aléatoire.
## Machine à sous MAUDITE dessinée (assets/textures/casino.png) — identité propre au lieu.
func _spawn_casino() -> void:
	var pos := Vector2(GameData.ROOM_SIZE.x * 0.28, GameData.ROOM_SIZE.y * 0.5)
	_spawn_sprite("res://assets/textures/casino.png", pos, 1.0)
	_has_casino = true
	_casino_rect = Rect2(pos - Vector2(60, 84), Vector2(120, 168))

## Piédestal (salle trésor) : une relique gratuite à prendre (E).
func _spawn_relic_pedestal() -> void:
	var pos := Vector2(GameData.ROOM_SIZE.x * 0.5, GameData.ROOM_SIZE.y * 0.42)
	var node := _spawn_sprite_tex(GameData.coin_texture(), pos, 2.2)
	node.modulate = Color(1.1, 0.95, 0.5)      # relique dorée rayonnante
	_pedestal = {"center": pos, "node": node, "used": false}
	# Parfois (monde 1+), la relique est verrouillée derrière une énigme « Simon ».
	if GameData.current_world() >= 1 and randf() < 0.6:
		_build_puzzle()

## Énigme « Simon » : 3 dalles colorées, une séquence à mémoriser puis reproduire.
## Verrouille la relique tant qu'elle n'est pas résolue. Longueur = 3 + monde (plafond 6).
func _build_puzzle() -> void:
	_pz_active = true
	_pedestal["locked"] = true
	_pedestal.node.modulate = Color(0.5, 0.5, 0.55)     # relique grisée (verrouillée)
	var s := GameData.ROOM_SIZE
	var cols := [Color(0.9, 0.25, 0.25), Color(0.3, 0.85, 0.35), Color(0.35, 0.55, 0.95)]
	var pad_sz := Vector2(150, 150)
	for i in 3:
		var c := Vector2(s.x * (0.32 + 0.18 * i), s.y * 0.66)
		var rc := ColorRect.new()
		rc.color = cols[i].darkened(0.55)
		rc.size = pad_sz
		rc.position = c - pad_sz * 0.5
		rc.z_index = -6
		add_child(rc)
		_pz_pads.append({"rect": Rect2(c - pad_sz * 0.5, pad_sz), "node": rc, "base": cols[i]})
	var length: int = mini(3 + GameData.current_world(), 6)
	for k in length:
		_pz_seq.append(randi() % 3)
	_pz_show = true; _pz_show_i = 0; _pz_t = 0.0
	GameData.spawn_floating_text(self, Vector2(s.x * 0.5, s.y * 0.5), GameData.L("puzzle_hint"), Color(0.9, 0.9, 0.7))

func _flash_pad(i: int, lit: bool) -> void:
	if i < 0 or i >= _pz_pads.size():
		return
	var p = _pz_pads[i]
	p.node.color = p.base if lit else p.base.darkened(0.55)

## Boucle de l'énigme (appelée chaque frame tant qu'elle est active et non résolue).
func _process_puzzle(delta: float) -> void:
	_pz_t += delta
	if _pz_show:
		# Démonstration : allume chaque dalle de la séquence à tour de rôle.
		var step := int(_pz_t / 0.55)
		for i in 3: _flash_pad(i, false)
		if step >= _pz_seq.size():
			if _pz_t > _pz_seq.size() * 0.55 + 0.4:      # petite pause puis phase saisie
				_pz_show = false; _pz_t = 0.0; _pz_last_pad = -1; _pz_input.clear()
		elif fmod(_pz_t, 0.55) < 0.38:
			_flash_pad(_pz_seq[step], true)
		return
	# Phase saisie : détecte l'ENTRÉE du joueur sur une dalle (front montant).
	var cur := -1
	for i in _pz_pads.size():
		if _pz_pads[i].rect.has_point(player.global_position):
			cur = i
			break
	if cur != -1 and cur != _pz_last_pad:
		_flash_pad(cur, true)
		_pz_input.append(cur)
		var idx := _pz_input.size() - 1
		if _pz_input[idx] != _pz_seq[idx]:               # erreur -> on rejoue la séquence
			GameData.play_sfx("hit", -2.0)
			_pz_input.clear()
			_pz_show = true; _pz_t = 0.0
		elif _pz_input.size() == _pz_seq.size():         # résolu !
			_pz_solved = true; _pz_active = false
			_pedestal["locked"] = false
			_pedestal.node.modulate = Color(1.1, 0.95, 0.5)   # relique réactivée
			for p in _pz_pads: _flash_pad(_pz_pads.find(p), true)
			GameData.play_sfx("collect")
			GameData.spawn_floating_text(self, _pedestal.center, GameData.L("puzzle_solved"), Color(0.5, 1.0, 0.6))
	elif cur == -1:
		for i in 3:
			if i != _pz_last_pad: _flash_pad(i, false)
	_pz_last_pad = cur

## Autel démoniaque (salle Pacte) : sacrifier des PV max contre du pouvoir (E).
func _spawn_devil_altar() -> void:
	var pos := Vector2(GameData.ROOM_SIZE.x * 0.5, GameData.ROOM_SIZE.y * 0.5)
	var node := ColorRect.new()
	node.color = Color(0.5, 0.1, 0.13)
	node.size = Vector2(120, 120)
	node.position = pos - Vector2(60, 60)
	add_child(node)
	var horns := ColorRect.new()
	horns.color = Color(0.8, 0.2, 0.2)
	horns.size = Vector2(120, 18)
	horns.position = pos - Vector2(60, 60)
	add_child(horns)
	_altar = {"center": pos, "node": node, "used": false}

## Récompense au nettoyage d'une arène (Challenge/Maudite).
func _spawn_reward_chest(n: int) -> void:
	var s := GameData.ROOM_SIZE
	for i in n:
		var pos := Vector2(s.x * 0.5 + (i - (n - 1) * 0.5) * 200.0, s.y * 0.5)
		var node := _make_chest_sprite(pos)
		_chests.append({"pos": pos, "node": node, "opened": false})

func _spawn_pickup(pos: Vector2, kind: String, value: int) -> void:
	var node := Sprite2D.new()
	var scale := 0.85
	match kind:
		"heal":
			node.texture = load("res://assets/textures/heart.png"); scale = 1.4
		"key":
			node.texture = GameData.key_texture(); scale = 1.2
		"bomb":
			node.texture = GameData.coin_texture(); node.modulate = Color(0.28, 0.28, 0.34); scale = 0.85
		_:
			node.texture = GameData.coin_texture()      # or (pièce dorée nette)
	node.position = pos
	node.scale = Vector2(scale, scale)
	add_child(node)
	_pickups.append({"node": node, "kind": kind, "value": value})

func _drop_loot(pos: Vector2, is_boss: bool, is_elite: bool = false) -> void:
	if is_boss:
		for i in 8:
			_spawn_pickup(pos + Vector2(randf_range(-120, 120), randf_range(-120, 120)), "gold", randi_range(5, 15))
		_spawn_pickup(pos, "heal", 30)
	elif is_elite:
		# Élite : butin garanti et généreux (petit trésor ambulant).
		for i in randi_range(2, 4):
			_spawn_pickup(pos + Vector2(randf_range(-60, 60), randf_range(-60, 60)), "gold", randi_range(4, 10))
		var r := randf()
		if r < 0.35:
			_spawn_pickup(pos + Vector2(20, 0), "heal", 20)
		elif r < 0.6:
			_spawn_pickup(pos + Vector2(20, 0), "bomb", 1)
	else:
		var r := randf()
		if r < 0.4:
			_spawn_pickup(pos, "gold", randi_range(1, 5))
		elif r < 0.5:
			_spawn_pickup(pos, "heal", 10)
		elif r < 0.58:
			_spawn_pickup(pos, "bomb", 1)
	# Événement « Fil du rasoir » : risque accru récompensé par de l'or supplémentaire.
	if _glass and not is_boss:
		_spawn_pickup(pos + Vector2(randf_range(-30, 30), randf_range(-30, 30)), "gold", randi_range(4, 9))

func _check_cleared() -> void:
	if not _cleared and _count_enemies() == 0:
		_cleared = true
		GameData.rfx.end()            # salle nettoyée : l'effet (bonus ou malus) se dissipe
		room_data["cleared"] = true
		_open_gates()
		# Récompense d'arène au nettoyage.
		var type: int = room_data.get("type", -1)
		# Jingle de salle nettoyée (salles de combat ; le boss garde sa propre fanfare).
		if type == WorldGenerator.RoomType.NORMAL or type == WorldGenerator.RoomType.CHALLENGE or type == WorldGenerator.RoomType.CURSED:
			GameData.play_sfx("room_clear", -6.0)
		if type == WorldGenerator.RoomType.CHALLENGE:
			_spawn_reward_chest(1)
		elif type == WorldGenerator.RoomType.CURSED:
			_spawn_reward_chest(2)
		elif type == WorldGenerator.RoomType.BOSS:
			room_data["portal"] = true    # ÉTAT de progression : le portail reste ouvert (PB3)
			_spawn_exit_portal()          # boss vaincu : portail vers le monde suivant (E)
		room_cleared.emit()

func _count_enemies() -> int:
	var n := 0
	for c in get_children():
		if c.is_in_group("enemies"):
			n += 1
	return n

func _physics_process(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	if _pz_active and not _pz_solved:
		_process_puzzle(_delta)
	_apply_melee()
	_check_projectile_hits()
	_collect_pickups()
	_check_spikes(_delta)
	_check_new_hazards(_delta)
	_handle_bombs(_delta)
	if not _cleared:
		_check_cleared()      # polling : compte aussi invocations & slimes divisés
	if _cleared:
		_check_doors()

func _handle_bombs(delta: float) -> void:
	if Input.is_action_just_pressed("bomb") and player.has_method("try_use_bomb") and player.try_use_bomb():
		_place_bomb(player.global_position)
	for i in range(_bombs_active.size() - 1, -1, -1):
		var b = _bombs_active[i]
		b.fuse -= delta
		b.node.set_fuse(b.fuse)                   # (PB4) mèche / alerte / cercle de danger dessinés par BombFx
		if b.fuse <= 0.0:
			_explode(b.pos, BOMB_RADIUS)
			b.node.queue_free()
			_bombs_active.remove_at(i)

func _place_bomb(pos: Vector2) -> void:
	# (PB4) Bombe animée (pose + rebond, mèche, alerte au rayon EXACT des dégâts) — visuel seul.
	var node: Node2D = BOMB_FX.make_bomb(self, pos, BOMB_FUSE, BOMB_RADIUS)
	_bombs_active.append({"node": node, "pos": pos, "fuse": BOMB_FUSE})

func _explode(pos: Vector2, radius: float) -> void:
	BOMB_FX.explode(self, pos, radius, "bomb")   # (PB4) même frame que les dégâts ci-dessous
	GameData.play_sfx("sfx_explosion", -2.0)
	if player and is_instance_valid(player):
		player.shake(14.0)             # grosse secousse à l'explosion (réglage gameplay)
	GameData.rumble(0.6, 0.9, 0.35)    # vibration forte à l'explosion
	for c in get_children():
		if c.is_in_group("enemies") and c.global_position.distance_to(pos) < radius:
			c.take_damage(70, (c.global_position - pos).normalized() * 400.0)
	for i in range(_crates.size() - 1, -1, -1):
		if _crates[i].pos.distance_to(pos) < radius:
			_crates[i].node.queue_free()
			if randf() < 0.5:
				_spawn_pickup(_crates[i].pos, "gold", randi_range(1, 4))
			_crates.remove_at(i)
	for sw in _secret_walls:
		if not sw.broken and sw.center.distance_to(pos) < radius:
			sw.broken = true
			sw.body.queue_free()
			var node := _make_chest_sprite(sw.center)
			_chests.append({"pos": sw.center, "node": node, "opened": false})
	# Risque : la bombe blesse aussi le poseur s'il reste trop près.
	if player.global_position.distance_to(pos) < radius * 0.5 and not player.is_invincible():
		player.take_damage(20, (player.global_position - pos).normalized() * 300.0, player.HIT_ZONE, player.global_position.distance_to(pos))

func _check_spikes(delta: float) -> void:
	if _spike_cd > 0.0:
		_spike_cd -= delta
		return
	if _spikes.is_empty() or player.is_invincible():
		return
	for sp in _spikes:
		if sp.has_point(player.global_position):
			player.take_damage(10, Vector2.ZERO)
			_spike_cd = 0.7          # cadence des pics
			break

## Poison + tourelles + pics rétractables + sol qui s'effondre.
func _check_new_hazards(delta: float) -> void:
	var pp_pos := player.global_position
	var invincible: bool = player.is_invincible()
	# Poison (DoT ; l'invincibilité limite à ~1 tick/s).
	if not invincible:
		for pp in _poison:
			if pp_pos.distance_to(pp.center) < pp.radius:
				player.take_damage(6, Vector2.ZERO)
				break
	# Tourelles.
	for t in _turrets:
		t.cd -= delta
		if t.cd <= 0.0:
			t.cd = 2.6
			if pp_pos.distance_to(t.pos) < 850.0:
				var proj := PROJECTILE_SCENE.instantiate()
				proj.setup(t.pos, (pp_pos - t.pos).normalized(), 240.0, 8, false)
				_projectiles.add_child(proj)
	# Pics rétractables (1 s ON / 1 s OFF, télégraphié).
	if not _moving_spikes.is_empty():
		_ms_t += delta
		var active: bool = int(_ms_t) % 2 == 0
		for ms in _moving_spikes:
			ms.node.color = Color(0.75, 0.2, 0.2) if active else Color(0.3, 0.28, 0.25)
		if active and not invincible:
			for ms in _moving_spikes:
				if ms.rect.has_point(pp_pos):
					player.take_damage(12, Vector2.ZERO)
					break
	# Sol qui s'effondre.
	for ct in _collapse:
		match ct.state:
			"idle":
				if ct.rect.has_point(pp_pos):
					ct.state = "warn"; ct.timer = 0.6
					ct.node.color = Color(0.55, 0.4, 0.2)
			"warn":
				ct.timer -= delta
				ct.node.modulate = Color(1, 0.5, 0.5) if int(ct.timer * 12) % 2 == 0 else Color.WHITE
				if ct.timer <= 0.0:
					ct.state = "gone"
					ct.node.color = Color(0.04, 0.04, 0.05)   # trou
					ct.node.modulate = Color.WHITE
					if ct.rect.has_point(pp_pos) and not invincible:
						player.take_damage(15, Vector2.ZERO)

func _apply_melee() -> void:
	if not player.is_attacking:
		return
	# Coup résolu UNE fois dans Player.attack() (source unique solo/coop) : passifs de classe
	# (Frappe de l'ombre, Rage), reliques et présages déjà intégrés -> on lit le résultat.
	var crit: bool = player.swing_crit
	var mdmg: int = player.swing_dmg
	for c in get_children():
		if c.is_in_group("enemies"):
			var dir: Vector2 = (c.global_position - player.global_position).normalized()
			if c.try_melee_hit(player.melee_rect, mdmg, player.attack_id, dir * 300.0, crit):
				GameData.do_hit_stop()   # bref arrêt sur image à l'impact (réglage gameplay)
	# Les caisses se brisent au corps-à-corps et lâchent parfois du butin.
	for i in range(_crates.size() - 1, -1, -1):
		var cr = _crates[i]
		if player.melee_rect.has_point(cr.pos) or player.global_position.distance_to(cr.pos) < 60.0:
			cr.node.queue_free()
			_crates.remove_at(i)
			if randf() < 0.6:
				_spawn_pickup(cr.pos, "heal" if randf() < 0.3 else "gold", randi_range(1, 4))

func _collect_pickups() -> void:
	var magnet := GameData.is_unlocked("magnet")
	var reach := 130.0 if magnet else 48.0
	var dt := get_physics_process_delta_time()
	for i in range(_pickups.size() - 1, -1, -1):
		var pk = _pickups[i]
		var d: float = player.global_position.distance_to(pk.node.position)
		# Aimant à or : au-delà du rayon de ramassage, les pickups proches GLISSENT vers le
		# joueur (au lieu d'un simple ramassage à distance) — feedback bien plus gratifiant.
		if magnet and d > reach and d < 280.0:
			pk.node.position = pk.node.position.move_toward(player.global_position, 340.0 * dt)
		if d < reach:
			match pk.kind:
				"gold":
					player.add_gold(pk.value); GameData.stat_add("gold", pk.value)
					GameData.spawn_floating_text(self, pk.node.position, "+%d" % pk.value, Color(1.0, 0.85, 0.25))
				"heal":
					player.heal(pk.value)
					GameData.spawn_floating_text(self, pk.node.position, "+%d" % pk.value, Color(0.5, 1.0, 0.5))
				"key":
					player.add_keys(pk.value)
				"bomb":
					player.bombs += pk.value
			GameData.play_sfx("collect")
			pk.node.queue_free()
			_pickups.remove_at(i)

## Interaction (E) : ouvre un coffre proche ou signale le marchand. Renvoie le type.
func interact(pos: Vector2) -> Dictionary:
	for ch in _chests:
		if not ch.opened and pos.distance_to(ch.pos) < 90.0:
			ch.opened = true
			ch.node.frame = 1          # affiche le sprite « coffre ouvert »
			return {"type": "chest", "pos": ch.pos, "rare": ch.get("rare", false)}
	if not _pedestal.is_empty() and not _pedestal.used and not _pedestal.get("locked", false) \
			and pos.distance_to(_pedestal.center) < 95.0:
		_pedestal.used = true
		_pedestal.node.visible = false
		return {"type": "relic"}
	if not _altar.is_empty() and not _altar.used and pos.distance_to(_altar.center) < 105.0:
		_altar.used = true
		_altar.node.modulate = Color(0.3, 0.3, 0.3)
		return {"type": "devil"}
	if _has_merchant and pos.distance_to(_merchant_rect.position + _merchant_rect.size * 0.5) < 110.0:
		return {"type": "merchant"}
	if _has_casino and pos.distance_to(_casino_rect.position + _casino_rect.size * 0.5) < 110.0:
		return {"type": "casino"}
	if _has_portal and pos.distance_to(_portal_center) < 130.0:
		return {"type": "portal"}
	if boss_dormant() and pos.distance_to(_boss.global_position) < 200.0:
		return {"type": "boss_start"}
	return {}

## Portail de sortie (apparaît après la défaite du boss) : E pour descendre au monde suivant.
func _spawn_exit_portal() -> void:
	var s := GameData.ROOM_SIZE
	_portal_center = Vector2(s.x * 0.5, s.y * 0.5)
	# Halo lumineux vert pulsant.
	var glow := Sprite2D.new()
	glow.texture = GameData.light_texture()
	glow.position = _portal_center
	glow.scale = Vector2(4.0, 4.0)
	glow.modulate = Color(0.4, 1.0, 0.55, 0.7)
	glow.z_index = -1
	glow.name = "ExitPortalGlow"
	add_child(glow)
	# Disque intérieur.
	var core := Sprite2D.new()
	core.texture = GameData.light_texture()
	core.position = _portal_center
	core.scale = Vector2(2.0, 2.0)
	core.modulate = Color(0.7, 1.0, 0.8, 0.9)
	add_child(core)
	_has_portal = true
	# Pulsation.
	var tw := glow.create_tween().set_loops()
	tw.tween_property(glow, "scale", Vector2(4.6, 4.6), 0.9)
	tw.tween_property(glow, "scale", Vector2(4.0, 4.0), 0.9)

func _check_projectile_hits() -> void:
	for proj in _projectiles.get_children():
		if not proj.has_method("on_hit"):
			continue
		if proj.from_player:
			for c in get_children():
				if c.is_in_group("enemies") and c.get_bounds().has_point(proj.global_position):
					if not proj.can_hit(c):
						continue
					c.take_damage(proj.damage, proj.direction * 200.0, proj.crit)
					proj.on_hit()
					break
		else:
			# Rayon serré (joueur ~18 + projectile ~12) : avant, 40 px touchait le
			# joueur alors que le tir ne le chevauchait pas visuellement.
			if player.global_position.distance_to(proj.global_position) < 30.0:
				player.take_damage(proj.damage, proj.direction * 250.0)
				proj.on_hit()

func _check_doors() -> void:
	# Front montant : le joueur doit d'abord être HORS de toute porte (armement),
	# puis ENTRER dans une zone pour déclencher UNE transition. Évite les boucles
	# (re-déclenchement au spawn, oscillation entre deux salles).
	var in_door := ""
	for dir in _door_rects.keys():
		if _door_rects[dir].has_point(player.global_position):
			in_door = dir
			break
	if in_door == "":
		_door_armed = true
	elif _door_armed:
		_door_armed = false
		door_entered.emit(in_door)
