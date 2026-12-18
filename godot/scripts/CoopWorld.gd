extends Node2D
## Monde coop (Phases 1-3, LAN, hôte-autoritaire).
## Salles séparées (une par joueur, juxtaposées) ; joueurs/ennemis/projectiles
## synchronisés ; mécanique coop Triforce : le LEVIER de ta salle ouvre la PORTE
## du voisin ; chacun doit atteindre sa zone d'arrivée. Clés partagées (compteur).

const PLAYER_SCENE := preload("res://scenes/Player.tscn")
const ENEMY_SCENE := preload("res://scenes/enemies/Enemy.tscn")
const PROJECTILE_SCENE := preload("res://scenes/Projectile.tscn")
const WALL := 40.0

var _gen := WorldGenerator.new()
var _world_idx := 0
var _room_names: Array = []     # nom de la salle de chaque joueur (généré, déterministe)
var _room_name_label: Label

@onready var _players: Node2D = $Players
@onready var _enemies: Node2D = $Enemies

# --- État coop partagé (autoritaire hôte, synchronisé) ---
var _n := 1
var _levers: Array = []   # par salle : {center:Vector2, visual:ColorRect, pulled:bool}
var _gates: Array = []    # par salle : {shape:CollisionShape2D, visual:ColorRect, open:bool}
var _goals: Array = []    # par salle : Rect2 (zone d'arrivée)
var _keys: Array = []     # par salle : {node:Sprite2D, collected:bool}
var _team_keys := 0
var _merchant: Node2D          # un marchand par salle, à côté du coffre (CoopMerchant)
var _chests: Node2D            # un coffre par salle, derrière les deux herses (CoopChests)
var _won := false
var _boss_started := false
var _ending := false
var _revive: Dictionary = {}   # nom du joueur à terre -> progression de réanimation (s)
var _enemy_uid := 0            # compteur pour nommer les ennemis invoqués/divisés
var _peer_room: Dictionary = {}   # id du peer -> index de salle (stable, pour l'anti-softlock)
var _amb: CanvasModulate
var _glow_env: WorldEnvironment
var _key_label: Label
var _hud: Control                     # (PB8) HUD dessiné commun (PV, ressources, actions, boss, équipiers)
const GAME_HUD := preload("res://scripts/ui/GameHud.gd")
const PZ := preload("res://scripts/coop/PuzzleProps.gd")   # (PB7) levier / herse / sceau dessinés
var _seals: Array = []            # par salle : PZ.Seal (zone d'arrivée, s'illumine si occupée)
var _obj_label: Label             # objectif DYNAMIQUE (quoi faire maintenant, et pour qui)
var _win_label: Label

signal session_ended   # fin de partie coop (victoire) -> Main revient au menu

func _ready() -> void:
	add_to_group("coop_world")
	preload("res://scripts/coop/CoopLoading.gd").attach(self)   # rien n'est montré tant que le monde n'est pas prêt
	NetManager.peer_dropped.connect(_on_peer_dropped)
	_generate_world()
	_chests = preload("res://scripts/coop/CoopChests.gd").attach(self)
	_merchant = preload("res://scripts/coop/CoopMerchant.gd").attach(self)
	_merchant.without = ["bombs", "blink"]     # le Clignotement traverserait les herses
	_merchant.said.connect(func(t): if _hud: _hud.alert(t, Color(1.0, 0.82, 0.35)))
	_chests.looted.connect(func(t): if _hud: _hud.alert(t, Color(1.0, 0.82, 0.35)))
	_build_arena()
	_build_hud()
	GameData.play_music(GameData.biome_music(GameData.current_world()), "res://assets/sounds/music_world.ogg")
	# Fonctions de spawn : les DONNÉES (type/position/id) sont répliquées, donc les
	# clients recréent les bons ennemis avec le bon nom (autorité) et la bonne apparence.
	$MultiplayerSpawner.spawn_function = _make_player
	$EnemySpawner.spawn_function = _make_enemy
	$ProjectileSpawner.spawn_function = _make_projectile
	$BossSpawner.spawn_function = _make_boss
	if multiplayer.is_server():
		# Attend que chaque client ait initialisé SES MultiplayerSpawner avant de faire apparaître
		# joueurs/ennemis (sinon la réplication des spawns est manquée).
		await _wait_clients_ready()    # poignée de main : chaque client a SA scène prête (plus de délai fixe)
		_spawn_players()
		_spawn_enemies()
	else:
		_announce_ready()

## Une salle par joueur, juxtaposées horizontalement (déterministe sur tous les peers).
func _build_arena() -> void:
	_n = maxi(1, NetManager.peers.size())
	_levers.resize(_n); _gates.resize(_n); _goals.resize(_n); _keys.resize(_n); _seals.resize(_n)
	for i in _n:
		_build_room(i)
	_build_plain_room(_n)              # salle de boss commune (après les salles des joueurs)
	_label_pairs()
	_amb = CanvasModulate.new()
	_amb.color = Color(0.7, 0.7, 0.8) if GameData.dark_lighting else Color.WHITE
	add_child(_amb)
	if GameData.world_fx():
		_glow_env = GameData.build_glow_env()
		add_child(_glow_env)
		if get_viewport(): get_viewport().use_hdr_2d = true
	elif get_viewport():
		get_viewport().use_hdr_2d = false   # réinitialise l'état viewport laissé par une autre scène

## Ré-applique en direct Éclairage + Shaders (hot-swap depuis les Réglages en pause).
func apply_video_settings() -> void:
	if _amb:
		_amb.color = Color(0.7, 0.7, 0.8) if GameData.dark_lighting else Color.WHITE
	if GameData.world_fx() and _glow_env == null:
		_glow_env = GameData.build_glow_env()
		add_child(_glow_env)
		if get_viewport(): get_viewport().use_hdr_2d = true
	elif not GameData.world_fx() and _glow_env != null:
		_glow_env.queue_free()
		_glow_env = null
		if get_viewport(): get_viewport().use_hdr_2d = false   # sinon la scène reste écrasée en noir

## Génère le monde (déterministe via la graine de session) : chaque poste obtient les
## MÊMES salles, donc les mêmes noms/contenu. Le boss suit le monde courant.
func _generate_world() -> void:
	_world_idx = GameData.current_world()
	GameData.release_world_art(_world_idx)
	var seed: int = NetManager.session_seed if NetManager.session_seed != 0 else (_world_idx + 1) * 7919
	var world := _gen.generate_world(_world_idx, int(GameData.difficulty), seed)
	_room_names.clear()
	for r in world:
		if r.type != WorldGenerator.RoomType.START:
			_room_names.append(r.name)
	while _room_names.size() < maxi(1, NetManager.peers.size()):
		_room_names.append(GameData.L("room_depths"))

## Pool d'ennemis élargi selon la profondeur du monde (ennemis à distance débloqués
## par la synchro des projectiles, item 3).
func _coop_pool() -> Array:
	var pool := [Enemy.Type.CHASER, Enemy.Type.WALKER, Enemy.Type.SHOOTER, Enemy.Type.SLIME]
	if _world_idx >= 1:
		pool += [Enemy.Type.KAMIKAZE, Enemy.Type.SORCERER]
	if _world_idx >= 2:
		pool += [Enemy.Type.NECROMANCER]
	return pool

func _build_room(i: int) -> void:
	_build_room_shell(i)
	_build_coop_props(i, GameData.room_origin(i), GameData.ROOM_SIZE)

## Salle nue (sol + murs), sans props coop : utilisée pour la salle de boss commune.
func _build_plain_room(i: int) -> void:
	_build_room_shell(i)

func _build_room_shell(i: int) -> void:
	var s := GameData.ROOM_SIZE
	var o := GameData.room_origin(i)
	_add_tiled(GameData.floor_tile(i % 6), o, s, -10)
	var wall := GameData.wall_tile()
	_add_tiled(wall, o, Vector2(s.x, WALL), -9)
	_add_tiled(wall, o + Vector2(0, s.y - WALL), Vector2(s.x, WALL), -9)
	_add_tiled(wall, o, Vector2(WALL, s.y), -9)
	_add_tiled(wall, o + Vector2(s.x - WALL, 0), Vector2(WALL, s.y), -9)
	_wall(o, Vector2(s.x, WALL))
	_wall(o + Vector2(0, s.y - WALL), Vector2(s.x, WALL))
	_wall(o, Vector2(WALL, s.y))
	_wall(o + Vector2(s.x - WALL, 0), Vector2(WALL, s.y))

## #12 Couloir à 2 CHAMBRES : le joueur traverse 2 portes internes pour atteindre
## l'arrivée. Chaque porte s'ouvre via l'interrupteur CORRESPONDANT du voisin (i+1) —
## d'où une coordination cross-salle en plusieurs étapes.
##   Chambre 1 (spawn, x≈0.30) : levier 0 (x0.15) ─gate0(x0.36)→ Chambre 2 : levier 1 (x0.50)
##   ─gate1(x0.64)→ Chambre 3 : clé + zone d'arrivée (x0.82).
func _build_coop_props(i: int, o: Vector2, s: Vector2) -> void:
	_levers[i] = [
		_make_lever(o + Vector2(s.x * 0.15, s.y * 0.5), i, 0),
		_make_lever(o + Vector2(s.x * 0.50, s.y * 0.5), i, 1),
	]
	_gates[i] = [
		_make_gate(o, s, s.x * 0.36, i, 0),
		_make_gate(o, s, s.x * 0.64, i, 1),
	]
	# Zone d'arrivée (chambre 3, derrière les 2 portes).
	var goal := Rect2(o + Vector2(s.x * 0.82, s.y * 0.5 - 120), Vector2(190, 240))
	var seal := PZ.Seal.new()
	seal.position = goal.position
	seal.size = goal.size
	add_child(seal)
	_seals[i] = seal
	_goals[i] = goal

	# Clé partagée (chambre 3).
	var ks := Sprite2D.new()
	ks.texture = GameData.key_texture()
	ks.position = o + Vector2(s.x * 0.74, s.y * 0.30)
	ks.scale = Vector2(1.8, 1.8)
	add_child(ks)
	var kt := ks.create_tween().set_loops()          # flotte doucement (repère visuel)
	kt.tween_property(ks, "position:y", ks.position.y - 8.0, 0.8).set_trans(Tween.TRANS_SINE)
	kt.tween_property(ks, "position:y", ks.position.y, 0.8).set_trans(Tween.TRANS_SINE)
	_keys[i] = {"node": ks, "collected": false}

	# Coffre partagé (chambre 3) : posé par chaque poste au même endroit, l'hôte valide l'ouverture.
	_chests.add(o + Vector2(s.x * 0.74, s.y * 0.72), posmod(NetManager.session_seed + i * 7, 4) == 0)
	# Marchand (chambre 3), au fond : ni sur le chemin de la clé, ni dans la zone d'arrivée.
	_merchant.add(o + Vector2(s.x * 0.88, s.y * 0.20))

## Levier de la salle `room` (k-ième) : sa couleur/rune est celle de la herse qu'il ouvre ailleurs.
func _make_lever(center: Vector2, room: int, k: int) -> Dictionary:
	var lv := PZ.Lever.new()
	lv.position = center
	lv.color = PZ.pair_color(room, k)
	lv.shape = room * 2 + k
	add_child(lv)
	return {"center": center, "visual": lv, "pulled": false}

## Herse (i, k) : porte la couleur/rune du levier qui l'ouvre (salle _dep_room(i, k), levier k).
func _make_gate(o: Vector2, s: Vector2, dx: float, i: int, k: int) -> Dictionary:
	var gx := o.x + dx
	var body := StaticBody2D.new()
	body.collision_layer = 2
	body.position = Vector2(gx, o.y + s.y * 0.5)
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(30, s.y - 2 * WALL)
	col.shape = shape
	body.add_child(col)
	add_child(body)
	var dep := _dep_room(i, k)
	var gv := PZ.Portcullis.new()
	gv.size = Vector2(30, s.y - 2 * WALL)
	gv.position = Vector2(gx - 15, o.y + WALL)
	gv.color = PZ.pair_color(dep, k)
	gv.shape = dep * 2 + k
	add_child(gv)
	return {"shape": col, "visual": gv, "open": false}

## Nom du joueur de la salle i (même ordre que l'apparition des joueurs : NetManager.peers).
func _room_player_name(i: int) -> String:
	var j := 0
	for id in NetManager.peers:
		if j == i:
			if multiplayer.has_multiplayer_peer() and id == multiplayer.get_unique_id():
				return GameData.L("coop_you")
			return str((NetManager.peers[id] as Dictionary).get("name", "J%d" % (i + 1)))
		j += 1
	return GameData.L("coop_you") if _n == 1 else "J%d" % (i + 1)

## Étiquettes « → Nom » (levier : à qui il ouvre) et « ← Nom » (herse : qui doit tirer).
func _label_pairs() -> void:
	if _n <= 1:
		return                 # seul : la couleur/rune suffit (« → toi » partout serait du bruit)
	for i in _n:
		for k in _gates[i].size():
			var dep := _dep_room(i, k)
			_gates[i][k].visual.label = "← " + _room_player_name(dep)
			if dep < _levers.size() and k < _levers[dep].size():
				_levers[dep][k].visual.label = "→ " + _room_player_name(i)

func _add_tiled(tex: Texture2D, pos: Vector2, size: Vector2, z: int) -> void:
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = false
	spr.position = pos
	spr.z_index = z
	spr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	spr.region_enabled = true
	spr.region_rect = Rect2(Vector2.ZERO, size)
	add_child(spr)

func _wall(pos: Vector2, size: Vector2) -> void:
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

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5           # couche HUD (comme World/SharedWorld) : au-dessus du rendu 3D NEXT, zone sûre mobile
	add_child(layer)
	_hud = GAME_HUD.new()
	layer.add_child(_hud)
	var col := GameData.hud_column(layer)    # lignes empilées (aucun chevauchement)
	_hud.column = col               # (sa hauteur suit la mise en page OG / NEXT)
	col.position.y = 12.0 + _hud.panel_height()
	var lbl := Label.new()
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	_obj_label = lbl
	col.add_child(lbl)
	_room_name_label = Label.new()
	_room_name_label.add_theme_font_size_override("font_size", 24)
	_room_name_label.add_theme_color_override("font_color", Color(0.92, 0.86, 0.7))
	col.add_child(_room_name_label)
	_key_label = Label.new()
	_key_label.add_theme_font_size_override("font_size", 22)
	col.add_child(_key_label)
	_update_key_label()
	_win_label = Label.new()
	_win_label.anchor_left = 0.2; _win_label.anchor_right = 0.8
	_win_label.anchor_top = 0.4; _win_label.anchor_bottom = 0.55
	_win_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_win_label.add_theme_font_size_override("font_size", 60)
	_win_label.add_theme_color_override("font_color", Color(0.4, 1, 0.5))
	_win_label.text = GameData.L("coop_victory")
	_win_label.visible = false
	layer.add_child(_win_label)

func _update_key_label() -> void:
	if _key_label:
		_key_label.text = GameData.L("coop_team_keys") + str(_team_keys)

## Chaque joueur apparaît au centre de SA salle.
func _spawn_players() -> void:
	var i := 0
	var s := GameData.ROOM_SIZE
	for id in NetManager.peers:
		_peer_room[id] = i                # carte stable id->salle (survit à l'effacement du peer)
		var o := GameData.room_origin(i)
		$MultiplayerSpawner.spawn({"id": id, "x": o.x + s.x * 0.3, "y": s.y * 0.5})
		i += 1

## Déconnexion en cours de partie (hôte-autoritaire) : anti-softlock.
func _on_peer_dropped(id: int) -> void:
	if not multiplayer.is_server():
		return
	var r: int = _peer_room.get(id, -1)
	# Tire TOUS ses leviers -> ouvre les portes des voisins (sinon la Triforce reste bloquée).
	if r >= 0 and r < _n:
		for k in _levers[r].size():
			if not _levers[r][k].pulled:
				net_set_lever.rpc(r, k)
		_recompute_gates()
	_revive.erase(str(id))                # annule une réanimation en cours le concernant
	var node := _players.get_node_or_null(str(id))
	if node:
		node.queue_free()                 # retire son perso figé (répliqué aux clients)

func _make_player(data: Dictionary) -> Node:
	var p := PLAYER_SCENE.instantiate()
	p.name = str(data.id)                                  # nom = id du peer -> autorité
	p.position = Vector2(data.x, data.y)
	return p

## Ennemis répartis dans CHAQUE salle (une salle par joueur).
func _spawn_enemies() -> void:
	var s := GameData.ROOM_SIZE
	var pool := _coop_pool()
	var per_room := 5 + _world_idx        # mondes profonds = plus d'ennemis
	var eid := 0
	var elite_chance: float = 0.06 + 0.03 * _world_idx + 0.04 * GameData.loop_count
	if GameData.has_ng_mod("elites"):
		elite_chance += 0.15
	elite_chance = min(elite_chance, 0.4)
	for i in NetManager.peers.size():
		var ox: float = GameData.room_origin(i).x
		for k in per_room:
			$EnemySpawner.spawn({
				"t": pool[randi() % pool.size()], "id": eid,
				"x": ox + randf_range(250, s.x - 250), "y": randf_range(250, s.y - 250),
				"el": _world_idx >= 1 and randf() < elite_chance, "hp": GameData.coop_enemy_hp(1),
			})
			eid += 1

func _make_enemy(data: Dictionary) -> Node:
	var e := ENEMY_SCENE.instantiate()
	e.enemy_type = data.t
	e.elite = data.get("el", false)
	e.hp_scale = data.get("hp", 1.0)
	e.name = "e%d" % data.id
	e.position = Vector2(data.x, data.y)
	if data.has("h"):                            # salle propriétaire héritée (invocations, P1)
		e.home_room = clampi(int(data.h), 0, 15)
	e.died.connect(func(_p): _on_enemy_died())   # stats + passif Paladin (parité solo/coop)
	return e

## Un ennemi meurt (host-autoritaire) : stats de kill + passif PALADIN « Lumière » (soin).
func _on_enemy_died() -> void:
	if not multiplayer.is_server():
		return
	GameData.stat_add("kills")
	GameData.register_kill()
	for p in get_tree().get_nodes_in_group("players"):
		if p.player_class == GameData.PlayerClass.PALADIN:
			_to_owner(p, "net_heal", [4])

# --- Projectiles (host-autoritaire) ---
## Un joueur demande un tir ; seul l'hôte spawn le projectile (répliqué aux clients).
@rpc("any_peer", "reliable")
func request_projectile(pos: Vector2, dir: Vector2, spd: float, dmg: int, bounces: int, owner_id: int, arrow: bool = false, crit: bool = false, wpn: int = 0) -> void:
	if not multiplayer.is_server():
		return
	# Bornes défensives : un client forgeant l'appel ne peut pas créer de projectile aux valeurs
	# absurdes. Anti-triche (Phase 3) : on corrige l'attribution usurpée + on journalise, sans sanction.
	var sender := multiplayer.get_remote_sender_id()
	var forged: bool = spd > 2000.0 or spd < 0.0 or dmg > 500 or dmg < 0 or bounces > 8 or bounces < 0
	if sender != 0 and owner_id != sender:
		owner_id = sender
		forged = true
	if forged:
		GameData.sec_log("proj_forged", sender, "spd=%.0f dmg=%d b=%d" % [spd, dmg, bounces])
	var vetted: Array = NetManager.vet_shot(sender, pos, dir)   # débit, valeurs finies, point de tir
	if vetted.is_empty():
		return
	pos = vetted[0]
	dir = vetted[1]
	$ProjectileSpawner.spawn({
		"px": pos.x, "py": pos.y, "dx": dir.x, "dy": dir.y,
		"spd": clampf(spd, 0.0, 2000.0), "dmg": clampi(dmg, 0, 500),
		"b": clampi(bounces, 0, 8), "o": owner_id, "fp": true, "poison": false, "arrow": arrow, "crit": crit,
		"wp": clampi(wpn, 0, 9),
	})

## Zone dangereuse TÉLÉGRAPHIÉE d'un boss (mécanique signature) — cf. SharedWorld.boss_hazard.
func boss_hazard(pos: Vector2, radius: float, delay: float, dmg: int, col: Color) -> void:
	if not multiplayer.is_server():
		return
	net_boss_hazard.rpc(pos, radius, delay, col)
	var dmgc: int = clampi(dmg, 0, 500)
	get_tree().create_timer(delay).timeout.connect(func() -> void:
		for p in get_tree().get_nodes_in_group("players"):
			if p.is_downed:
				continue
			if p.has_method("is_invincible") and p.is_invincible():
				continue
			if p.global_position.distance_to(pos) <= radius:
				_to_owner(p, "net_hit", [dmgc, (p.global_position - pos).normalized() * 320.0, p.HIT_ZONE, p.global_position.distance_to(pos)]))

@rpc("authority", "reliable", "call_local")
func net_boss_hazard(pos: Vector2, radius: float, delay: float, col: Color) -> void:
	GameData.spawn_hazard_telegraph(self, pos, radius, delay, col)

## Projectile d'ENNEMI (host-autoritaire). Appelé directement par l'IA (qui tourne sur l'hôte).
## `style` : étiquette PUREMENT visuelle du tir de boss (rendu NEXT ; -1 = aucune), transmise aux clients.
func spawn_enemy_projectile(pos: Vector2, dir: Vector2, spd: float, dmg: int, poison: bool, style: int = -1) -> void:
	if not multiplayer.is_server():
		return
	var data := {
		"px": pos.x, "py": pos.y, "dx": dir.x, "dy": dir.y,
		"spd": spd, "dmg": dmg, "b": 0, "o": 0, "fp": false, "poison": poison,
	}
	if style >= 0:
		data["st"] = style
	$ProjectileSpawner.spawn(data)

## Fait apparaître un ennemi (division de slime, invocation) répliqué aux clients.
func spawn_enemy_at(type: int, pos: Vector2, home_room: int = -9999) -> void:
	if not multiplayer.is_server():
		return
	_enemy_uid += 1
	var d := {"t": type, "id": 100000 + _enemy_uid, "x": pos.x, "y": pos.y}
	if home_room != -9999:
		d["h"] = home_room
	$EnemySpawner.spawn(d)

func _make_projectile(data: Dictionary) -> Node:
	var p := PROJECTILE_SCENE.instantiate()
	p.setup(Vector2(data.px, data.py), Vector2(data.dx, data.dy), data.spd, data.dmg, data.get("fp", true))
	p.bounces_left = data.b
	p.owner_id = data.get("o", 0)
	p.is_poison = data.get("poison", false)
	p.arrow = data.get("arrow", false)
	p.crit = data.get("crit", false)
	var wp: int = int(data.get("wp", 0))
	p.set_meta("wpn", wp)                       # apparence du tir
	p.piercing = wp in [4, 7, 9]
	if data.has("st"):
		p.set_meta("boss_style", int(data.st))   # visuel NEXT uniquement (jamais lu par la simulation)
	return p

## Hôte : résout la mêlée de TOUS les joueurs contre les ennemis (autoritaire).
func _physics_process(delta: float) -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	var players := get_tree().get_nodes_in_group("players")
	var enemies := get_tree().get_nodes_in_group("enemies")
	# Mêlée de tous les joueurs contre les ennemis.
	for e in enemies:
		for p in players:
			if not p.is_attacking:
				continue
			# id d'attaque unique par (joueur, coup) pour ne toucher qu'une fois.
			var aid: int = str(p.name).to_int() * 100000 + p.attack_id
			var dir: Vector2 = (e.global_position - p.global_position).normalized()
			# Coup résolu par le propriétaire (passifs + reliques + crit), comme en solo.
			e.try_melee_hit(p.melee_rect, p.swing_dmg, aid, dir * 300.0, p.swing_crit)
	# Impacts des projectiles ENNEMIS sur les joueurs (dégât appliqué chez le propriétaire).
	for proj in $Projectiles.get_children():
		if proj.from_player:
			continue
		for p in players:
			if p.is_downed:
				continue
			if GameData.room_index_at(p.global_position.x) == GameData.room_index_at(proj.global_position.x) \
					and p.global_position.distance_to(proj.global_position) < 30.0:
				_to_owner(p, "net_hit", [proj.damage, proj.direction * 250.0])
				proj.on_hit()
				break
	# Impacts des projectiles joueur sur les ennemis.
	for proj in $Projectiles.get_children():
		if not proj.from_player:
			continue
		var consumed := false
		for e in enemies:
			if e.get_bounds().has_point(proj.global_position):
				if not proj.can_hit(e):
					continue
				e.take_damage(proj.damage, proj.direction * 200.0, proj.crit)
				proj.on_hit()
				consumed = true
				break
		# Tir ami : le projectile peut toucher un AUTRE joueur (option de session).
		if not consumed and NetManager.friendly_fire:
			for p in players:
				if str(p.name).to_int() == proj.owner_id or p.is_downed:
					continue
				if p.global_position.distance_to(proj.global_position) < 30.0:
					_to_owner(p, "net_hit", [proj.damage, proj.direction * 250.0])
					proj.on_hit()
					break
	# Clés partagées : collecte par n'importe quel joueur dans sa salle.
	for r in _n:
		if _keys[r].collected:
			continue
		for p in players:
			if GameData.room_index_at(p.global_position.x) == r \
					and p.global_position.distance_to(_keys[r].node.position) < 48.0:
				net_collect_key.rpc(r)
				break
	# Objectif de la Phase 3 atteint (tous à leur zone) -> déclenche le BOSS commun.
	if not _boss_started and players.size() > 0:
		var all_done := true
		for p in players:
			var r: int = GameData.room_index_at(p.global_position.x)
			if r < 0 or r >= _n or not _goals[r].has_point(p.global_position):
				all_done = false
				break
		if all_done:
			_boss_started = true
			net_boss_begin.rpc()

	# --- À terre / réanimation / défaite d'équipe ---
	var up: Array = []
	var down: Array = []
	for p in players:
		if p.is_downed:
			down.append(p)
		else:
			up.append(p)
	if not _ending and not _won and players.size() > 0 and up.is_empty():
		net_game_over.rpc()
	for d in down:
		var key := str(d.name)
		var reviver = null
		for u in up:
			if GameData.room_index_at(u.global_position.x) == GameData.room_index_at(d.global_position.x) \
					and u.global_position.distance_to(d.global_position) < 100.0:
				reviver = u
				break
		if reviver:
			_revive[key] = _revive.get(key, 0.0) + delta
			if _revive[key] >= 2.0:                        # 2 s à proximité -> relève
				_revive.erase(key)
				_to_owner(d, "net_revive", [])
				if d.carried_by != 0:
					_apply_carry(d.carried_by, 0)          # lâche le porteur
		else:
			_revive.erase(key)

# --- Interaction locale (tous les peers) : levier, ou porter/déposer un allié à terre ---
func _process(_delta: float) -> void:
	if _won:
		return
	var me := _local_player()
	if me == null:
		return
	if _hud:
		_hud.set_player(GAME_HUD.player_state(me))
		_hud.set_mates(_hud_mates(me))
		_hud_boss()
	_update_puzzle_ui(me)
	# Nom de la salle courante du joueur local.
	if _room_name_label:
		var ri := GameData.room_index_at(me.global_position.x)
		if ri >= 0 and ri < _room_names.size():
			_room_name_label.text = str(_room_names[ri])
		elif ri == _n:
			_room_name_label.text = GameData.L("boss_lair")
	if me.is_downed:
		return
	if not Input.is_action_just_pressed("interact") or shop_open():
		return
	# 1) Un levier accessible de ma salle en priorité (2 chambres => jusqu'à 2 leviers).
	var r := GameData.room_index_at(me.global_position.x)
	if r >= 0 and r < _n:
		for k in _levers[r].size():
			if not _levers[r][k].pulled and me.global_position.distance_to(_levers[r][k].center) < 100.0:
				if multiplayer.is_server(): request_pull_lever(r, k)
				else: rpc_id(1, "request_pull_lever", r, k)
				return
	# 2) Un coffre ou le marchand à portée.
	if _chests.try_open(me) or _merchant.try_open(me):
		return
	# 3) Sinon : porter / déposer un allié à terre.
	var my_id := multiplayer.get_unique_id()
	if me.carrying != 0:
		_send_carry(my_id, 0)                       # déposer
	else:
		var ally := _nearest_downed_ally(me)
		if ally:
			_send_carry(my_id, str(ally.name).to_int())

func shop_open() -> bool:
	return _merchant != null and _merchant.is_open()

## Échap / Retour : la boutique se ferme avant d'ouvrir la pause.
func close_overlay() -> bool:
	return _merchant != null and _merchant.close()

func _send_carry(carrier_id: int, target_id: int) -> void:
	if multiplayer.is_server():
		request_carry(carrier_id, target_id)
	else:
		rpc_id(1, "request_carry", carrier_id, target_id)

func _nearest_downed_ally(me: Node2D) -> Node2D:
	var best: Node2D = null
	var bd := 120.0
	for p in get_tree().get_nodes_in_group("players"):
		if p == me or not p.is_downed or p.carried_by != 0:
			continue
		var d: float = me.global_position.distance_to(p.global_position)
		if d < bd:
			bd = d
			best = p
	return best

@rpc("any_peer", "reliable")
func request_carry(carrier_id: int, target_id: int) -> void:
	if not multiplayer.is_server():
		return
	# Autorité : on ne peut déclencher QUE SON PROPRE portage. Sans cette vérification, un
	# client pouvait piloter le portage d'autres joueurs (sender ≠ carrier) -> grief.
	var sender := multiplayer.get_remote_sender_id()
	if sender != 0 and sender != carrier_id:
		GameData.sec_log("carry_spoof", sender, "claimed_carrier=%d" % carrier_id)
		return
	_apply_carry(carrier_id, target_id)

## Hôte : met à jour l'état porteur/porté (via RPC sur les deux joueurs).
func _apply_carry(carrier_id: int, target_id: int) -> void:
	var carrier = $Players.get_node_or_null(str(carrier_id))
	if carrier == null:
		return
	# Lâche l'allié déjà porté, le cas échéant.
	if carrier.carrying != 0:
		var prev = $Players.get_node_or_null(str(carrier.carrying))
		if prev:
			prev.net_set_carried_by.rpc(0)
	if target_id == 0:
		carrier.net_set_carrying.rpc(0)
		return
	var t = $Players.get_node_or_null(str(target_id))
	if t and t.is_downed and t.carried_by == 0:
		carrier.net_set_carrying.rpc(target_id)
		t.net_set_carried_by.rpc(carrier_id)
	else:
		carrier.net_set_carrying.rpc(0)

func _local_player() -> Node2D:
	for p in get_tree().get_nodes_in_group("players"):
		if p.is_multiplayer_authority():
			return p
	return null

## Appelle une méthode réseau chez le PROPRIÉTAIRE du joueur : direct si c'est nous
## (l'hôte joue aussi), sinon RPC (on ne peut pas s'envoyer un rpc_id à soi-même).
func _to_owner(node: Node, method: String, arg_array: Array) -> void:
	var owner := str(node.name).to_int()
	if owner == multiplayer.get_unique_id():
		node.callv(method, arg_array)
	else:
		node.rpc_id.callv([owner, method] + arg_array)

# --- RPC coop (autorité hôte, call_local pour appliquer aussi chez l'hôte) ---
@rpc("any_peer", "reliable")
func request_pull_lever(i: int, k: int) -> void:
	if not multiplayer.is_server() or i < 0 or i >= _n:
		return
	if k < 0 or k >= _levers[i].size() or _levers[i][k].pulled:
		return
	net_set_lever.rpc(i, k)
	_recompute_gates()

@rpc("authority", "reliable", "call_local")
func net_set_lever(i: int, k: int) -> void:
	if i >= 0 and i < _levers.size() and k >= 0 and k < _levers[i].size():
		_levers[i][k].pulled = true
		_levers[i][k].visual.pulled = true            # bras basculé + rune pleine (animé)

## Salle dont dépend la porte (i, k). Interdépendance CROISSANTE avec le nombre de joueurs :
## à 2 joueurs, dépendance simple sur le voisin (i+1) ; à 3+ joueurs, les DEUX portes d'une
## salle dépendent de DEUX voisins différents (i+1 et i+2) — coordination plus large et plus
## complexe à mesure que l'équipe grandit.
func _dep_room(i: int, k: int) -> int:
	if _n >= 3:
		return (i + 1 + k) % _n
	return (i + 1) % _n

func _recompute_gates() -> void:
	var states: Array = []
	for i in _n:
		var row: Array = []
		for k in _gates[i].size():
			row.append(_levers[_dep_room(i, k)][k].pulled)
		states.append(row)
	net_set_gates.rpc(states)

@rpc("authority", "reliable", "call_local")
func net_set_gates(states: Array) -> void:
	for i in mini(states.size(), _gates.size()):
		for k in mini(states[i].size(), _gates[i].size()):
			var open: bool = states[i][k]
			_gates[i][k].open = open
			_gates[i][k].shape.set_deferred("disabled", open)   # sûr hors phase physique
			if open and not _gates[i][k].visual.open:
				_on_gate_opened(i, k)
			_gates[i][k].visual.open = open                 # la herse se relève (animée)

@rpc("authority", "reliable", "call_local")
func net_collect_key(i: int) -> void:
	if i < 0 or i >= _keys.size() or _keys[i].collected:
		return
	_keys[i].collected = true
	_keys[i].node.visible = false
	_team_keys += 1
	_update_key_label()

@rpc("authority", "reliable", "call_local")
func net_win() -> void:
	_won = true
	if _win_label:
		_win_label.visible = true
	GameData.play_music("res://assets/sounds/victory_music.ogg", "", false)
	_finish_session()

@rpc("authority", "reliable", "call_local")
func net_game_over() -> void:
	if _win_label:
		_win_label.add_theme_color_override("font_color", Color(1, 0.4, 0.4))
		_win_label.text = GameData.L("coop_defeat")
		_win_label.visible = true
	GameData.play_music("res://assets/sounds/gameover_music.ogg", "", false)
	_finish_session()

func _finish_session() -> void:
	if _ending:
		return
	_ending = true
	_bank_session()
	await get_tree().create_timer(5.0).timeout
	session_ended.emit()

## Bilan sur CHAQUE poste : victoire = monde suivant et équipement conservés ; défaite = descente finie.
func _bank_session() -> void:
	GameData.coop_loadout = {}
	if not _won:
		GameData.clear_coop_point()
		return
	var next: int = GameData.loop_count + 1
	GameData.coop_max_loop = maxi(GameData.coop_max_loop, next)
	GameData.meta_gold += GameData.coop_win_gold()     # même prime qu'au donjon partagé, sur chaque poste
	GameData.save_meta()
	var d := {"stage": "camp", "seed": 0, "loop": next, "difficulty": int(GameData.difficulty), "mode": NetManager.coop_mode}
	for p in get_tree().get_nodes_in_group("players"):
		if p.is_multiplayer_authority():
			var l: Dictionary = p.loadout()
			for k in l:
				d["player_" + k] = l[k]
	GameData.save_coop_point(GameData.RUN_SAVE.sanitize(d))

# --- Climax : salle de boss commune ---
@rpc("authority", "reliable", "call_local")
func net_boss_begin() -> void:
	_boss_started = true
	GameData.play_music(GameData.boss_music(GameData.current_world()), "res://assets/sounds/music_boss.ogg", true, 0.7)  # entrée boss : fondu vif
	# Chaque peer téléporte SON joueur dans la salle de boss (répartis).
	var me := _local_player()
	if me:
		var o := GameData.room_origin(_n)
		me.global_position = o + Vector2(GameData.ROOM_SIZE.x * 0.5 + (_local_index() - 0.5) * 240.0,
			GameData.ROOM_SIZE.y * 0.72)
	if _win_label:
		_win_label.add_theme_color_override("font_color", Color(1, 0.5, 0.5))
		_win_label.text = GameData.L("coop_guardian_waits")
		_win_label.visible = true
		await get_tree().create_timer(2.5).timeout
		if is_instance_valid(_win_label):
			_win_label.visible = false
	if multiplayer.is_server():
		_spawn_boss()

func _spawn_boss() -> void:
	var o := GameData.room_origin(_n)
	var b = $BossSpawner.spawn({"w": GameData.current_world(),
		"x": o.x + GameData.ROOM_SIZE.x * 0.5, "y": 350.0, "hp": GameData.coop_boss_hp(_n)})
	if b:
		b.phase_reward.connect(func(_p):
			for p in get_tree().get_nodes_in_group("players"):
				if not p.is_downed:
					_to_owner(p, "net_heal", [25]))
		b.died.connect(func(_pos): _on_boss_dead())

func _make_boss(data: Dictionary) -> Node:
	var b := (load("res://scenes/enemies/Boss.tscn") as PackedScene).instantiate()
	b.world_idx = data.w
	b.hp_scale = data.get("hp", 1.0)
	b.name = "boss"
	b.position = Vector2(data.x, data.y)
	return b

func _on_boss_dead() -> void:
	if multiplayer.is_server():
		net_win.rpc()

## Index du joueur local dans la liste des peers (pour répartir les positions).
func _local_index() -> int:
	var my := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	var i := 0
	for id in NetManager.peers:
		if id == my:
			return i
		i += 1
	return 0

# ------------------------------------------------------------------ démarrage : poignée de main réseau
## BUG « monde vide en coop » corrigé : l'hôte attendait un délai FIXE (0,8 s) avant de faire apparaître
## joueurs/ennemis et de construire la salle ; un client plus lent (gros chargement, téléphone, Wi-Fi)
## n'avait pas encore SA scène -> réplications et RPC perdus -> carte vide chez lui. Désormais chaque
## client annonce qu'il est prêt (répété tant que l'hôte n'a pas confirmé) ; l'hôte attend TOUS les
## postes (borne de sécurité 12 s, journalisée) avant de lancer la partie.
var _ready_peers := {}
var _host_started := false

func _announce_ready() -> void:
	while is_inside_tree() and not _host_started and multiplayer.has_multiplayer_peer():
		net_client_ready.rpc_id(1)
		await get_tree().create_timer(0.5).timeout

@rpc("any_peer", "reliable")
func net_client_ready() -> void:
	if multiplayer.is_server():
		_ready_peers[multiplayer.get_remote_sender_id()] = true

@rpc("authority", "reliable")
func net_host_started() -> void:
	_host_started = true

func _wait_clients_ready() -> void:
	var t0 := Time.get_ticks_msec()
	while is_inside_tree():
		var missing: Array = []
		for id in NetManager.peers:
			if int(id) != 1 and not _ready_peers.has(int(id)):
				missing.append(int(id))
		if missing.is_empty():
			break
		if Time.get_ticks_msec() - t0 > 30000:
			# Un poste muet après 30 s n'a pas chargé la partie : lancer sans lui le laissait à vie dans
			# une carte vide (apparitions perdues). On le détache proprement (il revient à son menu).
			GameData.launch_step("Coop : poste(s) non prêts après 30 s -> déconnectés", str(missing))
			for id in missing:
				multiplayer.multiplayer_peer.disconnect_peer(int(id))
			break
		await get_tree().create_timer(0.1).timeout
	_host_started = true
	net_host_started.rpc()
	GameData.launch_step("Coop : tous les postes prêts -> génération/apparitions", "attente %d ms" % (Time.get_ticks_msec() - t0))

# ------------------------------------------------------------------ HUD (PB8)
func _hud_mates(me: Node) -> Array:
	var out: Array = []
	var connected_ids: Array = Array(multiplayer.get_peers()) + [multiplayer.get_unique_id()]
	for p in get_tree().get_nodes_in_group("players"):
		if p == me or not is_instance_valid(p):
			continue
		var id := str(p.name).to_int()
		var info: Dictionary = NetManager.peers.get(id, {})
		out.append({"name": str(info.get("name", "J%d" % id)), "class": int(info.get("class", p.get("player_class"))),
			"hp": int(p.health), "max": int(p.max_health), "downed": bool(p.is_downed), "connected": id in connected_ids})
	return out

## Barre de boss : le boss commun (groupe « boss ») quand il est présent.
func _hud_boss() -> void:
	var b: Node = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.get("boss_name") != null and e.get("max_health") != null:
			b = e
			break
	if b == null:
		_hud.set_boss({})
		return
	var mx := maxf(1.0, float(b.max_health))
	var ph := 1 + (1 if float(b.health) < mx * 2.0 / 3.0 else 0) + (1 if float(b.health) < mx / 3.0 else 0)
	if b.form_count() > 1:
		ph = b.form
	_hud.set_boss({"form": b.form, "forms": b.form_count(), "name": str(b.boss_name), "hp": int(b.health), "max": int(mx), "phase": ph, "enraged": bool(b.get("_enraged"))})

# ------------------------------------------------------------------ énigmes : retours au joueur (PB7)
## Une herse s'ouvre : son, et alerte si elle est dans MA salle (« Herse ouverte par Léa ! »).
func _on_gate_opened(i: int, k: int) -> void:
	var me := _local_player()
	if me == null or GameData.room_index_at(me.global_position.x) != i:
		return
	GameData.play_sfx("sfx_shield", -4.0)
	if _hud:
		_hud.alert(GameData.L("coop_gate_opened") % _room_player_name(_dep_room(i, k)), PZ.pair_color(_dep_room(i, k), k))

## Objectif dynamique du joueur local + sceaux occupés (calcul local : positions répliquées).
func _update_puzzle_ui(me: Node2D) -> void:
	var on_seal := 0
	for i in _n:
		var occ := false
		for p in get_tree().get_nodes_in_group("players"):
			if GameData.room_index_at(p.global_position.x) == i and _goals[i].has_point(p.global_position):
				occ = true
		if _seals[i]:
			_seals[i].occupied = occ
		on_seal += 1 if occ else 0
	if _obj_label == null:
		return
	var r := GameData.room_index_at(me.global_position.x)
	var txt := ""
	if _boss_started or r < 0 or r >= _n:
		txt = ""
	else:
		var targets: Array = []
		for k in _levers[r].size():
			if not _levers[r][k].pulled:
				for i in _n:
					for kk in _gates[i].size():
						if kk == k and _dep_room(i, kk) == r:
							var nm := _room_player_name(i)
							if not nm in targets:
								targets.append(nm)
		var waiting: Array = []
		for k in _gates[r].size():
			if not _gates[r][k].open:
				var nm2 := _room_player_name(_dep_room(r, k))
				if not nm2 in waiting:
					waiting.append(nm2)
		if not targets.is_empty():
			txt = GameData.L("coop_obj_pull_self") if targets == [GameData.L("coop_you")] else GameData.L("coop_obj_pull") % ", ".join(targets)
		elif not waiting.is_empty():
			txt = GameData.L("coop_obj_wait") % ", ".join(waiting)
		elif not _goals[r].has_point(me.global_position):
			txt = GameData.L("coop_obj_seal")
		else:
			txt = GameData.L("coop_obj_hold") % [on_seal, _n]
	_obj_label.text = ("▶ " + txt) if txt != "" else ""
	_obj_label.visible = txt != ""
