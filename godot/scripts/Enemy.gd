extends CharacterBody2D
class_name Enemy
## Ennemi. Portage de src/Enemy.{h,cpp}.
## Un seul script pilote tous les types via `enemy_type`.

signal died(pos: Vector2)

enum Type { WALKER, CHASER, SHOOTER, KAMIKAZE, SLIME, SMALL_SLIME, NECROMANCER, SORCERER }

const PROJECTILE_SCENE := preload("res://scenes/Projectile.tscn")
const ENEMY_SCENE := preload("res://scenes/enemies/Enemy.tscn")

## Affixes : traits aléatoires qui varient les combats et haussent la difficulté.
enum Affix { NONE, SWIFT, EXPLOSIVE, VAMPIRIC, SHIELDED }
const AFFIX_BLAST_R := 120.0   # rayon de la détonation des ennemis explosifs (dégâts = cercle affiché)

## Profil comportemental (IA) par type d'ennemi. Les profils sont générés HORS LIGNE par
## l'outil Go (tools/ai) -> assets/data/ai_profiles.json, puis consommés par AIBrain à
## l'exécution (sélection d'attaque Utility-AI + mémoire anti-répétition).
## Seuls les types au répertoire d'attaques varié sont pilotés par l'IA ; KAMIKAZE et les
## SLIME gardent leur identité codée en dur (rush explosif / sauts) -> pas d'IA identique.
const ENEMY_PROFILE_NAMES := {
	Type.WALKER: "goblin",       # mêlée + ruée occasionnelle
	Type.CHASER: "skeleton",     # mêlée + jet d'os à distance
	Type.SHOOTER: "shooter",     # flèche / flèche lourde / repositionnement
	Type.NECROMANCER: "necromancer", # éclair sombre / invocation / téléport
	Type.SORCERER: "sorcerer",   # boule de feu / zone de feu / nova
}

@export var enemy_type: int = Type.CHASER
@export var elite: bool = false      # version renforcée (salles maudites, etc.)
@export var hp_scale: float = 1.0    # coop : PV mis à l'échelle du nombre de joueurs
@export var dmg_scale: float = 1.0   # coop : dégâts mis à l'échelle (événement « Fil du rasoir »)
@export var affix: int = Affix.NONE  # trait spécial (véloce / explosif / vampirique / blindé)
var _shield := 0                     # SHIELDED : coups absorbés restants

var max_health: int = 30
var health: int = 30
var speed: float = 80.0
var damage: int = 10
var target: Node2D = null            # le joueur (fixé par la Room)
var projectile_parent: Node = null
# Salle PROPRIÉTAIRE (index horizontal). Capturée au spawn, où la position est toujours valide.
# Le confinement (_clamp_to_room) vise TOUJOURS cette salle, jamais la bande où le x courant a
# glissé : sans ça, un ennemi poussé à x<0 (téléport/invocation près du mur) était « clampé »
# dans une salle fantôme hors écran, inatteignable -> la salle ne se vidait jamais (softlock).
# -9999 = non défini (sera déduit de la position de spawn, ou hérité de l'invocateur).
var home_room: int = -9999

var _base_tint := Color.WHITE
var _melee_seen := {}                # attaquant -> dernier coup reçu (anti multi-touche)
var _hurt_flash := 0.0
var _squash_t := 0.0                 # pop d'échelle bref quand l'ennemi est touché (feel)
var _attack_cd := 0.0
var _state_t := 0.0                  # timer polyvalent (Slime/Kamikaze)
var _wander_dir := Vector2.RIGHT
var _wander_t := 0.0
var _anim_t := 0.0
var _frame := 0
var _frame_count := 1
var _scale := 2.0
# Télégraphe d'attaque : temps de préparation avant un tir (le joueur peut réagir).
var _telegraph_t := 0.0
var _tel_pos := Vector2.ZERO
var _tel_spd := 0.0
var _tel_poison := false
var _vamp_cd := 0.0                  # VAMPIRIC en coop : cadence le vol de vie au contact

# --- IA runtime (voir ENEMY_PROFILE_NAMES / AIBrain) ---
var _ai_profile := ""                # nom du profil comportemental (vide = logique héritée)
var _ai_cd := {}                     # recharges par attaque (mises à jour par AIBrain)
var _ai_mem := []                    # mémoire court-terme (évite de répéter la même attaque)
var _lunge_t := 0.0                  # ruée/charge en cours (action IA "charge"/dash)
var _lunge_dir := Vector2.ZERO
var _tel_kind := "single"            # tir télégraphié : "single" (visé) | "ring" (gerbe radiale)
var _attack_anim_t := 0.0            # fenêtre d'animation d'attaque (cast / frappe) — pilote l'anim dessinée
var _flank_side := (1.0 if randf() < 0.5 else -1.0)   # côté de contournement (comportement par famille)
var _flee_t := 0.0                   # fuite brève quand l'ennemi est acculé (PV bas)

# --- Réseau (coop) : hôte-autoritaire, clients interpolent ---
var _coop := false
var _net_pos := Vector2.ZERO
var _net_health := 1

@onready var _sprite: Sprite2D = $Sprite
var _eanim: AnimatedSprite2D          # vraie anim dessinée (monstre distinct) selon le type
var _eanim_prev := Vector2.ZERO
var _eanim_factor := 0.45             # taille écran selon la cellule du pack (150px -> ~0.45)

func _ready() -> void:
	_configure_type()
	add_to_group("enemies")
	# Salle propriétaire : déduite de la position de spawn (toujours dans une vraie salle), sauf
	# si un invocateur l'a déjà fixée. maxi(0,…) protège d'un spawn décalé juste hors du mur.
	if home_room == -9999:
		home_room = maxi(0, GameData.room_index_at(global_position.x))
	_coop = NetManager.active
	_net_pos = global_position
	_net_health = health

## Chemin de texture dédié s'il existe, sinon repli (comme les classes joueur).
## Déposer sorcerer.png / necromancer.png dans assets/textures/ pour un visuel propre.
func _tex_or(preferred: String, fallback: String) -> String:
	return preferred if ResourceLoader.exists(preferred) else fallback

func _configure_type() -> void:
	var tex_path := "res://assets/textures/chaser.png"
	_scale = 2.0
	# P5 — résistance des monstres : PV de base relevés (avant, les monstres ordinaires mouraient
	# en ~0,3-0,5 s à tous les mondes, quasi one-shot). Hausse modérée (le flux de nettoyage reste
	# rapide) ; la montée par monde est renforcée plus bas (0,3→0,42/monde).
	match enemy_type:
		Type.WALKER:
			max_health = 72; speed = 72.0; damage = 10; tex_path = "res://assets/textures/walker.png"
		Type.CHASER:
			max_health = 58; speed = 112.0; damage = 13; tex_path = "res://assets/textures/chaser.png"
		Type.SHOOTER:
			max_health = 50; speed = 52.0; damage = 10; tex_path = "res://assets/textures/shooter.png"
		Type.KAMIKAZE:
			max_health = 26; speed = 180.0; damage = 34; tex_path = "res://assets/textures/chaser.png"
			_base_tint = Color(1.0, 0.47, 0.47)
		Type.SLIME:
			max_health = 108; speed = 42.0; damage = 10; tex_path = "res://assets/textures/chaser.png"; _scale = 2.8
		Type.SMALL_SLIME:
			max_health = 34; speed = 82.0; damage = 6; tex_path = "res://assets/textures/chaser.png"; _scale = 1.4
		Type.NECROMANCER:
			max_health = 140; speed = 32.0; damage = 14
			tex_path = _tex_or("res://assets/textures/necromancer.png", "res://assets/textures/shooter.png")
			_base_tint = Color(0.85, 1.0, 0.85)   # léger (l'anim dessinée porte déjà la couleur toxique)
		Type.SORCERER:
			max_health = 85; speed = 60.0; damage = 14
			tex_path = _tex_or("res://assets/textures/sorcerer.png", "res://assets/textures/shooter.png")
			_base_tint = Color(1.0, 0.92, 0.82)   # léger (l'anim dessinée porte déjà la couleur de feu)
	# Difficulté + boucle NG+. P5 : la RÉSISTANCE (PV) monte un peu plus vite par monde (0,42) que
	# les DÉGÂTS (0,3 inchangé) — les monstres tardifs tiennent mieux face à un joueur bien équipé,
	# sans alourdir les dégâts subis (lié à un autre réglage). difficulty_mult : easy .75 / hard 1.4.
	var hp_mult := GameData.difficulty_mult() * GameData.enemy_hp_curve(GameData.loop_count)
	var dmg_mult := GameData.difficulty_mult() * GameData.enemy_dmg_curve(GameData.loop_count)
	max_health = int(max_health * hp_mult)
	damage = int(damage * dmg_mult)
	# Effet de salle en cours (RoomFx) : résistance / dégâts / vitesse des ennemis qui y apparaissent.
	max_health = int(max_health * GameData.rfx.mul("e_hp"))
	damage = int(round(damage * GameData.rfx.mul("e_dmg")))
	speed *= GameData.rfx.mul("e_speed")
	# Événement coop « Fil du rasoir » : ennemis plus dangereux (parité avec le solo +40 %).
	if dmg_scale != 1.0:
		damage = maxi(1, int(damage * dmg_scale))
	# Modificateurs NG+ (cumulatifs par palier).
	if GameData.has_ng_mod("swift"):
		speed *= 1.15
	if GameData.has_ng_mod("tough"):
		max_health = int(max_health * 1.2)
	# Élite : plus costaud, plus rapide, plus gros, teinté rouge + aura.
	if elite:
		max_health = int(max_health * 2.2)
		damage = int(damage * 1.5)
		speed *= 1.15
		_scale *= 1.3
		# On rehausse la teinte de base vers le rouge/or sans écraser un type déjà coloré.
		_base_tint = _base_tint.lerp(Color(1.0, 0.4, 0.3), 0.6)
		_add_elite_aura()
	# Coop : renforce les PV selon le nombre de joueurs (fixé par SharedWorld au spawn).
	if hp_scale != 1.0:
		max_health = maxi(1, int(max_health * hp_scale))
	# Affixe : effet + halo coloré distinctif.
	match affix:
		Affix.SWIFT:
			speed *= 1.6
			_add_affix_aura(Color(1.0, 0.85, 0.2, 0.5))
		Affix.SHIELDED:
			_shield = 3
			_add_affix_aura(Color(0.35, 0.7, 1.0, 0.5))
		Affix.EXPLOSIVE:
			_add_affix_aura(Color(1.0, 0.5, 0.15, 0.5))
		Affix.VAMPIRIC:
			_add_affix_aura(Color(0.85, 0.12, 0.35, 0.5))
	health = max_health

	# La forme de collision (murs) suit la taille de l'ennemi : sans ça un gros
	# slime (×2.8) garde le rayon de base et traverse les murs. On n'échelonne
	# que vers le HAUT (les petits ennemis gardent au moins le rayon de base).
	if has_node("Collision"):
		var f := maxf(1.0, _scale / 2.0)
		$Collision.scale = Vector2(f, f)

	var tex := load(tex_path) as Texture2D
	if tex:
		_sprite.texture = tex
		_sprite.scale = Vector2(_scale, _scale)
		_sprite.modulate = _base_tint
		var sz := tex.get_size()
		_frame_count = int(sz.x / sz.y) if (sz.y > 0 and sz.x > sz.y) else 1
		_frame_count = max(1, _frame_count)
		_sprite.hframes = _frame_count
		# VRAIE normal map : relief par pixel sous la lumière des torches.
		GameData.apply_normal_map(_sprite, tex_path)
	_ai_profile = ENEMY_PROFILE_NAMES.get(enemy_type, "")
	_setup_enemy_anim()

## Jeu d'animations dessinées par type (monstres distincts, Monsters Creatures Fantasy CC0).
func _char_set_for_type() -> String:
	match enemy_type:
		Type.WALKER:      return "goblin"      # gobelin mêlée
		Type.CHASER:      return "skeleton"    # squelette rapide
		Type.KAMIKAZE:    return "flying_eye"  # œil volant explosif
		Type.SLIME:       return "mushroom"    # champignon (gros)
		Type.SMALL_SLIME: return "mushroom"    # champignon (petit)
		Type.SHOOTER:     return "skeleton"    # archer squelette
		Type.SORCERER:    return "sorcerer"    # mage de feu (recolor dessiné du Wizard Pack)
		Type.NECROMANCER: return "necromancer" # nécromancien toxique (recolor dessiné)
	return ""

func _setup_enemy_anim() -> void:
	if not GameData.hd_characters:
		return
	var set_name := _char_set_for_type()
	if set_name == "" or not GameData.has_char_set(set_name):
		return
	var frames := GameData.build_char_frames(set_name)
	if frames == null:
		return
	# Les casters (recolors du Wizard Pack) ont une grande cellule (231x190) : facteur réduit
	# pour une stature comparable aux monstres (cellule 150).
	if set_name == "sorcerer" or set_name == "necromancer":
		_eanim_factor = 0.34
	_eanim = AnimatedSprite2D.new()
	_eanim.name = "HDAnim"
	_eanim.sprite_frames = frames
	_eanim.z_index = _sprite.z_index
	_eanim.animation = "idle"
	_eanim.play("idle")
	add_child(_eanim)
	_sprite.visible = false            # conservé pour la logique, masqué visuellement
	_eanim_prev = global_position

## Une aura est une lueur, pas une surface : éclairée par la torche, elle virait à l'aplat saturé.
static var _unlit_mat: CanvasItemMaterial = null
static func _unlit() -> CanvasItemMaterial:
	if _unlit_mat == null:
		_unlit_mat = CanvasItemMaterial.new()
		_unlit_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _unlit_mat

## Halo coloré derrière l'ennemi pour signaler un affixe (couleur = type d'affixe).
func _add_affix_aura(col: Color) -> void:
	var aura := Sprite2D.new()
	aura.name = "AffixAura"
	aura.texture = GameData.light_texture()
	aura.modulate = col
	aura.z_index = -1
	aura.show_behind_parent = true
	aura.material = _unlit()
	if GameData.world_fx():
		aura.modulate.a *= 0.45          # écran HDR : même opacité, rendu bien plus fort
	aura.scale = Vector2(1.5, 1.5)
	add_child(aura)
	_cast_light(col)

## Profil Ultra : l'ennemi maudit éclaire vraiment le sol et les murs autour de lui (4 lumières au plus).
func _cast_light(col: Color) -> void:
	if GameData.next_active or not GameData.dynamic_lights or GameData.shot_lights < 10 or has_node("FoeLight") \
			or get_tree().get_node_count_in_group("foe_light") >= 4:
		return
	var l := PointLight2D.new()
	l.name = "FoeLight"
	l.add_to_group("foe_light")
	l.texture = GameData.light_texture()
	l.texture_scale = 1.3
	l.energy = 0.8
	l.color = Color(col.r, col.g, col.b)
	add_child(l)

func _add_elite_aura() -> void:
	# Halo rouge pulsant derrière l'ennemi pour signaler un élite au premier coup d'œil.
	var aura := Sprite2D.new()
	aura.name = "EliteAura"
	aura.texture = GameData.light_texture()
	aura.modulate = Color(1.0, 0.25, 0.15, 0.55)
	aura.z_index = -1
	aura.show_behind_parent = true
	aura.material = _unlit()
	if GameData.world_fx():
		aura.modulate.a *= 0.45          # écran HDR : même opacité, rendu bien plus fort
	aura.scale = Vector2(1.75, 1.75)
	add_child(aura)
	_cast_light(Color(1.0, 0.35, 0.2))

func _physics_process(delta: float) -> void:
	# Client coop : pas d'IA. On interpole vers l'état diffusé par l'hôte.
	if _coop and not is_multiplayer_authority():
		global_position = global_position.lerp(_net_pos, 0.3)
		if _hurt_flash > 0.0:
			_hurt_flash -= delta
			_sprite.modulate = Color(1, 0.4, 0.4) if _hurt_flash > 0.0 else _base_tint
		_animate(delta)
		return

	if _hurt_flash > 0.0:
		_hurt_flash -= delta
		_sprite.modulate = Color(1, 0.4, 0.4) if _hurt_flash > 0.0 else _base_tint

	# En coop, l'hôte cible le joueur le plus proche.
	if _coop:
		target = _nearest_player()

	if target == null or not is_instance_valid(target):
		return

	var to_player := target.global_position - global_position
	var dist := to_player.length()
	var dir := to_player / dist if dist > 0.0 else Vector2.ZERO
	if _attack_cd > 0.0:
		_attack_cd -= delta
	AIBrain.tick_cooldowns(_ai_cd, delta)   # décrémente les recharges par attaque (IA)
	if _attack_anim_t > 0.0:
		_attack_anim_t -= delta             # fenêtre d'anim d'attaque (cast / frappe)

	# --- #11 Dernier cycle : le joueur EST la malédiction. Les créatures le FUIENT
	# et n'osent plus l'attaquer (le vrai combat devient le boss = ton reflet). Rattrapées,
	# elles sont DÉVORÉES par la malédiction (prédation) — ce qui nettoie aussi la salle. ---
	if GameData.is_curse_cycle():
		if not _coop and target != null and is_instance_valid(target) \
				and global_position.distance_to(target.global_position) < contact_dist():
			_consume_by_curse()
			return
		velocity = -dir * speed * 1.15
		move_and_slide()
		_clamp_to_room()
		_animate(delta)
		if _coop:
			_enemy_sync.rpc(global_position, health)
		return

	# Télégraphe : bref temps de préparation (clignote, se fige) avant de tirer.
	if _telegraph_t > 0.0:
		_telegraph_t -= delta
		velocity = velocity * 0.6
		move_and_slide()
		_clamp_to_room()
		_animate(delta)
		_sprite.modulate = Color(1.0, 0.9, 0.3) if int(_telegraph_t * 18.0) % 2 == 0 else _base_tint
		if _telegraph_t <= 0.0:
			_sprite.modulate = _base_tint
			if _tel_kind == "ring":
				_fire_ring(_tel_spd, _tel_poison)      # gerbe radiale (attaque de zone)
			else:
				_fire_at(_tel_pos, _tel_spd, _tel_poison)
		if _coop:
			_enemy_sync.rpc(global_position, health)
		return

	# Ruée / charge / repositionnement rapide (action IA "charge" ou "dash" de rapprochement).
	if _lunge_t > 0.0:
		_lunge_t -= delta
		velocity = _lunge_dir * speed * 3.2
		move_and_slide()
		_clamp_to_room()
		_animate(delta)
		if not _coop and dist < contact_dist() and target.has_method("take_damage"):
			target.take_damage(damage, _lunge_dir * 320.0, target.HIT_HEAVY)
		if _coop:
			_enemy_sync.rpc(global_position, health)
		return

	# Fuite brève quand l'ennemi est acculé (PV bas) — « comportement en difficulté ».
	if _flee_t > 0.0:
		_flee_t -= delta
		velocity = -dir * speed * 1.1
		move_and_slide(); _clamp_to_room(); _animate(delta)
		if _coop:
			_enemy_sync.rpc(global_position, health)
		return
	var perp := Vector2(-dir.y, dir.x) * _flank_side   # vecteur de contournement (famille)

	match enemy_type:
		Type.WALKER:
			velocity = dir * speed
			if _attack_cd <= 0.0:
				_ai_try_attack(dist)
		Type.CHASER:
			# Contournement : approche en arc à mi-portée (plus dur à toucher en ligne droite).
			var blend := clampf((280.0 - dist) / 280.0, 0.0, 0.6) if dist < 280.0 else 0.0
			velocity = dir.lerp(perp, blend).normalized() * speed
			if _attack_cd <= 0.0:
				_ai_try_attack(dist)
		Type.SMALL_SLIME:
			velocity = dir * speed
		Type.KAMIKAZE:
			_state_t += delta
			velocity = dir * (speed * (1.5 if _state_t > 2.0 else 0.5))
		Type.SLIME:
			# Déplacement par sauts : impulsion périodique qui s'amortit.
			_state_t += delta
			if _state_t > 1.5:
				velocity = dir * 300.0
				_state_t = 0.0
			else:
				velocity = velocity * 0.9
		Type.SHOOTER:
			# Kiting : garde sa distance idéale (recule si trop près, strafe à mi-portée).
			if dist < 180.0:
				velocity = -dir * speed
			elif dist > 340.0:
				velocity = dir * speed
			else:
				velocity = perp * speed * 0.6
			# IA : flèche / flèche lourde / repositionnement ; repli = tir simple historique.
			if _attack_cd <= 0.0:
				if not _ai_try_attack(dist) and dist < 420.0:
					_attack_cd = 2.0
					_start_telegraph(target.global_position, 200.0, false)
		Type.NECROMANCER:
			velocity = -dir * speed if dist < 300.0 else Vector2.ZERO
			# IA : éclair sombre / invocation / téléport ; repli = invocation historique.
			if _attack_cd <= 0.0:
				if not _ai_try_attack(dist):
					_attack_cd = 4.0
					_spawn_sibling(Type.WALKER, global_position + Vector2(randf_range(-60, 60), randf_range(-60, 60)))
		Type.SORCERER:
			if dist < 200.0:
				velocity = -dir * speed
			elif dist > 300.0:
				velocity = dir * speed
			else:
				velocity = Vector2.ZERO
			# IA : boule de feu / zone de feu / nova ; repli = tir empoisonné historique.
			if _attack_cd <= 0.0:
				if not _ai_try_attack(dist) and dist < 350.0:
					_attack_cd = 2.5
					_start_telegraph(target.global_position, 180.0, true)
		_:
			velocity = dir * speed

	move_and_slide()
	_clamp_to_room()
	_animate(delta)

	# Dégâts au contact : en SOLO seulement (en coop, chaque joueur gère son propre
	# contact côté client, cf. Player). Le rayon suit la taille de l'ennemi.
	if not _coop and dist < contact_dist() and target.has_method("take_damage"):
		target.take_damage(damage, dir * 250.0)
		if affix == Affix.VAMPIRIC:                       # se soigne en frappant
			health = mini(max_health, health + maxi(1, damage / 2))
	elif _coop and affix == Affix.VAMPIRIC and dist < contact_dist():
		# Coop : contact/dégâts résolus côté client, mais le vol de vie touche les PV de
		# l'ennemi (host-autoritaires) -> on le résout ici, borné par un petit cooldown.
		if _vamp_cd > 0.0:
			_vamp_cd -= delta
		else:
			_vamp_cd = 0.6
			health = mini(max_health, health + maxi(1, damage / 2))

	# Hôte coop : diffuse position + PV aux clients.
	if _coop:
		_enemy_sync.rpc(global_position, health)

## Joueur le plus proche DANS LA MÊME SALLE (coop). En salle unique, tous les joueurs
## sont dans la salle 0 -> comportement inchangé.
func _nearest_player() -> Node2D:
	var my_room: int = home_room if home_room != -9999 else GameData.room_index_at(global_position.x)
	var best: Node2D = null
	var bd := INF
	for p in get_tree().get_nodes_in_group("players"):
		if p.is_downed or GameData.room_index_at(p.global_position.x) != my_room:
			continue
		var d: float = global_position.distance_squared_to(p.global_position)
		if d < bd:
			bd = d
			best = p
	return best

@rpc("authority", "unreliable_ordered", "call_remote")
func _enemy_sync(pos: Vector2, hp: int) -> void:
	if hp < _net_health:
		_hurt_flash = 0.15
		_squash_t = 0.12          # les clients voient aussi le pop (feel identique)
	_net_health = hp
	health = hp          # PV réels chez les clients (barre de boss, phases, rendu 3D)
	_net_pos = pos

## Feedback de dégâts répliqué chez les clients (coop) : nombre flottant identique au
## poste hôte (le client n'exécute pas take_damage, il ne verrait rien sans ça).
@rpc("authority", "unreliable", "call_remote")
func _net_popup(txt: String, r: float, g: float, b: float, size: int) -> void:
	if get_parent():
		GameData.spawn_floating_text(get_parent(), global_position, txt, Color(r, g, b), size)

func _animate(delta: float) -> void:
	# Pop d'échelle bref quand touché (revient à l'échelle de base ensuite).
	if _squash_t > 0.0:
		_squash_t -= delta
		var k := 1.0 + 0.3 * maxf(_squash_t / 0.12, 0.0)
		_sprite.scale = Vector2(_scale * k, _scale * k)
	elif _sprite.scale != Vector2(_scale, _scale):
		_sprite.scale = Vector2(_scale, _scale)
	if elite:
		var aura := get_node_or_null("EliteAura")
		if aura:
			var pulse := 1.75 + 0.2 * sin(Time.get_ticks_msec() / 180.0)
			aura.scale = Vector2(pulse, pulse)
	_drive_eanim()
	if _frame_count <= 1:
		return
	_anim_t += delta
	if _anim_t >= 0.12:
		_anim_t = 0.0
		_frame = (_frame + 1) % _frame_count
		_sprite.frame = _frame

## Pilote la vraie anim dessinée de l'ennemi (idle/walk/hurt) — local et distant.
func _drive_eanim() -> void:
	if _eanim == null:
		return
	# Échelle (reprend le "squash" de _sprite) ; le perso remplit ~la moitié de la
	# cellule 100px, d'où le facteur ~0.62 pour coller à l'ancien visuel (_scale*32).
	var base := _scale * _eanim_factor
	_eanim.scale = _sprite.scale / _scale * base
	_eanim.modulate = _sprite.modulate          # flash dégât / télégraphe / teinte
	var moved := global_position.distance_to(_eanim_prev)
	if absf(global_position.x - _eanim_prev.x) > 0.05:
		_eanim.flip_h = global_position.x < _eanim_prev.x
	_eanim_prev = global_position
	var want := "idle"
	if _hurt_flash > 0.0:
		want = "hurt"                                     # être touché interrompt l'attaque
	elif _attack_anim_t > 0.0 and _eanim.sprite_frames.has_animation("attack"):
		want = "attack"                                   # cast / frappe (jamais sur un type sans strip)
	elif moved > 0.3:
		want = "walk"
	if _eanim.animation != want or not _eanim.is_playing():
		_eanim.play(want)

## Amorce un tir télégraphié : l'ennemi se prépare ~0,4 s (clignote) avant de tirer.
func _start_telegraph(pos: Vector2, spd: float, poison: bool) -> void:
	_telegraph_t = 0.4
	_tel_pos = pos
	_tel_spd = spd
	_tel_poison = poison
	_tel_kind = "single"
	_attack_anim_t = 0.55   # anim d'attaque pour le chemin hérité (SHOOTER/SORCERER sans profil)

## Variante paramétrée (utilisée par l'IA) : `kind` = "single" (visé) ou "ring" (gerbe radiale).
func _start_telegraph_kind(pos: Vector2, spd: float, poison: bool, kind: String, windup: float = 0.4) -> void:
	_telegraph_t = maxf(0.2, windup)
	_tel_pos = pos
	_tel_spd = spd
	_tel_poison = poison
	_tel_kind = kind

func _fire_at(pos: Vector2, spd: float, poison: bool) -> void:
	_fire_dir((pos - global_position).normalized(), spd, poison)

## Tir dans une direction unitaire donnée (factorisé : visé ou radial, solo + coop).
func _fire_dir(d: Vector2, spd: float, poison: bool) -> void:
	if _coop:
		# Coop : l'hôte spawn le projectile (répliqué). L'IA ne tourne que sur l'hôte.
		var cw := get_tree().get_first_node_in_group("coop_world")
		if cw:
			cw.spawn_enemy_projectile(global_position, d, spd, damage, poison, 10 + enemy_type)
		return
	var proj := PROJECTILE_SCENE.instantiate()
	proj.setup(global_position, d, spd, damage, false)
	proj.is_poison = poison
	proj.set_meta("boss_style", 10 + enemy_type)   # forme du tir en NEXT (10 + type) ; jamais lu par la simulation
	if projectile_parent:
		projectile_parent.add_child(proj)
	else:
		get_parent().add_child(proj)

## Gerbe radiale de projectiles (attaque de zone des casters : nova, nuage de spores…).
func _fire_ring(spd: float, poison: bool) -> void:
	var n := 10
	for i in range(n):
		var ang := TAU * float(i) / float(n)
		_fire_dir(Vector2(cos(ang), sin(ang)), spd, poison)

## === IA runtime : sélection + exécution d'attaque via AIBrain ==================
## Renvoie true si une action a été choisie et lancée (le profil décide quoi faire selon
## la distance, la mémoire et les recharges). Sinon false -> le type retombe sur sa logique.
func _ai_try_attack(dist: float) -> bool:
	if _ai_profile == "" or not AIBrain.has_profile(_ai_profile):
		return false
	var prof := AIBrain.get_profile(_ai_profile)
	if dist > float(prof.get("engage_dist", 600.0)):
		return false   # hors de portée d'engagement : on ne déclenche rien
	var action := AIBrain.pick_action(_ai_profile, dist, 1, _ai_cd, _ai_mem)
	if action.is_empty():
		return false
	_execute_enemy_action(action, dist)
	# Anim d'attaque : cast/frappe visible (un peu plus longue que le windup pour être lisible).
	_attack_anim_t = maxf(0.3, float(action.get("windup", 0.4)) + 0.15)
	# Cadence globale : petit temps de récupération (la non-répétition est gérée par AIBrain).
	_attack_cd = maxf(0.6, float(action.get("windup", 0.4)) + 0.4)
	return true

## Mappe le TYPE d'attaque (données) vers un comportement concret. L'animation suit le type :
## un tir télégraphie (figement + flash), une ruée se déplace — jamais d'incohérence.
func _execute_enemy_action(a: Dictionary, dist: float) -> void:
	var t := String(a.get("type", "melee"))
	var nm := String(a.get("name", ""))
	var to_player := target.global_position - global_position
	var dir := to_player.normalized() if to_player.length() > 0.0 else Vector2.RIGHT
	var poison := _ai_profile == "sorcerer"
	match t:
		"ranged":
			_start_telegraph_kind(target.global_position, 210.0, poison, "single", float(a.get("windup", 0.4)))
		"aoe":
			_start_telegraph_kind(global_position, 170.0, poison, "ring", float(a.get("windup", 0.6)))
		"summon":
			_summon_minion()
		"dash":
			_begin_dash(nm, dir)
		"charge":
			_begin_lunge(dir)
		_:
			pass   # "melee" / "defend" : les dégâts passent par le contact, l'IA ne fait que cadencer

## Invocation (Nécromancien) : fait apparaître un sbire près de l'invocateur.
func _summon_minion() -> void:
	var off := Vector2(randf_range(-70, 70), randf_range(-70, 70))
	_spawn_sibling(Type.CHASER, global_position + off)

func _begin_lunge(dir: Vector2) -> void:
	_lunge_t = 0.5
	_lunge_dir = dir

## Déplacement rapide : téléport (blink autour du joueur) ou repositionnement (recul vif).
func _begin_dash(nm: String, dir: Vector2) -> void:
	if nm == "teleport" or nm == "phase_shift":
		var ang := randf() * TAU
		global_position = target.global_position + Vector2(cos(ang), sin(ang)) * 340.0
		_clamp_to_room()
	else:
		_lunge_t = 0.3
		_lunge_dir = -dir   # recule pour reprendre ses distances

func _spawn_sibling(type: int, pos: Vector2) -> void:
	if _coop:
		var cw := get_tree().get_first_node_in_group("coop_world")
		if cw:
			# Transmet la salle PROPRIÉTAIRE (P1) : en coop « énigmes », les salles sont côte à côte ;
			# une invocation décalée sous le mur gauche (x < origine) aurait sinon été déduite de
			# son x et rattachée à la salle VOISINE (confinée chez l'autre joueur).
			cw.spawn_enemy_at(type, pos, home_room)
		return
	var e := ENEMY_SCENE.instantiate()
	e.enemy_type = type
	e.target = target
	e.projectile_parent = projectile_parent
	e.global_position = pos
	e.home_room = home_room          # hérite de la salle de l'invocateur (le x décalé peut être < 0)
	get_parent().call_deferred("add_child", e)

## Affixe EXPLOSIF : détonation à la mort (dégâts de zone au(x) joueur(s) proche(s) + éclat).
func _affix_explode() -> void:
	var parent := get_parent()
	if parent == null:
		return
	GameData.play_sfx("sfx_explosion", -4.0)
	# Coop : la détonation est host-autoritaire. L'hôte route les dégâts chez chaque
	# propriétaire et diffuse l'éclat sur tous les postes (via le monde coop).
	if _coop:
		if is_multiplayer_authority():
			var cw := get_tree().get_first_node_in_group("coop_world")
			if cw and cw.has_method("explosion_hit"):
				cw.explosion_hit(global_position, AFFIX_BLAST_R, int(damage * 1.5))
		return
	# Solo : éclat local + dégâts au(x) joueur(s) proche(s).
	# (PB4) animation d'explosion commune (rayon affiché = rayon des dégâts ci-dessous).
	preload("res://scripts/fx/BombFx.gd").explode(parent, global_position, AFFIX_BLAST_R, "volatile")
	for p in get_tree().get_nodes_in_group("players"):
		if p.global_position.distance_to(global_position) < AFFIX_BLAST_R and p.has_method("take_damage") and not p.is_invincible():
			p.take_damage(int(damage * 1.5), (p.global_position - global_position).normalized() * 300.0, p.HIT_ZONE, p.global_position.distance_to(global_position))

func _clamp_to_room() -> void:
	var m := GameData.WALL_MARGIN
	var s := GameData.ROOM_SIZE
	# IMPORTANT : on confine vers la salle PROPRIÉTAIRE (home_room), pas vers room_index_at(x) :
	# si l'ennemi a glissé hors de sa salle (x<0, ou dans l'écart entre salles coop), cette
	# dernière renverrait une salle voisine/fantôme et l'y laisserait bloqué. home_room le
	# ramène toujours dans sa vraie salle.
	var hr: int = home_room if home_room != -9999 else maxi(0, GameData.room_index_at(global_position.x))
	var ox := hr * GameData.room_stride()
	global_position.x = clampf(global_position.x, ox + m, ox + s.x - m)
	global_position.y = clampf(global_position.y, m, s.y - m)

func get_bounds() -> Rect2:
	var half := Vector2(24, 24) * _scale
	return Rect2(global_position - half, half * 2.0)

## Distance de contact (dégâts) : rayon du joueur (~18) + rayon de l'ennemi qui
## suit sa taille. Base (_scale 2.0) = 48 px (valeur historique conservée).
func contact_dist() -> float:
	return 18.0 + 15.0 * _scale

## Reçoit un coup de mêlée (via attack_id pour ne compter qu'une fois par swing).
func try_melee_hit(rect: Rect2, dmg: int, aid: int, kb: Vector2, crit: bool = false) -> bool:
	# Un coup = UN dégât, mémorisé PAR ATTAQUANT. (Avant : un seul identifiant pour tous -> en coop,
	# deux joueurs frappant en même temps s'effaçaient mutuellement et CHAQUE image du coup comptait :
	# ~24 coups au lieu d'un, les boss fondaient.) aid = id_joueur × 100000 + n° de coup.
	var who: int = aid / 100000
	if int(_melee_seen.get(who, -1)) == aid:
		return false
	if get_bounds().intersects(rect):
		_melee_seen[who] = aid
		take_damage(dmg, kb, crit)
		return true
	return false

## #11 (approfondi) — Prédation : la malédiction dévore la créature rattrapée. Pas de butin
## (elle est absorbée, pas « tuée »), petit soin, corruption +1, et retrait propre (la salle se
## nettoie par comptage du groupe). Solo uniquement (le twist est une descente NG+ solo).
func _consume_by_curse() -> void:
	GameData.add_curse_taint(1)
	GameData.meta_add("curse_devoured")   # compteur persistant (affiché sur l'écran de fin « LA BOUCLE »)
	GameData.spawn_floating_text(get_parent(), global_position + Vector2(0, -20),
		GameData.L("curse_feed"), Color(0.72, 0.32, 1.0), 24)
	GameData.play_sfx("sfx_kill", -8.0)
	spawn_death_particles()
	if target != null and is_instance_valid(target) and target.has_method("heal"):
		target.heal(2)
	queue_free()

func take_damage(dmg: int, knockback: Vector2, crit: bool = false) -> void:
	# Affixe BLINDÉ : absorbe entièrement les premiers coups.
	if affix == Affix.SHIELDED and _shield > 0:
		_shield -= 1
		_hurt_flash = 0.15
		GameData.play_sfx("hit", -4.0)
		GameData.spawn_floating_text(get_parent(), global_position, "BLOC", Color(0.45, 0.75, 1.0))
		if _coop and is_multiplayer_authority():
			_net_popup.rpc("BLOC", 0.45, 0.75, 1.0, 22)
		if _shield == 0:
			var au := get_node_or_null("AffixAura")
			if au: au.queue_free()          # bouclier brisé
		return
	health -= dmg
	# Acculé : un ennemi de mêlée à bas PV peut brièvement reculer (panique contextuelle).
	if _flee_t <= 0.0 and health > 0 and health < max_health * 0.18 \
			and (enemy_type == Type.WALKER or enemy_type == Type.CHASER) and randf() < 0.45:
		_flee_t = 0.7
	_hurt_flash = 0.15
	_squash_t = 0.12
	velocity += knockback
	if crit:
		GameData.play_sfx("sfx_crit", -1.0)   # coup critique : ping métallique brillant distinct
		if GameData.hit_stop and not _coop:
			GameData.do_hit_stop(0.3, 0.045)   # micro arrêt sur image bref : crit percutant (solo)
		if GameData.damage_numbers:
			GameData.spawn_floating_text(get_parent(), global_position, str(dmg) + " !", Color(1.0, 0.55, 0.15), 34)
	else:
		GameData.play_sfx("hit")
		if GameData.damage_numbers:
			GameData.spawn_floating_text(get_parent(), global_position, str(dmg), Color(1.0, 0.85, 0.3))
	# Coop : le nombre de dégâts (host-autoritaire) est répliqué chez les clients pour
	# qu'ils voient aussi le feedback (ils n'exécutent pas take_damage).
	if _coop and is_multiplayer_authority():
		if crit:
			_net_popup.rpc(str(dmg) + " !", 1.0, 0.55, 0.15, 34)
		else:
			_net_popup.rpc(str(dmg), 1.0, 0.85, 0.3, 22)
	if health <= 0:
		if affix == Affix.EXPLOSIVE:
			_affix_explode()
		if enemy_type == Type.SLIME:
			# Division en deux petits slimes.
			_spawn_sibling(Type.SMALL_SLIME, global_position + Vector2(40, 0))
			_spawn_sibling(Type.SMALL_SLIME, global_position + Vector2(-40, 0))
		GameData.play_sfx("sfx_kill", -7.0)              # petit « pop » d'élimination
		_dissolve_on_death()                             # désagrégation à la mort (shader)
		spawn_death_particles()
		died.emit(global_position)
		queue_free()

## Désagrégation à la mort : utilise la frame dessinée courante si l'anim HD est active,
## sinon le sprite d'origine.
func _dissolve_on_death() -> void:
	if _eanim != null and _eanim.sprite_frames != null:
		var snap := Sprite2D.new()
		snap.texture = _eanim.sprite_frames.get_frame_texture(_eanim.animation, _eanim.frame)
		snap.global_position = _eanim.global_position
		snap.scale = _eanim.scale
		snap.flip_h = _eanim.flip_h
		GameData.spawn_dissolve(get_parent(), snap)
		snap.queue_free()
	else:
		GameData.spawn_dissolve(get_parent(), _sprite)

## Bouffée de particules à la mort (héritée par le Boss).
func spawn_death_particles(amount: int = 14, scale: float = 3.0) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var p := CPUParticles2D.new()
	p.position = global_position
	p.one_shot = true
	p.emitting = true
	p.amount = maxi(1, int(amount * GameData.particle_scale()))
	p.lifetime = 0.5
	p.explosiveness = 1.0
	p.spread = 180.0
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 200.0
	p.gravity = Vector2.ZERO
	p.scale_amount_min = 2.0
	p.scale_amount_max = scale
	p.color = _base_tint
	GameData.free_when_done(p)
	parent.call_deferred("add_child", p)
