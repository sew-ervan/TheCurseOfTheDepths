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
var _no_spin := false            # trait orienté (laser, perceur) : ne tournoie pas
var _base_scale := Vector2.ONE   # échelle de repos de l'orbe (pour la pulsation)

func setup(pos: Vector2, dir: Vector2, spd: float, dmg: int, player_owned: bool) -> void:
	global_position = pos
	direction = dir.normalized()
	speed = spd
	damage = dmg
	from_player = player_owned

## Lueur portée par le tir dans le donjon sombre (OG, profils Élevé et Ultra ; nombre borné).
func _glow_shot(col: Color) -> void:
	if GameData.next_active or not GameData.dynamic_lights or get_tree().get_node_count_in_group("shot_light") >= GameData.shot_lights:
		return
	var l := PointLight2D.new()
	l.add_to_group("shot_light")
	l.texture = GameData.light_texture()
	l.texture_scale = 0.7
	l.energy = 0.9
	l.color = Color(col.r, col.g, col.b)
	add_child(l)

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
			# Orbe procédurale : forme nette et magique (plus le vieux « cercle » du spritesheet).
			# Joueur = orbe arcanique à 8 branches ; ennemi = mote d'ombre à pointes irrégulières.
			spr.hframes = 1
			spr.vframes = 1
			spr.frame = 0
			if from_player:
				spr.texture = GameData.magic_mote_texture()
				spr.scale = Vector2(0.62, 0.62)
				if is_poison:
					spr.modulate = Color(0.55, 1.0, 0.5)
				elif crit:
					spr.modulate = Color(1.0, 0.72, 0.28)   # critique : orbe doré
				else:
					spr.modulate = Color(0.6, 0.78, 1.0)    # arcane bleu
			else:
				spr.texture = GameData.enemy_bolt_texture()
				spr.scale = Vector2(0.62, 0.62)
				spr.modulate = Color(0.55, 1.0, 0.45) if is_poison else Color(1.0, 0.42, 0.34)
			match int(get_meta("wpn", 0)) if from_player else 0:
				1:   # tromblon : grenaille incandescente
					spr.scale = Vector2(0.34, 0.34)
					if not crit:
						spr.modulate = Color(1.0, 0.6, 0.25)
				2:   # sceptre laser : trait fin
					spr.scale = Vector2(1.5, 0.2)
					if not crit:
						spr.modulate = Color(1.0, 0.25, 0.35)
					_no_spin = true
				3:   # boomerang
					spr.scale = Vector2(0.95, 0.4)
					if not crit:
						spr.modulate = Color(0.95, 0.75, 0.4)
				4:   # perceur : lance d'énergie
					spr.scale = Vector2(1.25, 0.36)
					if not crit:
						spr.modulate = Color(0.35, 1.0, 0.8)
					_no_spin = true
				7:   # arc du Néant : trait de vide
					spr.scale = Vector2(1.1, 0.3)
					spr.modulate = Color(0.72, 0.4, 1.0)
					_no_spin = true
				8:   # sceptre stellaire
					spr.scale = Vector2(0.5, 0.5)
					spr.modulate = Color(1.0, 0.9, 0.5)
				9:   # onde maudite
					spr.scale = Vector2(0.6, 1.3)
					spr.modulate = Color(1.0, 0.25, 0.4)
					_no_spin = true
			_base_scale = spr.scale
			_spawn_trail(spr.modulate)
			_glow_shot(spr.modulate)
	rotation = direction.angle()
	_coop = NetManager.active
	_net_pos = global_position

func _process(delta: float) -> void:
	# La flèche est un sprite fixe orienté par la rotation : pas d'animation d'orbe.
	if arrow:
		return
	# Orbe procédurale : rotation lente + pulsation d'échelle (vit sans spritesheet).
	var spr := $Sprite as Sprite2D
	if spr == null:
		return
	_anim_t += delta
	if not _no_spin:
		spr.rotation += delta * 6.0
	var pulse := 1.0 + sin(_anim_t * 11.0) * 0.12
	spr.scale = _base_scale * pulse

## Traînée lumineuse derrière l'orbe (particules en coordonnées monde = vraie traînée qui reste).
func _spawn_trail(col: Color) -> void:
	var amt := int(6 * GameData.particle_scale())
	if amt <= 0:
		return
	var tr := CPUParticles2D.new()
	tr.amount = amt
	tr.lifetime = 0.28
	tr.local_coords = false            # les particules restent en place -> vraie traînée
	tr.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	tr.emission_sphere_radius = 3.0
	tr.direction = Vector2.ZERO
	tr.spread = 0.0
	tr.initial_velocity_min = 0.0
	tr.initial_velocity_max = 0.0
	tr.scale_amount_min = 1.0
	tr.scale_amount_max = 2.2
	tr.color = Color(col.r, col.g, col.b, 0.5)
	tr.z_index = 25
	tr.name = "Trail"
	add_child(tr)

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

## Une cible n'est touchée qu'UNE fois par le même tir. (Avant : un trait perforant infligeait ses
## dégâts à CHAQUE image passée dans la cible — une vingtaine de fois sur un boss.)
var _hit_ids := {}
func can_hit(target: Object) -> bool:
	var id := target.get_instance_id()
	if _hit_ids.has(id):
		return false
	_hit_ids[id] = true
	return true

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
	GameData.free_when_done(p)
	parent.call_deferred("add_child", p)
