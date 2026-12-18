extends Node2D
## Monde coop « Donjon partagé » (LAN, hôte-autoritaire).
## Tous les joueurs explorent ENSEMBLE le MÊME donjon GÉNÉRÉ (grille de salles reliées par des
## portes, exactement comme en solo — parité totale), l'hôte simule, les clients répliquent.
## La graine de session (partagée) rend la génération identique sur tous les postes.
## Réutilise la plomberie réseau : MultiplayerSpawner joueurs/ennemis/projectiles/boss.

const PLAYER_SCENE := preload("res://scenes/Player.tscn")
const ENEMY_SCENE := preload("res://scenes/enemies/Enemy.tscn")
const PROJECTILE_SCENE := preload("res://scenes/Projectile.tscn")
const BOSS_SCENE := preload("res://scenes/enemies/Boss.tscn")
const WALL := 40.0

# Directions de porte (indices) + tables associées.
const DIR_N := 0
const DIR_S := 1
const DIR_E := 2
const DIR_W := 3

@onready var _players: Node2D = $Players
@onready var _enemies: Node2D = $Enemies

var _gen := WorldGenerator.new()
var _world: Array = []                # grille de salles générée (déterministe, partagée)
var _world_idx := 0
var _n := 1
var _seed := 0
var _grid := Vector2i.ZERO            # coordonnée de la salle COURANTE (tous ensemble)
var _room_type := WorldGenerator.RoomType.START
var _room_cleared := false            # salle de combat nettoyée (ou salle sûre)
var _room_hurt := false               # le joueur LOCAL a perdu des PV dans la salle courante (succès)
var _room_hp := -1                    # ses PV à l'image précédente ; -1 = pas encore lus dans cette salle
var _room_populated := false          # contenu réellement spawné (évite un « vide » prématuré)
var _room_reward := false             # cette salle offre une relique à sa complétion
var _room_event := ""                 # événement de salle actif (récompense appliquée au nettoyage)
var _doors_open := false
var _door_armed := {}                 # dir -> true : porte franchissable seulement après s'en être éloigné (anti ping-pong)
const DOOR_ARM_DIST := 160.0          # > rayon de déclenchement (130) : hystérésis nette
var _depth := 0                       # nb de salles de combat nettoyées (échelle de difficulté)
var _won := false
var _ending := false
var _revive: Dictionary = {}
var _enemy_uid := 0
var _pillars: Array = []
var _doors: Dictionary = {}           # dir -> {node, center}
var _amb: CanvasModulate
var _glow_env: WorldEnvironment
var _info_label: Label
var _win_label: Label
var _boss_bar: ColorRect
var _boss_bar_fill: ColorRect
var _fade: ColorRect
# --- HUD de parité solo (joueur LOCAL) : PV/ressources, combo, vignette, objet, minimap, inventaire ---
var _hp_label: Label
var _hud: Control                     # (PB8) HUD dessiné commun (scripts/ui/GameHud.gd)
const GAME_HUD := preload("res://scripts/ui/GameHud.gd")
var _item_label: Label
var _combo_label: Label
var _toast_label: Label
var _toast_t := 0.0
var _lowhp: TextureRect
var _lowhp_t := 0.0
var _hurt_flash_t := 0.0
var _last_local_hp := -1
const MINI_MAP := preload("res://scripts/ui/MiniMap.gd")
var _minimap: Control
var _map_layer: CanvasLayer = null
var _inventory_layer: CanvasLayer
var _post_layer: CanvasLayer          # couche de post-traitement (shaders)
var _fog_layer: CanvasLayer           # couche de brume volumétrique (shaders)

var _merchant: Node2D                 # marchand de la salle courante (CoopMerchant)
var _chests: Node2D                   # coffres partagés de la salle courante (CoopChests)

signal session_ended

func _ready() -> void:
	add_to_group("coop_world")
	preload("res://scripts/coop/CoopLoading.gd").attach(self)   # rien n'est montré tant que le monde n'est pas prêt
	NetManager.peer_dropped.connect(_on_peer_dropped)
	if not GameData.combo_milestone.is_connected(_on_combo_milestone):
		GameData.combo_milestone.connect(_on_combo_milestone)
	_world_idx = GameData.current_world()
	GameData.release_world_art(_world_idx)
	_n = maxi(1, NetManager.peers.size())
	_seed = NetManager.session_seed if NetManager.session_seed != 0 else (_world_idx + 1) * 7919
	# Génération IDENTIQUE sur tous les postes (même graine) → même donjon explorable.
	_world = _gen.generate_world(_world_idx, GameData.difficulty, _seed)
	_build_room_shell()
	_build_hud()
	if GameData.world_fx():
		_post_layer = GameData.build_post_layer(_world_idx)
		add_child(_post_layer)
		_fog_layer = GameData.build_fog_layer(_world_idx)
		add_child(_fog_layer)
	if GameData.high_particles:
		add_child(GameData.build_ambient_particles(_world_idx))   # ambiance vivante par biome
	GameData.play_music(GameData.biome_music(GameData.current_world()), "res://assets/sounds/music_world.ogg")
	_chests = preload("res://scripts/coop/CoopChests.gd").attach(self)
	_chests.looted.connect(_toast)
	_merchant = preload("res://scripts/coop/CoopMerchant.gd").attach(self)
	_merchant.said.connect(_toast)
	$MultiplayerSpawner.spawn_function = _make_player
	$EnemySpawner.spawn_function = _make_enemy
	$ProjectileSpawner.spawn_function = _make_projectile
	$BossSpawner.spawn_function = _make_boss
	if multiplayer.is_server():
		await _wait_clients_ready()    # poignée de main : chaque client a SA scène prête (plus de délai fixe)
		_spawn_players()
		net_setup_room.rpc(0, 0)
		_host_populate_room(-1)
	else:
		_announce_ready()

# ------------------------------------------------------------------ salle (coque fixe)
func _build_room_shell() -> void:
	var s := GameData.ROOM_SIZE
	_add_tiled(GameData.floor_tile(_world_idx % 6), Vector2.ZERO, s, -10)
	var wall := GameData.wall_tile(_world_idx % 6)
	_add_tiled(wall, Vector2.ZERO, Vector2(s.x, WALL), -9)
	_add_tiled(wall, Vector2(0, s.y - WALL), Vector2(s.x, WALL), -9)
	_add_tiled(wall, Vector2.ZERO, Vector2(WALL, s.y), -9)
	_add_tiled(wall, Vector2(s.x - WALL, 0), Vector2(WALL, s.y), -9)
	_wall(Vector2.ZERO, Vector2(s.x, WALL))
	_wall(Vector2(0, s.y - WALL), Vector2(s.x, WALL))
	_wall(Vector2.ZERO, Vector2(WALL, s.y))
	_wall(Vector2(s.x - WALL, 0), Vector2(WALL, s.y))
	_amb = CanvasModulate.new()
	_amb.color = Color(0.7, 0.7, 0.8) if GameData.dark_lighting else Color.WHITE
	add_child(_amb)
	if GameData.world_fx():
		_glow_env = GameData.build_glow_env()
		add_child(_glow_env)
		if get_viewport(): get_viewport().use_hdr_2d = true
	elif get_viewport():
		get_viewport().use_hdr_2d = false   # réinitialise l'état viewport laissé par une autre scène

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
	if GameData.world_fx() and _post_layer == null:
		_post_layer = GameData.build_post_layer(_world_idx)
		add_child(_post_layer)
		_fog_layer = GameData.build_fog_layer(_world_idx)
		add_child(_fog_layer)
	elif not GameData.world_fx() and _post_layer != null:
		_post_layer.queue_free()
		_post_layer = null
		if _fog_layer != null:
			_fog_layer.queue_free()
			_fog_layer = null

func _add_tiled(tex: Texture2D, pos: Vector2, size: Vector2, z: int) -> void:
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = false
	spr.position = pos
	spr.z_index = z
	spr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	spr.region_enabled = true
	spr.region_rect = Rect2(Vector2.ZERO, size)
	# Relief géré par les vraies normal maps + torches (le shader de relief hérité
	# assombrissait les tuiles plates sous le pipeline HDR sans torche -> plus appliqué).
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

## Piliers (couverture) déterministes par salle : mêmes obstacles sur tous les postes.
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
	# Obstacle = bloc de pierre dessiné (pillar.png), distinct des murs pour la lisibilité ;
	# même visuel qu'en solo (Room._add_pillar) → cohérence solo/coop.
	var vis := Sprite2D.new()
	vis.texture = load("res://assets/textures/pillar.png")
	vis.scale = Vector2(size.x / 64.0, size.y / 64.0)
	body.add_child(vis)                   # centré sur le corps
	GameData.add_occluder(body, size)     # ombre portée de la torche
	add_child(body)
	_pillars.append(body)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5           # AU-DESSUS du post (3) et de la brume (2) : HUD net, non étalonné
	add_child(layer)
	_hud = GAME_HUD.new()                    # (PB8) PV/ressources/actions/boss/équipiers dessinés
	layer.add_child(_hud)
	var col := GameData.hud_column(layer)    # lignes empilées (aucun chevauchement)
	_hud.column = col               # (sa hauteur suit la mise en page OG / NEXT)
	col.position.y = 12.0 + _hud.panel_height()
	_info_label = Label.new()
	_info_label.add_theme_font_size_override("font_size", 22)
	_info_label.add_theme_color_override("font_color", Color(0.92, 0.86, 0.7))
	col.add_child(_info_label)
	var hint := Label.new()
	hint.add_theme_font_size_override("font_size", 17)
	hint.add_theme_color_override("font_color", Color(0.7, 0.7, 0.78))
	hint.text = GameData.L("coop_shared_hint")
	col.add_child(hint)
	# Barre de vie du boss (masquée hors combat de boss).
	_boss_bar = ColorRect.new()
	_boss_bar.color = Color(0.1, 0.1, 0.12, 0.85)
	_boss_bar.anchor_left = 0.2; _boss_bar.anchor_right = 0.8
	_boss_bar.offset_top = 20; _boss_bar.offset_bottom = 44
	_boss_bar.visible = false
	layer.add_child(_boss_bar)
	_boss_bar_fill = ColorRect.new()
	_boss_bar_fill.color = Color(0.85, 0.25, 0.3)
	_boss_bar_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_bar.add_child(_boss_bar_fill)
	_win_label = Label.new()
	_win_label.anchor_left = 0.2; _win_label.anchor_right = 0.8
	_win_label.anchor_top = 0.4; _win_label.anchor_bottom = 0.55
	_win_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_win_label.add_theme_font_size_override("font_size", 56)
	_win_label.visible = false
	layer.add_child(_win_label)
	# --- Parité HUD solo : PV/or/clés/bombes/reliques + objet actif du joueur LOCAL ---
	_hp_label = Label.new()
	_hp_label.add_theme_font_size_override("font_size", GameData.fs(22))
	_hp_label.visible = false                # (PB8) remplacé par la barre de PV + icônes
	col.add_child(_hp_label)
	_item_label = Label.new()
	_item_label.add_theme_font_size_override("font_size", GameData.fs(20))
	_item_label.visible = false              # (PB8) emplacement d'action (bas-centre)
	col.add_child(_item_label)
	# Compteur de combo d'ÉQUIPE (kills enchaînés par tous les joueurs), centre-haut.
	_combo_label = Label.new()
	_combo_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_combo_label.offset_top = 126; _combo_label.offset_left = -220; _combo_label.offset_right = 220   # sous la barre de boss (PB8)
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_label.add_theme_constant_override("outline_size", 6)
	_combo_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_combo_label.visible = false
	layer.add_child(_combo_label)
	# Bandeau court (récompense de combo, relique, etc.).
	_toast_label = Label.new()
	_toast_label.anchor_left = 0.2; _toast_label.anchor_right = 0.8
	_toast_label.anchor_top = 0.15; _toast_label.anchor_bottom = 0.21   # sous la barre de boss (PB8)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", GameData.fs(24))
	_toast_label.add_theme_color_override("font_color", Color(0.8, 1, 0.8))
	_toast_label.visible = false
	layer.add_child(_toast_label)
	# Mini-carte : la vraie grille du donjon, brouillard sur l'inexploré (ui/MiniMap.gd).
	_minimap = MINI_MAP.new()
	layer.add_child(_minimap)
	_refresh_minimap()
	# Vignette rouge « PV bas » (pulsante) + flash de dégât, par-dessus le HUD.
	_lowhp = TextureRect.new()
	_lowhp.texture = GameData.red_vignette()
	_lowhp.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lowhp.stretch_mode = TextureRect.STRETCH_SCALE
	_lowhp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lowhp.modulate = Color(1, 1, 1, 0.0)
	layer.add_child(_lowhp)
	# Fondu de transition (par-dessus tout), local à chaque poste.
	var flayer := CanvasLayer.new()
	flayer.layer = 50
	flayer.set_meta("fullscreen_fx", true)   # fondu : tout l'écran
	add_child(flayer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flayer.add_child(_fade)

## Fondu depuis le noir (transition douce à l'entrée d'une salle).
func _do_fade_in() -> void:
	if _fade == null or not is_instance_valid(_fade):
		return
	_fade.color = Color(0, 0, 0, 1)
	var tw := _fade.create_tween()
	tw.tween_property(_fade, "color:a", 0.0, 0.45)

func _update_room_label() -> void:
	if _info_label == null:
		return
	var room := _room_at(_grid)
	var rname: String = room.get("name", "") if not room.is_empty() else ""
	var wtxt := "%s %d/%d — %s" % [GameData.L("world_lbl"), _world_idx + 1, GameData.WORLD_COUNT, GameData.biome_name(_world_idx)]
	_info_label.text = "%s   ·   %s" % [wtxt, rname]
	if _hud and rname != "":
		_hud.show_location(rname)                  # nom du lieu à l'entrée, comme en solo

# ------------------------------------------------------------------ grille / salles
func _room_at(g: Vector2i) -> Dictionary:
	for r in _world:
		if r.gx == g.x and r.gy == g.y:
			return r
	return {}

func _dir_delta(dir: int) -> Vector2i:
	match dir:
		DIR_N: return Vector2i(0, -1)
		DIR_S: return Vector2i(0, 1)
		DIR_E: return Vector2i(1, 0)
		_: return Vector2i(-1, 0)

func _opposite(dir: int) -> int:
	match dir:
		DIR_N: return DIR_S
		DIR_S: return DIR_N
		DIR_E: return DIR_W
		_: return DIR_E

func _room_has_dir(room: Dictionary, dir: int) -> bool:
	match dir:
		DIR_N: return room.get("north", false)
		DIR_S: return room.get("south", false)
		DIR_E: return room.get("east", false)
		_: return room.get("west", false)

func _door_center(dir: int) -> Vector2:
	var s := GameData.ROOM_SIZE
	match dir:
		DIR_N: return Vector2(s.x * 0.5, WALL + 40)
		DIR_S: return Vector2(s.x * 0.5, s.y - WALL - 40)
		DIR_E: return Vector2(s.x - WALL - 40, s.y * 0.5)
		_: return Vector2(WALL + 40, s.y * 0.5)

## Position d'arrivée quand on entre par la porte opposée à `entered_dir` (-1 = départ).
func _entry_pos(entered_dir: int, i: int) -> Vector2:
	var s := GameData.ROOM_SIZE
	var c: Vector2
	if entered_dir < 0:
		c = Vector2(s.x * 0.5, s.y - 130.0)
	else:
		c = _door_center(_opposite(entered_dir))
		c += (s * 0.5 - c).normalized() * 90.0
	return c + Vector2((i - (_n - 1) * 0.5) * 120.0, 0)

## Vrai type « de combat » (spawn d'une vague d'ennemis).
func _is_combat_type(t: int) -> bool:
	return t == WorldGenerator.RoomType.NORMAL or t == WorldGenerator.RoomType.CHALLENGE \
		or t == WorldGenerator.RoomType.CURSED

# ------------------------------------------------------------------ HUD parité solo (local)
func _local_player() -> Node:
	if not multiplayer.has_multiplayer_peer():
		return null            # évite « Unable to get unique ID » pendant la fermeture de session
	var uid := multiplayer.get_unique_id()
	for p in get_tree().get_nodes_in_group("players"):
		if str(p.name).to_int() == uid:
			return p
	return null

## Couleur d'une salle sur la minimap (courante / visitée par type / brouillard).
func _map_color(r: Dictionary) -> Color:
	if r.gx == _grid.x and r.gy == _grid.y:
		return Color.WHITE
	if r.get("visited", false):
		match r.get("type", -1):
			WorldGenerator.RoomType.BOSS: return Color(0.85, 0.3, 0.3)
			WorldGenerator.RoomType.SHOP: return Color(0.9, 0.8, 0.3)
			WorldGenerator.RoomType.TREASURE: return Color(0.95, 0.75, 0.2)
			WorldGenerator.RoomType.DEVIL_DEAL: return Color(0.6, 0.15, 0.3)
			WorldGenerator.RoomType.CURSED: return Color(0.55, 0.3, 0.7)
			WorldGenerator.RoomType.CHALLENGE: return Color(0.35, 0.6, 0.85)
			WorldGenerator.RoomType.START: return Color(0.5, 0.75, 0.5)
			_: return Color(0.6, 0.6, 0.65)
	return Color(0.18, 0.18, 0.22)

func _refresh_minimap() -> void:
	if _minimap:
		_minimap.refresh(_world, _grid, _map_color)

## Carte détaillée en coop : même écran qu'en solo, sans figer la partie (session réseau).
func _toggle_map() -> void:
	if _map_layer and is_instance_valid(_map_layer):
		_map_layer.queue_free()
		_map_layer = null
		return
	if _world.is_empty():
		return
	_map_layer = MINI_MAP.open_detail(_world, _grid, _map_color, _toggle_map)
	add_child(_map_layer)
	_map_layer.get_meta("close_button").grab_focus()

func _update_combo_label() -> void:
	if _combo_label == null:
		return
	if GameData.combo < 3:
		_combo_label.visible = false
		return
	_combo_label.visible = true
	_combo_label.text = "COMBO x%d" % GameData.combo
	var t: float = clampf((GameData.combo - 3) / 12.0, 0.0, 1.0)
	_combo_label.add_theme_font_size_override("font_size", GameData.fs(int(lerp(26.0, 46.0, t))))
	_combo_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.35).lerp(Color(1.0, 0.35, 0.2), t))

func _process(delta: float) -> void:
	_update_hud(delta)
	if GameData.rfx.tick(delta, _local_player()) and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		for p in get_tree().get_nodes_in_group("players"):
			if not p.is_downed:
				boss_hazard(p.global_position, 105.0, 1.1, 8 + 3 * _world_idx, Color(1.0, 0.45, 0.15))
	if not _won and not _ending and Input.is_action_just_pressed("interact"):
		var me := _local_player()
		if me != null and not me.is_downed:
			if not _merchant.is_open() and not _chests.try_open(me):
				_merchant.try_open(me)
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0 and _toast_label:
			_toast_label.visible = false

## Rafraîchit le HUD du joueur LOCAL (tourne sur tous les postes, pas seulement l'hôte).
func _update_hud(delta: float) -> void:
	var lp := _local_player()
	if lp == null or not is_instance_valid(lp):
		return
	if _room_hp >= 0 and lp.health < _room_hp:
		_room_hurt = true             # dégât subi dans la salle : plus d'« Esquive totale » ici
	_room_hp = lp.health
	if _hud:
		_hud.set_player(GAME_HUD.player_state(lp))
		_hud.set_mates(_hud_mates(lp))
	if _hp_label:
		_hp_label.text = "%s %d/%d   %s %d   %s %d   %s %d   %s %d" % [
			GameData.L("hp_short"), lp.health, lp.max_health,
			GameData.L("gold"), lp.gold,
			GameData.L("keys_short"), lp.keys,
			GameData.L("bombs_short"), lp.bombs,
			GameData.L("relics_short"), lp.relics.size()]
	if _item_label:
		var itm := GameData.item_name(lp.active_item)
		if itm == "":
			_item_label.text = ""
		elif lp.active_item_ready():
			_item_label.text = "%s : %s  ✓" % [GameData.L("inv_item"), itm]
			_item_label.add_theme_color_override("font_color", Color(0.55, 0.95, 0.6))
		else:
			_item_label.text = "%s : %s  (%ds)" % [GameData.L("inv_item"), itm, lp.active_item_cooldown()]
			_item_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.78))
	# Détection de dégât local -> flash rouge (l'hôte comme les clients).
	if _last_local_hp >= 0 and lp.health < _last_local_hp:
		_hurt_flash_t = 0.35
	_last_local_hp = lp.health
	if _lowhp:
		var frac := float(lp.health) / maxf(1.0, lp.max_health)
		var base := 0.0
		if frac < 0.25 and lp.health > 0:
			_lowhp_t += delta
			base = 0.22 + 0.22 * absf(sin(_lowhp_t * 4.5))
		if _hurt_flash_t > 0.0:
			_hurt_flash_t -= delta
			var flash: float = clampf(_hurt_flash_t / 0.35, 0.0, 1.0) * 0.5
			_lowhp.modulate.a = maxf(base, flash)
		else:
			_lowhp.modulate.a = move_toward(_lowhp.modulate.a, base, delta * 3.0)
	_update_combo_label()

func _toast(msg: String) -> void:
	if _toast_label == null:
		return
	_toast_label.text = msg
	_toast_label.visible = true
	if _hud:
		_toast_label.offset_top = _hud.message_top() - _hud.size.y * _toast_label.anchor_top
	_toast_t = 2.0

## Inventaire (touche « inventory ») : MÊME écran qu'en solo (GameData.build_inventory_panel).
## En coop on NE met PAS le jeu en pause (session réseau) — overlay informatif, la partie continue.
func _unhandled_input(event: InputEvent) -> void:
	if shop_open():
		return                        # une seule fenêtre à la fois, comme en solo
	if event.is_action_pressed("inventory"):
		_toggle_inventory()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("map"):
		_toggle_map()
		get_viewport().set_input_as_handled()

func shop_open() -> bool:
	return _merchant != null and _merchant.is_open()

## Ferme le panneau ouvert le plus au-dessus ; vrai s'il y en avait un (Échap / Retour lui reviennent).
func close_overlay() -> bool:
	if _merchant.close():
		return true
	if _inventory_layer != null and is_instance_valid(_inventory_layer):
		_toggle_inventory()
		return true
	if _map_layer != null and is_instance_valid(_map_layer):
		_toggle_map()
		return true
	return false

func _toggle_inventory() -> void:
	if _inventory_layer and is_instance_valid(_inventory_layer):
		_inventory_layer.queue_free()
		_inventory_layer = null
		return
	var lp := _local_player()
	if lp == null or not is_instance_valid(lp):
		return
	_inventory_layer = GameData.build_inventory_panel(lp, _toggle_inventory)
	add_child(_inventory_layer)
	var btn = _inventory_layer.get_meta("close_button", null)
	if btn and is_instance_valid(btn):
		btn.grab_focus()

# ------------------------------------------------------------------ combo d'équipe (réseau)
## Un ennemi meurt (côté hôte) : compte le kill + fait monter le combo d'ÉQUIPE, diffusé.
func _on_enemy_died() -> void:
	if not multiplayer.is_server():
		return
	GameData.stat_add("kills")
	GameData.register_kill()
	# Passif PALADIN « Lumière » : soin à chaque élimination (parité solo). En équipe, chaque
	# Paladin se soigne sur les kills de l'équipe (routé chez son propriétaire).
	for p in get_tree().get_nodes_in_group("players"):
		if p.player_class == GameData.PlayerClass.PALADIN:
			_to_owner(p, "net_heal", [4])
	net_combo.rpc(GameData.combo)

@rpc("authority", "unreliable", "call_remote")
func net_combo(v: int) -> void:
	GameData.combo = v
	GameData._combo_t = GameData.COMBO_WINDOW

@rpc("authority", "reliable", "call_local")
func net_toast(msg: String) -> void:
	_toast(msg)

## Palier de combo d'équipe (tous les 10 kills) : petit soin à TOUTE l'équipe + bandeau.
func _on_combo_milestone(n: int) -> void:
	if not multiplayer.is_server():
		return
	for p in get_tree().get_nodes_in_group("players"):
		_to_owner(p, "net_heal", [4])
	net_toast.rpc("COMBO x%d !" % n)

# ------------------------------------------------------------------ salles / portes (réseau)
## Reconstruit le décor + les portes de la salle (gx,gy) sur TOUS les postes (déterministe).
var _camp: Node2D
@rpc("authority", "reliable", "call_local")
func net_setup_room(gx: int, gy: int) -> void:
	_grid = Vector2i(gx, gy)
	var room := _room_at(_grid)
	if not room.is_empty():
		room["visited"] = true
		_room_type = room.get("type", WorldGenerator.RoomType.NORMAL)
	# Effet de salle : tiré par la graine commune -> même effet au même instant sur tous les postes.
	GameData.rfx.begin(GameData.rfx.of_room(room))
	_room_cleared = false
	_room_populated = false
	_doors_open = false
	_room_hurt = false
	_room_hp = -1
	_door_armed = {}                  # chaque porte se ré-arme quand l'équipe s'en est éloignée
	# Nettoie piliers + portes précédents.
	_merchant.clear()
	if has_merchant(room):
		_merchant.add(GameData.ROOM_SIZE * 0.5)
	_chests.clear()                   # comme en solo : un coffre laissé derrière soi est perdu
	for p in _pillars:
		if is_instance_valid(p): p.queue_free()
	_pillars.clear()
	for dir in _doors:
		if is_instance_valid(_doors[dir].node): _doors[dir].node.queue_free()
	_doors.clear()
	# Piliers de couverture uniquement dans les salles de combat (seedés → identiques partout).
	if _is_combat_type(_room_type):
		var rng := RandomNumberGenerator.new()
		rng.seed = _seed * 131 + gx * 73856093 + gy * 19349663
		var s := GameData.ROOM_SIZE
		for k in (2 + posmod(gx + gy, 3)):
			var c := Vector2(rng.randf_range(s.x * 0.25, s.x * 0.75), rng.randf_range(s.y * 0.3, s.y * 0.7))
			if has_merchant(room) and c.distance_to(s * 0.5) < 240.0:
				continue                  # ni pilier dans l'étal, ni passage bouché autour
			_add_pillar(c, Vector2(90, 90))
	# Portes vers les voisins existants (verrouillées par défaut).
	for dir in [DIR_N, DIR_S, DIR_E, DIR_W]:
		if _room_has_dir(room, dir):
			_add_door(dir)
	# Ambiance : salle maudite = assombrie.
	if _amb:
		var base := Color(0.7, 0.7, 0.8) if GameData.dark_lighting else Color.WHITE
		_amb.color = base.darkened(0.45) if _room_type == WorldGenerator.RoomType.CURSED else base
	# Salle de départ : le même camp qu'en solo (elle était nue, donc prise pour une carte vide).
	if _camp == null:
		_camp = preload("res://scripts/fx/StartCamp.gd").new()
		_camp.position = Vector2(GameData.ROOM_SIZE.x * 0.5, GameData.ROOM_SIZE.y * 0.32)
		_camp.z_index = -5
		add_child(_camp)
	_camp.visible = _room_type == WorldGenerator.RoomType.START
	_update_room_label()
	_refresh_minimap()
	_do_fade_in()

## Marchand : salle de la boutique et « Marchand errant ». Lu dans la carte commune, donc identique partout.
func has_merchant(room: Dictionary) -> bool:
	return int(room.get("type", -1)) == WorldGenerator.RoomType.SHOP or str(room.get("event", "")) == "merchant"

func _add_door(dir: int) -> void:
	var node := Sprite2D.new()
	node.texture = GameData.light_texture()
	node.modulate = Color(0.85, 0.3, 0.3)     # rouge = verrouillée
	node.scale = Vector2(1.3, 1.3)
	node.position = _door_center(dir)
	node.z_index = -2
	add_child(node)
	_doors[dir] = {"node": node, "center": _door_center(dir)}

@rpc("authority", "reliable", "call_local")
func net_open_doors() -> void:
	_doors_open = true
	GameData.rfx.end()                # salle nettoyée : effet dissipé partout
	# Chaque poste juge son propre joueur : « Esquive totale » = première victoire dans une salle de combat
	# du cycle maudit sans avoir perdu de PV (une revisite rouvre les portes sans combat : non comptée).
	var first: bool = not _room_at(_grid).is_empty() and not _room_at(_grid).get("cleared", false)
	if first and _is_combat_type(_room_type) and not _room_hurt and GameData.is_curse_cycle():
		GameData.meta_mark("curse_flawless_room")
	if not _room_at(_grid).is_empty():
		_room_at(_grid)["cleared"] = true   # revisite : ni combat ni effet rejoués, carte à jour partout
	for dir in _doors:
		if is_instance_valid(_doors[dir].node):
			_doors[dir].node.modulate = Color(0.4, 1.0, 0.5)   # vert = ouverte

## Hôte : peuple la salle courante selon son TYPE (repositionne d'abord les joueurs).
func _host_populate_room(entered_dir: int) -> void:
	var i := 0
	for p in get_tree().get_nodes_in_group("players"):
		_to_owner(p, "net_teleport", [_entry_pos(entered_dir, i)])
		i += 1
	var room := _room_at(_grid)
	var already: bool = room.get("cleared", false)
	_room_reward = false
	_room_event = ""
	match _room_type:
		WorldGenerator.RoomType.BOSS:
			if already:
				_finish_room(false)     # boss déjà vaincu (revisite) : porte ouverte, pas de re-combat
			else:
				_spawn_boss()
				_room_populated = true
		WorldGenerator.RoomType.TREASURE, WorldGenerator.RoomType.DEVIL_DEAL:
			if not already:
				_grant_team_relic()
				if _room_type == WorldGenerator.RoomType.TREASURE:
					for k in randi_range(1, 2):
						_place_chest()
			room["cleared"] = true
			_finish_room(false)
		WorldGenerator.RoomType.SHOP:
			if not already:
				for p in get_tree().get_nodes_in_group("players"):
					_to_owner(p, "net_heal", [30])
				net_toast.rpc(GameData.L("room_safe"))
			room["cleared"] = true
			_finish_room(false)
		WorldGenerator.RoomType.START:
			room["cleared"] = true
			_finish_room(false)
		_:
			# NORMAL / CHALLENGE / CURSED : vague de combat.
			if already:
				_finish_room(false)
			else:
				var extra := 2 if _room_type == WorldGenerator.RoomType.CHALLENGE else 0
				var el_bonus := 0.15 if _room_type == WorldGenerator.RoomType.CURSED else 0.0
				_room_reward = _room_type != WorldGenerator.RoomType.NORMAL   # défi/maudit récompensent
				_spawn_wave(extra, el_bonus)
				if _room_type == WorldGenerator.RoomType.NORMAL and randf() < 0.25:
					_place_chest()
				_room_populated = true

## Marque la salle comme terminée : ouvre les portes (sauf salle de boss active) + repos éventuel.
func _finish_room(combat: bool) -> void:
	_room_cleared = true
	_room_populated = true
	if _room_type != WorldGenerator.RoomType.BOSS:
		net_open_doors.rpc()
	if combat:
		GameData.play_sfx("room_clear", -6.0)   # jingle de salle nettoyée
		for p in get_tree().get_nodes_in_group("players"):
			_to_owner(p, "net_heal", [35])       # repos d'équipe après un combat
		if _room_reward:
			_grant_team_relic()
			# Coffres de récompense au centre, comme en solo : un pour le défi, deux pour la salle maudite.
			var n := 2 if _room_type == WorldGenerator.RoomType.CURSED else 1
			for k in n:
				_chests.net_add.rpc(Vector2(GameData.ROOM_SIZE.x * 0.5 + (k - (n - 1) * 0.5) * 200.0, GameData.ROOM_SIZE.y * 0.5), false)
		if _room_event != "":                    # récompense/pacte de l'événement de salle
			_apply_event_reward(_room_event)
			_room_event = ""

## Hôte : pose un coffre au hasard dans la salle, à l'écart des piliers, des portes et des autres coffres.
func _place_chest() -> void:
	var s := GameData.ROOM_SIZE
	var pos := s * 0.5
	for k in 30:
		pos = Vector2(randf_range(250, s.x - 250), randf_range(250, s.y - 250))
		var free := true
		for pl in _pillars:
			free = free and pos.distance_to(pl.position) > 130.0
		for m in _merchant.list:
			free = free and pos.distance_to(m) > 240.0
		for c in _chests.list:
			free = free and pos.distance_to(c.pos) > 200.0
		if free:
			break
	_chests.net_add.rpc(pos, randf() < 0.25)      # un sur quatre est doré, comme en solo

func _grant_team_relic() -> void:
	var id := GameData.random_relic()
	for p in get_tree().get_nodes_in_group("players"):
		_to_owner(p, "net_grant_relic", [id])
	net_toast.rpc("✦ %s" % GameData.relic_name(id))

## Récompense coop d'un événement de salle, appliquée au nettoyage (hôte).
## Pas de structure physique en coop (donjon partagé épuré) : l'effet passe par le canal
## d'équipe existant (relique / soin / or), au plus près de la sémantique solo.
##  - blessing (« Autel béni »)   -> relique d'équipe gratuite
##  - bargain  (« Pacte interdit ») -> relique d'équipe + prix en PV (après le repos)
##  - gilded   (« Salle dorée »)   -> gros butin d'or pour l'équipe
##  - cache    (« Cache secrète ») -> or pour l'équipe
##  - merchant (« Marchand errant ») -> il est là (CoopMerchant) ; soin + un peu d'or en plus
##  - glass    (« Fil du rasoir ») -> or bonus (le danger a déjà été subi dans la vague)
func _apply_event_reward(ev: String) -> void:
	var players := get_tree().get_nodes_in_group("players")
	match ev:
		"blessing":
			_grant_team_relic()
		"bargain":
			_grant_team_relic()
			for p in players:                      # le prix du pacte, payé APRÈS le repos (non létal)
				_to_owner(p, "net_hit", [maxi(1, int(p.max_health * 0.2)), Vector2.ZERO])
		"gilded":                                # la bannière a déjà été affichée à l'entrée
			for p in players: _to_owner(p, "net_add_gold", [randi_range(25, 40)])
		"cache":
			for p in players: _to_owner(p, "net_add_gold", [randi_range(15, 25)])
		"merchant":
			for p in players:
				_to_owner(p, "net_heal", [20])
				_to_owner(p, "net_add_gold", [randi_range(12, 20)])
		"glass":
			for p in players: _to_owner(p, "net_add_gold", [randi_range(18, 30)])

func _spawn_wave(extra: int, elite_bonus: float) -> void:
	var s := GameData.ROOM_SIZE
	var pool := _coop_pool()
	# Événement de salle (variété, seedé -> identique sur tous les postes). Volet COMBAT en coop.
	var ev: String = _room_at(_grid).get("event", "")
	_room_event = ev                         # récompense/pacte appliqué au nettoyage (_finish_room)
	var ev_afx := -1                         # affixe forcé (volatile) : -1 = aucun
	var force_elite := false
	var dmg_scale := 1.0                      # « Fil du rasoir » : ennemis plus dangereux
	match ev:
		"ambush", "dark": extra += 2
		"horde": extra += 4
		"elite_pack": force_elite = true; extra += 2
		"volatile": ev_afx = Enemy.Affix.EXPLOSIVE
	if ev == "lore":
		var lid := "world_%d" % _world_idx
		if not GameData.has_lore(lid): GameData.discover_lore(lid)
	if ev != "" and GameData.event_label(ev) != "":
		net_toast.rpc(GameData.event_label(ev))
	var count := 4 + _n + _world_idx + _depth + extra
	var hp: float = GameData.coop_enemy_hp(_n)
	# Plus on est nombreux, plus les ennemis spéciaux (élites/affixes) sont fréquents.
	var elite_chance: float = min(0.06 + 0.03 * _world_idx + 0.04 * GameData.loop_count + 0.03 * (_n - 1) + elite_bonus, 0.5)
	if GameData.has_ng_mod("elites"):
		elite_chance += 0.15
	var afx_chance: float = min(0.05 + 0.03 * _world_idx + 0.03 * GameData.loop_count + 0.04 * (_n - 1), 0.35)
	for k in count:
		var is_el: bool = (force_elite and k == 0) or (_world_idx >= 1 and randf() < elite_chance)
		var afx := 0
		if ev_afx >= 0 and not is_el:
			afx = ev_afx                  # événement « Air instable » : tous explosifs
		elif not is_el and _world_idx >= 1 and randf() < afx_chance:
			afx = 1 + randi() % 4
		$EnemySpawner.spawn({
			"t": pool[randi() % pool.size()], "id": _enemy_uid,
			"x": randf_range(250, s.x - 250), "y": randf_range(220, s.y * 0.55),
			"el": is_el, "hp": hp, "afx": afx, "dm": dmg_scale,
		})
		_enemy_uid += 1

func _spawn_boss() -> void:
	var b = $BossSpawner.spawn({"w": _world_idx, "x": GameData.ROOM_SIZE.x * 0.5, "y": 340.0, "hp": GameData.coop_boss_hp(_n)})
	if b and b.has_signal("phase_reward"):
		b.phase_reward.connect(func(_p): _team_second_wind())
	if b and b.has_method("start_intro"):
		b.call_deferred("start_intro")   # cinématique d'éveil (invulnérable) — pas de cheese

func _coop_pool() -> Array:
	var pool := [Enemy.Type.CHASER, Enemy.Type.WALKER, Enemy.Type.SHOOTER, Enemy.Type.SLIME]
	if _world_idx >= 1:
		pool += [Enemy.Type.KAMIKAZE, Enemy.Type.SORCERER]
	if _world_idx >= 2:
		pool += [Enemy.Type.NECROMANCER]
	return pool

# ------------------------------------------------------------------ spawn joueurs
func _spawn_players() -> void:
	var s := GameData.ROOM_SIZE
	var i := 0
	for id in NetManager.peers:
		var x: float = s.x * 0.5 + (i - (_n - 1) * 0.5) * 150.0
		$MultiplayerSpawner.spawn({"id": id, "x": x, "y": s.y - 130.0})
		i += 1

func _make_player(data: Dictionary) -> Node:
	var p := PLAYER_SCENE.instantiate()
	p.name = str(data.id)
	p.position = Vector2(data.x, data.y)
	return p

func _make_enemy(data: Dictionary) -> Node:
	var e := ENEMY_SCENE.instantiate()
	e.enemy_type = data.t
	e.elite = data.get("el", false)
	e.hp_scale = data.get("hp", 1.0)
	e.dmg_scale = data.get("dm", 1.0)
	e.affix = data.get("afx", 0)
	e.name = "e%d" % data.id
	e.position = Vector2(data.x, data.y)
	if data.has("h"):                            # salle propriétaire héritée (invocations, P1)
		e.home_room = clampi(int(data.h), 0, 15)
	e.died.connect(func(_p): _on_enemy_died())   # combo d'équipe + stats (résolu côté hôte)
	return e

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

func _make_boss(data: Dictionary) -> Node:
	var b := BOSS_SCENE.instantiate()
	b.world_idx = data.get("w", _world_idx)
	b.hp_scale = data.get("hp", 1.0)
	b.name = "boss"
	b.position = Vector2(data.get("x", GameData.ROOM_SIZE.x * 0.5), data.get("y", 340.0))
	b.died.connect(func(_p): _on_boss_died())
	return b

# ------------------------------------------------------------------ projectiles (hôte)
@rpc("any_peer", "reliable")
func request_projectile(pos: Vector2, dir: Vector2, spd: float, dmg: int, bounces: int, owner_id: int, arrow: bool = false, crit: bool = false, wpn: int = 0) -> void:
	if not multiplayer.is_server():
		return
	# Anti-triche (Phase 3) : détecte les valeurs forgées (hors plage) et l'usurpation
	# d'attribution (un client ne peut tirer qu'EN SON PROPRE NOM). On corrige + on journalise,
	# on NE sanctionne PAS. Les clampf/clampi ci-dessous restent la barrière dure.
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

func spawn_enemy_at(type: int, pos: Vector2, home_room: int = -9999) -> void:
	if not multiplayer.is_server():
		return
	_enemy_uid += 1
	var d := {"t": type, "id": 100000 + _enemy_uid, "x": pos.x, "y": pos.y}
	if home_room != -9999:
		d["h"] = home_room   # salle propriétaire de l'invocateur (cf. Enemy._spawn_sibling)
	$EnemySpawner.spawn(d)

## Zone dangereuse TÉLÉGRAPHIÉE d'un boss (mécanique signature). L'hôte diffuse le visuel à
## tous les postes puis, après le délai, applique les dégâts aux joueurs dans le rayon
## (routés chez leur propriétaire). Esquivable : la fenêtre d'alerte est la même partout.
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

## Affixe EXPLOSIF (coop) : détonation host-autoritaire. Blesse les joueurs debout dans
## le rayon (dégâts routés chez leur propriétaire) et diffuse l'éclat sur tous les postes.
func explosion_hit(pos: Vector2, radius: float, dmg: int) -> void:
	if not multiplayer.is_server():
		return
	for p in get_tree().get_nodes_in_group("players"):
		if p.is_downed:
			continue
		if p.global_position.distance_to(pos) < radius:
			_to_owner(p, "net_hit", [dmg, (p.global_position - pos).normalized() * 300.0, p.HIT_ZONE, p.global_position.distance_to(pos)])
	net_explosion_fx.rpc(pos, radius)

@rpc("authority", "reliable", "call_local")
func net_explosion_fx(pos: Vector2, radius: float = 120.0) -> void:
	# (PB4) même animation que le solo (éclair, anneau au rayon des dégâts, éclats, brûlure) sur
	# CHAQUE poste : l'hôte décide de la détonation, l'RPC la rejoue partout au même endroit.
	preload("res://scripts/fx/BombFx.gd").explode(self, pos, radius, "volatile")

# ------------------------------------------------------------------ boucle hôte
func _physics_process(delta: float) -> void:
	_update_boss_bar()
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	var players := get_tree().get_nodes_in_group("players")
	var enemies := get_tree().get_nodes_in_group("enemies")
	# Mêlée de tous les joueurs (crit tiré une fois par joueur/frame).
	for p in players:
		if not p.is_attacking:
			continue
		# Coup résolu par le PROPRIÉTAIRE (passifs de classe + reliques + présages inclus),
		# synchronisé via _net_sync -> parité totale avec le solo. L'hôte applique tel quel.
		var crit: bool = p.swing_crit
		var mdmg: int = p.swing_dmg
		var aid: int = str(p.name).to_int() * 100000 + p.attack_id
		for e in enemies:
			var dir: Vector2 = (e.global_position - p.global_position).normalized()
			e.try_melee_hit(p.melee_rect, mdmg, aid, dir * 300.0, crit)
	# Projectiles ennemis -> joueurs.
	for proj in $Projectiles.get_children():
		if not (proj is Area2D):     # garde : ignore tout non-projectile (ex. effets)
			continue
		if proj.from_player:
			continue
		for p in players:
			if p.is_downed:
				continue
			if p.global_position.distance_to(proj.global_position) < 30.0:
				_to_owner(p, "net_hit", [proj.damage, proj.direction * 250.0])
				proj.on_hit()
				break
	# Projectiles joueur -> ennemis (+ tir ami).
	for proj in $Projectiles.get_children():
		if not (proj is Area2D):     # garde : ignore tout non-projectile (ex. effets)
			continue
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
		if not consumed and NetManager.friendly_fire:
			for p in players:
				if str(p.name).to_int() == proj.owner_id or p.is_downed:
					continue
				if p.global_position.distance_to(proj.global_position) < 30.0:
					_to_owner(p, "net_hit", [proj.damage, proj.direction * 250.0])
					proj.on_hit()
					break

	# À terre / réanimation / défaite.
	var up: Array = []
	var down: Array = []
	for p in players:
		if p.is_downed: down.append(p)
		else: up.append(p)
	if not _ending and not _won and players.size() > 0 and up.is_empty():
		net_game_over.rpc()
	for d in down:
		var key := str(d.name)
		var reviver = null
		for u in up:
			if u.global_position.distance_to(d.global_position) < 100.0:
				reviver = u
				break
		if reviver:
			_revive[key] = _revive.get(key, 0.0) + delta
			if _revive[key] >= 2.0:
				_revive.erase(key)
				_to_owner(d, "net_revive", [])
		else:
			_revive.erase(key)

	# --- Progression : salle de combat nettoyée -> ouverture des portes -> exploration ---
	if _room_type != WorldGenerator.RoomType.BOSS:
		if _room_populated and not _room_cleared and _is_combat_type(_room_type) and enemies.is_empty():
			_depth += 1
			_finish_room(true)
		# Portes ouvertes : quand TOUS les joueurs debout sont à une même porte -> on y va ensemble.
		# Armement : après une entrée (ou au départ), les joueurs apparaissent PRÈS d'une porte (entrée à
		# ~90-110 px, départ à ~80 px de la porte sud) ; sans armement, une salle sûre aux portes déjà
		# ouvertes renvoyait aussitôt toute l'équipe (ping-pong / salle de départ sautée). La porte ne
		# s'arme qu'une fois TOUS les joueurs debout éloignés d'ELLE (les autres portes restent libres).
		if _doors_open and up.size() > 0:
			for dir in _doors:
				if _door_armed.get(dir, false):
					continue
				var clear := true
				for p in up:
					if p.global_position.distance_to(_doors[dir].center) <= DOOR_ARM_DIST:
						clear = false
				_door_armed[dir] = clear
		if _doors_open and up.size() > 0:
			for dir in _doors:
				if not _door_armed.get(dir, false):
					continue                  # pas encore armée : l'équipe vient d'arriver à côté
				var center: Vector2 = _doors[dir].center
				var all_at := true
				for p in up:
					if p.global_position.distance_to(center) > 130.0:
						all_at = false
						break
				if all_at:
					_go_through_door(dir)
					break

## Transition vers la salle voisine (dir), tous ensemble.
func _go_through_door(dir: int) -> void:
	var ng := _grid + _dir_delta(dir)
	if _room_at(ng).is_empty():
		return
	net_setup_room.rpc(ng.x, ng.y)
	_host_populate_room(dir)

func _on_boss_died() -> void:
	if not multiplayer.is_server():
		return
	var room := _room_at(_grid)
	room["cleared"] = true
	if not _won and not _ending:
		_won = true
		net_win.rpc()

func _update_boss_bar() -> void:
	# (PB8) barre de boss dessinée par GameHud (même rendu qu'en solo) ; l'ancienne reste masquée.
	if _boss_bar:
		_boss_bar.visible = false
	if _hud == null:
		return
	var boss := _enemies.get_node_or_null("boss")
	if boss and is_instance_valid(boss) and _room_type == WorldGenerator.RoomType.BOSS:
		_hud.set_boss({"name": str(boss.get("boss_name")) if boss.get("boss_name") != null else "", "hp": int(boss.health),
			"max": int(boss.max_health), "phase": _boss_phase_of(boss),
			"enraged": bool(boss.get("_enraged")), "form": boss.form, "forms": boss.form_count()})
	else:
		_hud.set_boss({})

# ------------------------------------------------------------------ fin de partie (réseau)
@rpc("authority", "reliable", "call_local")
func net_win() -> void:
	_won = true
	if _win_label:
		_win_label.add_theme_color_override("font_color", Color(0.4, 1, 0.5))
		_win_label.text = GameData.L("coop_victory")
		_win_label.visible = true
	GameData.play_music("res://assets/sounds/victory_music.ogg", "", false)
	# Récompense méta locale (chaque poste engrange sur sa propre progression).
	GameData.meta_gold += GameData.coop_win_gold()
	GameData.save_meta()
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
	GameData.save_meta()
	var d := {"stage": "camp", "seed": 0, "loop": next, "difficulty": int(GameData.difficulty), "mode": NetManager.coop_mode}
	for p in get_tree().get_nodes_in_group("players"):
		if p.is_multiplayer_authority():
			var l: Dictionary = p.loadout()
			for k in l:
				d["player_" + k] = l[k]
	GameData.save_coop_point(GameData.RUN_SAVE.sanitize(d))

# ------------------------------------------------------------------ utilitaires réseau
func _to_owner(node: Node, method: String, arg_array: Array) -> void:
	var owner := str(node.name).to_int()
	if owner == multiplayer.get_unique_id():
		node.callv(method, arg_array)
	else:
		node.rpc_id.callv([owner, method] + arg_array)

func _on_peer_dropped(id: int) -> void:
	if not multiplayer.is_server():
		return
	_revive.erase(str(id))
	var node := _players.get_node_or_null(str(id))
	if node:
		node.queue_free()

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

# ------------------------------------------------------------------ HUD : équipiers (PB8)
## Équipiers du joueur local pour le HUD : nom (lobby), classe, PV, à terre, connexion et latence
## (hôte : aller-retour ENet de chaque client ; client : sa liaison à l'hôte).
func _hud_mates(lp: Node) -> Array:
	var out: Array = []
	var connected_ids: Array = Array(multiplayer.get_peers()) + [multiplayer.get_unique_id()]
	for p in get_tree().get_nodes_in_group("players"):
		if p == lp or not is_instance_valid(p):
			continue
		var id := str(p.name).to_int()
		var info: Dictionary = NetManager.peers.get(id, {})
		var m := {"name": str(info.get("name", "J%d" % id)), "class": int(info.get("class", p.get("player_class"))),
			"hp": int(p.health), "max": int(p.max_health), "downed": bool(p.is_downed),
			"connected": id in connected_ids}
		var ping := _peer_ping(id)
		if ping >= 0:
			m["ping"] = ping
		out.append(m)
	return out

func _peer_ping(id: int) -> int:
	var mp := multiplayer.multiplayer_peer
	if not (mp is ENetMultiplayerPeer):
		return -1
	var target := id if multiplayer.is_server() else (1 if id == 1 else -1)
	if target < 0:
		return -1
	var pp: ENetPacketPeer = (mp as ENetMultiplayerPeer).get_peer(target)
	if pp == null:
		return -1
	return int(pp.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))

## Phase du boss lisible sur TOUS les postes : `phase` n'est calculée que chez l'hôte (take_damage) ;
## les PV, eux, sont répliqués et les seuils sont fixes (2/3 et 1/3) -> même phase partout.
func _boss_phase_of(boss: Node) -> int:
	if boss.form_count() > 1:
		return int(boss.form)
	var mx := maxf(1.0, float(boss.max_health))
	var by_hp := 1 + (1 if float(boss.health) < mx * 2.0 / 3.0 else 0) + (1 if float(boss.health) < mx / 3.0 else 0)
	var ph = boss.get("phase")
	return maxi(by_hp, int(ph) if ph != null else 1)

## Second souffle d'équipe à chaque changement de phase du boss (hôte).
func _team_second_wind() -> void:
	for p in get_tree().get_nodes_in_group("players"):
		if not p.is_downed:
			_to_owner(p, "net_heal", [25])
