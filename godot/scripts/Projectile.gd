extends Area2D
## Projectile (joueur ou ennemi). Portage de src/Projectile.cpp.
## Area2D pour détecter les collisions ; se détruit hors de la salle ou au bout
## de sa durée de vie.

var direction: Vector2 = Vector2.RIGHT
var speed: float = 400.0
var damage: int = 10
var from_player: bool = true
var lifetime: float = 3.0
var piercing: bool = false
var bounces_left: int = 0
var is_poison: bool = false
var arrow: bool = false           # visuel flèche (tirs d'arc) au lieu de l'orbe
var crit: bool = false            # coup critique (feedback à l'impact)
var owner_id: int = 0            # peer id du tireur (tir ami : ne pas se toucher soi-même)

# --- Réseau (coop) : hôte simule, clients interpolent ---
var _coop := false
var _net_pos := Vector2.ZERO

# Textures SFML d'origine (spritesheet d'orbes 7×3, cellules 96×93).
const TEX_PLAYER := preload("res://assets/textures/proj.png")
const TEX_ENEMY := preload("res://assets/textures/enemy_proj.png")
# Frames de vol (1re rangée = l'orbe qui tournoie) ; les rangées 2-3 sont des impacts.
const FLIGHT_FRAMES := [0, 1, 2, 3, 4]
var _anim_t := 0.0
var _fi := 0

func setup(pos: Vector2, dir: Vector2, spd: float, dmg: int, player_owned: bool) -> void:
	global_position = pos
	direction = dir.normalized()
	speed = spd
	damage = dmg
	from_player = player_owned

func _ready() -> void:
	# Reprend le spritesheet SFML : orbe bleu pour le joueur, teinté rouge pour l'ennemi
	# (vert pour le poison). On n'affiche qu'UNE cellule (frame) et on l'anime.
	var spr := $Sprite as Sprite2D
	if spr:
		if arrow:
			# Flèche : texture dédiée, blend NORMAL (pas additif = pas de halo), 1 frame.
			spr.texture = GameData.arrow_texture()
			spr.hframes = 1
			spr.vframes = 1
			spr.frame = 0
			spr.material = null
			spr.scale = Vector2(0.85, 0.85)
			spr.modulate = Color.WHITE
		else:
			spr.texture = TEX_ENEMY if not from_player else TEX_PLAYER
			spr.frame = FLIGHT_FRAMES[0]
			if is_poison:
				spr.modulate = Color(0.5, 0.95, 0.4)
			elif not from_player:
				spr.modulate = Color(1.0, 0.55, 0.45)
			else:
				spr.modulate = Color.WHITE   # orbe bleu natif du spritesheet
	rotation = direction.angle()
	_coop = NetManager.active
	_net_pos = global_position

func _process(delta: float) -> void:
	# La flèche est un sprite fixe orienté par la rotation : pas d'animation d'orbe.
	if arrow:
		return
	# Animation de vol (visuelle, tourne aussi côté clients coop).
	var spr := $Sprite as Sprite2D
	if spr == null:
		return
	_anim_t += delta
	if _anim_t >= 0.06:
		_anim_t = 0.0
		_fi = (_fi + 1) % FLIGHT_FRAMES.size()
		spr.frame = FLIGHT_FRAMES[_fi]

func _physics_process(delta: float) -> void:
	# Client coop : visuel seul, on interpole vers la position diffusée par l'hôte.
	if _coop and not is_multiplayer_authority():
		global_position = global_position.lerp(_net_pos, 0.4)
		return

	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return
	var step := direction * speed * delta
	var next := global_position + step
	# Collision avec les MURS (StaticBody2D layer 2, incl. grilles fermées) : arrêt net,
	# ou rebond axe par axe pour un projectile rebondissant (boomerang).
	if _wall_at(next):
		if bounces_left > 0:
			var bx := _wall_at(global_position + Vector2(step.x, 0.0))
			var by := _wall_at(global_position + Vector2(0.0, step.y))
			if bx: direction.x = -direction.x
			if by: direction.y = -direction.y
			if not bx and not by: direction = -direction    # coin
			bounces_left -= 1
			rotation = direction.angle()
		else:
			_spawn_impact()
			queue_free()
			return
	else:
		global_position = next

	# Filet de sécurité : projectile échappé par une ouverture de porte -> libère hors salle.
	var m := GameData.WALL_MARGIN
	var s := GameData.ROOM_SIZE
	var ox := GameData.room_index_at(global_position.x) * GameData.room_stride()
	if bounces_left <= 0 and (global_position.x < ox + m - 30 or global_position.x > ox + s.x - m + 30 \
			or global_position.y < m - 30 or global_position.y > s.y - m + 30):
		queue_free()
		return

	# Hôte coop : diffuse la position aux clients.
	if _coop:
		_proj_sync.rpc(global_position)

## Vrai si un mur (StaticBody2D sur le layer 2) est présent au point donné.
func _wall_at(pos: Vector2) -> bool:
	var space := get_world_2d().direct_space_state
	if space == null:
		return false
	var params := PhysicsPointQueryParameters2D.new()
	params.position = pos
	params.collision_mask = 2
	params.collide_with_bodies = true
	params.collide_with_areas = false
	return not space.intersect_point(params, 1).is_empty()

@rpc("authority", "unreliable_ordered", "call_remote")
func _proj_sync(pos: Vector2) -> void:
	_net_pos = pos

## Appelé par la cible touchée (résolveur : Room en solo, CoopWorld en coop).
func on_hit() -> void:
	_spawn_impact()
	if not piercing:
		queue_free()

## Petite gerbe d'étincelles à l'impact (mur ou cible) — feel des tirs. Couleur = type de tir.
func _spawn_impact() -> void:
	var container := get_parent()
	if container == null:
		return
	# IMPORTANT : ne PAS ajouter au conteneur de projectiles — les boucles de combat itèrent
	# ses enfants comme des projectiles (accès à .from_player). On dépose l'effet dans le
	# monde/la salle (le parent du conteneur).
	var parent: Node = container.get_parent() if container.get_parent() != null else container
	var col := Color(0.6, 0.8, 1.0)
	if is_poison:
		col = Color(0.5, 0.95, 0.4)
	elif not from_player:
		col = Color(1.0, 0.55, 0.45)
	if crit:
		col = Color(1.0, 0.6, 0.2)
	var p := CPUParticles2D.new()
	p.position = global_position
	p.one_shot = true
	p.emitting = true
	p.amount = maxi(3, int(9 * GameData.particle_scale()))
	p.lifetime = 0.28
	p.explosiveness = 1.0
	p.spread = 180.0
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 170.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.0
	p.color = col
	p.z_index = 30
	p.finished.connect(p.queue_free)
	parent.call_deferred("add_child", p)
