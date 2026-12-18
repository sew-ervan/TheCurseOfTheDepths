extends CharacterBody2D
class_name Player
## Joueur. Portage de src/Player.{h,cpp}.
## Déplacement 8 directions, dash (Assassin seul), mêlée vers la souris, tir (Mage).

signal health_changed(hp: int, max_hp: int)
signal died

const PLAYER_SCALE := 2.2
const PROJECTILE_SCENE := preload("res://scenes/Projectile.tscn")

# Stats {max_health, damage, speed, max_armor, crit}
var max_health: int
var health: int
var damage: float
var speed: float
var max_armor: int
var armor: int
var crit_chance: int

var player_class: int
var has_ranged: bool = false
var _class_tint := Color.WHITE
var _regen_t := 0.0
var _relic_regen_t := 0.0            # relique « Ankh Régénérant » : régén lente indépendante

# Armes (0 basic, 1 shotgun, 2 laser, 3 boomerang) & objet actif.
enum Weapon { BASIC, SHOTGUN, LASER, BOOMERANG, PIERCER, REAPER, HAMMER, VOIDBOW, STARSTAFF, CURSEBLADE }
const ARS := preload("res://scripts/Arsenal.gd")
enum ActiveItem { NONE, MEDKIT, SHIELD, OVERDRIVE, BLINK }
var weapon_type: int = Weapon.BASIC
var weapons: Array = []          # armes trouvées pendant la run (on en change librement) ; 0 = arme de classe
var _class_ranged := false       # la classe tire sans arme trouvée (Mage, Rôdeur)
# Rythme en NEXT : coups plus lents mais plus forts, à dégâts par seconde ÉGAUX (la 3D doit laisser
# voir le geste). En OG : 1.0 partout, rien ne change.
const PACE_MELEE := 1.5
const PACE_ASSASSIN := 1.8
const PACE_SHOT := 1.4
var _swing_len := 0.4            # durée du coup / tir en cours (lue par l'animation 3D)
var _shot_len := 0.5
var _parry_pad := 0.0            # allongement du coup dû au rythme NEXT : n'allonge PAS la parade
var _leech_acc := 0.0

func _pace(melee: bool) -> float:
	if not GameData.next_active:
		return 1.0
	if not melee:
		return PACE_SHOT
	return PACE_ASSASSIN if player_class == GameData.PlayerClass.ASSASSIN else PACE_MELEE

## Soins « à chaque attaque » : proportionnels au rythme, pour rendre autant de PV par seconde.
func _leech_heal(amount: float) -> void:
	_leech_acc += amount
	var n := int(_leech_acc + 0.001)
	if n > 0:
		_leech_acc -= n
		heal(n)
var active_item: int = ActiveItem.NONE
var relics: Array = []           # reliques passives cumulées (effets appliqués à la prise)
var _active_cd := 0.0
var _active_max_cd := 15.0
var _shield_t := 0.0
var _overdrive_t := 0.0

# Ressources
var gold: int = 0
var keys: int = 0
var bombs: int = 1

# État
var facing_left := false
var is_attacking := false
var is_dashing := false
var attack_id := 0                 # incrémenté à chaque coup (évite les multi-hits)
var _last_move_dir := Vector2.RIGHT
var aim_dir := Vector2.RIGHT         # direction des coups et du bouclier : souris, stick droit ou pad tactile
var aim_point := Vector2.INF         # point visé (souris), en pixels du monde ; INF = direction seule
var _aim_mark: Polygon2D = null
var _aim_pad := false                # visée au stick droit en cours

# --- BOUCLIER (équipement) : maintenir « block » ; couvre un arc devant soi, use l'endurance de garde.
const PERFECT_WINDOW := 0.18         # parade parfaite : garde levée juste avant le coup
var shields: Array = []              # boucliers possédés
var shield_id := 0                   # bouclier équipé (0 = aucun)
var blocking := false
var guard := 0.0
var _block_t := 0.0                  # temps depuis la levée de garde
var _guard_wait := 0.0               # délai avant régénération
var _guard_broken := 0.0             # garde brisée : impossible de bloquer
var _riposte_t := 0.0                # parade parfaite : prochain coup critique
var block_n := 0                     # compteur de parades (lu par l'animation et les effets)
var block_kind := 0                  # dernière parade : 1 bloquée, 2 parfaite, 3 garde brisée
var _shield_spr: Sprite2D
var _shake_amp := 0.0                 # secousses d'écran (réglage gameplay)
var _footprint_t := 0.0               # cadence des traces de pas (réglage gameplay)
var _revive_ready := false            # déblocage « Amulette de renaissance » (solo, 1×/run)
var _familiar: Sprite2D               # déblocage « Familier » : allié qui frappe les ennemis
var _familiar_cd := 0.0
var _familiar_t := 0.0
var _slash: Sprite2D                  # visuel d'animation d'attaque de mêlée
var _attack_dir := Vector2.RIGHT
var melee_rect := Rect2()

var _invincible_t := 0.0
var _attack_t := 0.0
var _shoot_t := 0.0
var _dash_t := 0.0
var _dash_cd := 0.0
var _dash_max_cd := 10.0
var _shadow_ready := false    # passif Assassin : prochaine attaque critique (après dash)
var _shadow_t := 0.0
var _mage_charge := 0         # passif Mage : compteur de « Canalisation » (4e tir critique)

# --- Coup de mêlée courant (SOURCE UNIQUE solo/coop) ---
# Calculés UNE fois par coup dans attack(), côté PROPRIÉTAIRE du joueur : incluent les
# passifs de classe (Frappe de l'ombre, Rage), les reliques et les présages — que la copie
# distante du joueur chez l'hôte n'a PAS. Le solo (Room) comme le coop (hôte) lisent ces
# valeurs au lieu de les recalculer -> mêmes règles de gameplay partout, et plus de
# sous-dégâts en coop pour un joueur ayant ramassé une relique de dégâts.
var swing_dmg := 0
var swing_crit := false
var _rage_announced := false  # Berserker : grondement de Rage joué une fois au passage à bas PV

var _class_damage := 0.0     # dégâts de BASE de la classe (avant forge / reliques / présage)
## Dégâts réellement utilisés au combat : bonus cumulés à rendement décroissant (GameData.soft_damage).
func eff_damage() -> float:
	return GameData.soft_damage(_class_damage, damage) * GameData.rfx.mul("dmg")

## Multiplicateur de dégâts du passif de classe (Berserker « Rage » : +50 % à bas PV).
func class_atk_mult() -> float:
	if player_class == GameData.PlayerClass.BERSERKER and max_health > 0:
		return 1.0 + 0.5 * clampf(1.0 - float(health) / float(max_health), 0.0, 1.0)
	return 1.0

## SFX de mêlée selon la classe (identité : coup lourd d'acier vs taillade vive).
func _melee_sfx() -> String:
	match weapon_type:
		5: return "sfx_reaper"
		6: return "sfx_quake"
		9: return "sfx_curse"
	match player_class:
		GameData.PlayerClass.ASSASSIN: return "sfx_slash_light"
		GameData.PlayerClass.KNIGHT, GameData.PlayerClass.PALADIN, GameData.PlayerClass.BERSERKER:
			return "sfx_melee_heavy"
		_: return "attack"

## SFX de tir selon la classe (sort arcanique / flèche / trait générique).
func _shoot_sfx() -> String:
	match weapon_type:
		7: return "sfx_void"
		8: return "sfx_star"
	match player_class:
		GameData.PlayerClass.MAGE: return "sfx_magic"
		GameData.PlayerClass.RANGER: return "sfx_arrow"
		_: return "sfx_shoot"

## Consomme la « Frappe de l'ombre » (Assassin) : vrai une seule fois après un dash.
func consume_shadow_strike() -> bool:
	if _shadow_ready:
		_shadow_ready = false
		return true
	return false
var _anim_t := 0.0
var _frame := 0
var _frame_count := 1
var _afterimg_t := 0.0               # cadence des images rémanentes de dash

var projectile_parent: Node = null  # où déposer les projectiles (fixé par la Room)

# --- Réseau (coop) ---
var _coop := false
var _net_id := 0
var _net_pos := Vector2.ZERO
var _remote_facing := false
var _remote_frame := 0
var is_downed := false           # à terre (coop) : ne bouge plus, un allié peut réanimer
var is_dead := false             # MORT (solo) : état bloquant au niveau LOGIQUE (pas qu'un visuel)
var carried_by := 0              # id du peer qui nous porte (0 = personne)
var carrying := 0                # id du peer que JE porte (0 = personne)

@onready var _sprite: Sprite2D = $Sprite
var _anim: AnimatedSprite2D          # vraies animations dessinées (idle/walk/attack/hurt/death)
var _hurt_anim_t := 0.0
var _prev_anim_pos := Vector2.ZERO
@onready var _camera: Camera2D = $Camera2D

func _ready() -> void:
	if NetManager.active:
		_coop = true
		_net_id = str(name).to_int()
		if _net_id != 0:
			set_multiplayer_authority(_net_id)
	add_to_group("players")
	_apply_class_stats()
	_setup_sprite()
	_apply_unlocks()
	# #11 Dernier cycle : le joueur EST la malédiction — teinte corrompue + aura sombre.
	if GameData.is_curse_cycle():
		_class_tint = _class_tint.lerp(Color(0.7, 0.3, 1.0), 0.6)
		var caura := Sprite2D.new()
		caura.texture = GameData.light_texture()
		caura.modulate = Color(0.5, 0.1, 0.7, 0.5)
		caura.scale = Vector2(2.8, 2.8)
		caura.z_index = -1
		caura.show_behind_parent = true
		add_child(caura)
	# Poussière d'ambiance qui dérive doucement autour de la vue (réglage Particules).
	if GameData.high_particles:
		var dust := CPUParticles2D.new()
		dust.amount = 16
		dust.lifetime = 5.0
		dust.position = Vector2(0, -220)
		dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		dust.emission_rect_extents = Vector2(720, 420)
		dust.direction = Vector2(0.2, 1)
		dust.spread = 25.0
		dust.gravity = Vector2(2, 8)
		dust.initial_velocity_min = 3.0
		dust.initial_velocity_max = 12.0
		dust.scale_amount_min = 1.0
		dust.scale_amount_max = 2.5
		dust.color = Color(1, 1, 1, 0.10)
		dust.z_index = 1
		add_child(dust)
	# Visuel d'attaque (croissant de slash), masqué au repos.
	_slash = Sprite2D.new()
	_slash.texture = GameData.slash_texture()
	_slash.visible = false
	_slash.z_index = 3
	_slash.modulate = _class_tint
	add_child(_slash)
	_shield_spr = Sprite2D.new()      # bouclier visible en OG (en NEXT : vrai modèle 3D)
	_shield_spr.z_index = 4
	add_child(_shield_spr)
	_refresh_shield_sprite()
	_aim_mark = Polygon2D.new()       # repère de visée (OG) ; la 3D a le sien (NextStage)
	_aim_mark.polygon = PackedVector2Array([Vector2(9, 0), Vector2(-5, -8), Vector2(-1, 0), Vector2(-5, 8)])
	_aim_mark.z_index = 5
	_aim_mark.visible = false
	add_child(_aim_mark)
	_net_pos = global_position

## Familier : flotte autour du joueur ; en solo, frappe l'ennemi le plus proche.
func _update_familiar(delta: float) -> void:
	if _familiar == null or not is_instance_valid(_familiar):
		return
	_familiar_t += delta
	var orbit := Vector2.from_angle(_familiar_t * 1.5) * 64.0
	_familiar.global_position = _familiar.global_position.lerp(global_position + orbit, 0.12)
	if _coop:
		return   # en coop, purement cosmétique (pas de dégât host-autoritaire ici)
	_familiar_cd -= delta
	if _familiar_cd > 0.0:
		return
	var nearest: Node = null
	var best := 420.0
	for e in get_tree().get_nodes_in_group("enemies"):
		var d: float = _familiar.global_position.distance_to(e.global_position)
		if d < best:
			best = d
			nearest = e
	if nearest:
		_familiar_cd = 1.2
		var kb: Vector2 = (nearest.global_position - _familiar.global_position).normalized() * 120.0
		nearest.take_damage(maxi(4, int(eff_damage() * 0.4)), kb)
		var beam := _familiar.create_tween()
		beam.tween_property(_familiar, "scale", Vector2(0.9, 0.9), 0.08)
		beam.tween_property(_familiar, "scale", Vector2(0.6, 0.6), 0.15)

## Crée/retire la torche selon le réglage « Lumières dyn. » (basculable en direct).
var _torch: PointLight2D
var _torch_t := 0.0
const TORCH_ENERGY := 1.6
func apply_dynamic_light() -> void:
	if GameData.dynamic_lights and _torch == null:
		_torch = PointLight2D.new()
		_torch.texture = GameData.light_texture()
		_torch.texture_scale = 3.2
		_torch.energy = TORCH_ENERGY
		_torch.color = Color(1.0, 0.94, 0.82)
		# Ombres portées dynamiques : la torche projette l'ombre des piliers/murs (occluders).
		_torch.shadow_color = Color(0, 0, 0, 0.55)
		add_child(_torch)
	elif not GameData.dynamic_lights and _torch != null:
		_torch.queue_free()
		_torch = null
	if _torch != null:
		_torch.shadow_enabled = GameData.torch_shadows > 0
		_torch.shadow_filter = Light2D.SHADOW_FILTER_PCF13 if GameData.torch_shadows >= 2 else Light2D.SHADOW_FILTER_PCF5

## Déblocages du forgeron appliqués au début d'une descente (perks permanents).
func _apply_unlocks() -> void:
	if GameData.is_unlocked("bombs"):
		bombs += 2
	# Reliques de DÉPART (perk « relic » + recette « Pacte de reliques renforcé ») : données UNE
	# fois, au début de la descente. Le joueur est recréé à chaque monde : sans cette garde, elles
	# étaient redonnées à chaque monde EN PLUS du stuff conservé (qui les contient déjà) -> jusqu'à
	# +3 reliques gratuites par monde (~21 au monde 7), contraire aux plafonds P3.
	# Coop : chacun garde SON équipement d'un monde au suivant (appliqué par son propriétaire seulement).
	var l: Dictionary = GameData.carried_loadout
	if _coop:
		l = GameData.coop_loadout if is_multiplayer_authority() else {}
	var continuing: bool = not l.is_empty()
	if not continuing:
		if GameData.is_unlocked("relic"):
			grant_relic(GameData.random_relic(relics, capped_relics()))
		# Méta locale = propre à chaque joueur, comme les autres déblocages ; lue sur le client propriétaire.
		for _i in GameData.forge_extra_relics:
			grant_relic(GameData.random_relic(relics, capped_relics()))
		# Boucle NG+ choisie au départ : les mondes précédents n'ont pas été rejoués, on compense.
		if not GameData.nightmare_mode:
			for _i in GameData.start_relics():
				grant_relic(GameData.random_relic(relics, capped_relics()))
	# « Amulette de renaissance » : une auto-résurrection par run (solo).
	_revive_ready = GameData.is_unlocked("revive")
	# Stuff conservé du monde précédent (même run) : reliques, arme, objet, bombes, or.
	if continuing:
		for r in l.get("relics", []):
			grant_relic(r, true)   # déjà obtenue : effet rejoué, pas recomptée
		for w in l.get("weapons", []):
			if int(w) > 0:
				set_weapon_type(int(w))
		equip_weapon(0)
		if int(l.get("weapon", 0)) != 0:
			set_weapon_type(int(l.get("weapon", 0)))
		for s in l.get("shields", []):
			obtain_shield(int(s), false)
		if int(l.get("shield", -1)) >= 0:
			equip_shield(int(l.get("shield", 0)))
		if int(l.get("item", 0)) != 0:
			set_active_item(int(l.get("item", 0)))
		bombs = maxi(bombs, int(l.get("bombs", bombs)))
		gold = int(l.get("gold", 0))
	# « Familier » : petit allié qui flotte autour du joueur et frappe les ennemis.
	if GameData.is_unlocked("familiar"):
		_familiar = Sprite2D.new()
		_familiar.texture = GameData.light_texture()
		_familiar.scale = Vector2(0.6, 0.6)
		_familiar.modulate = Color(0.7, 0.95, 1.0)
		_familiar.z_index = 2
		_familiar.global_position = global_position
		var p := get_parent()
		if p:
			p.add_child(_familiar)
	# Seule la caméra du joueur LOCAL est active.
	if _coop and not is_multiplayer_authority():
		_camera.enabled = false
	else:
		_camera.make_current()
		var ox := int(GameData.room_index_at(global_position.x) * GameData.room_stride())
		_camera.limit_left = ox; _camera.limit_top = 0
		_camera.limit_right = ox + int(GameData.ROOM_SIZE.x); _camera.limit_bottom = int(GameData.ROOM_SIZE.y)
	# Torche portée par chaque joueur (éclairage dynamique, solo & coop).
	# Réglage « Lumières dyn. » : peut être désactivée (et basculée en direct).
	apply_dynamic_light()

func _apply_class_stats() -> void:
	_class_tint = Color.WHITE
	player_class = GameData.selected_class
	if _coop and NetManager.peers.has(_net_id):
		player_class = NetManager.peers[_net_id].get("class", player_class)
	# Rééquilibrage (2026-07) : survivabilité réduite pour que le jeu reste exigeant.
	# Les textures de classe sont désormais colorées à la source -> tint runtime = BLANC.
	match player_class:
		GameData.PlayerClass.KNIGHT:
			# Polyvalent robuste (débutant), mais plus le tank quasi-invincible d'avant.
			max_health = 185; damage = 23.0; speed = 165.0; max_armor = 15; crit_chance = 5
			has_ranged = false
		GameData.PlayerClass.ASSASSIN:
			# Canon de verre mobile : esquive, gros crit, très fragile.
			max_health = 70; damage = 15.0; speed = 250.0; max_armor = 4; crit_chance = 22
			has_ranged = false
		GameData.PlayerClass.MAGE:
			# Le plus fragile : distance native, aucune armure. (PV 52->58 ; dégâts 19->21 :
			# sim moteur + outil Go concordent -> DPS et survie les plus bas, léger coup de pouce.)
			max_health = 60; damage = 24.0; speed = 200.0; max_armor = 0; crit_chance = 10
			has_ranged = true
		GameData.PlayerClass.BERSERKER:
			# Bruiser agressif : gros dégâts + régén. (Dégâts 30->27 : équilibrage, outil Go.)
			max_health = 140; damage = 27.0; speed = 190.0; max_armor = 7; crit_chance = 15
			has_ranged = false
		GameData.PlayerClass.RANGER:
			# Archer mobile : volée rapide, peu robuste.
			max_health = 82; damage = 16.0; speed = 220.0; max_armor = 4; crit_chance = 18
			has_ranged = true
		GameData.PlayerClass.PALADIN:
			# Tank sacré : résistant + régén légère, lent, dégâts moyens (plus increvable).
			max_health = 170; damage = 21.0; speed = 172.0; max_armor = 14; crit_chance = 8
			has_ranged = false
	_class_ranged = has_ranged
	# Le Guerrier commence TOUJOURS avec son écu ; changer de classe au campement le lui retire.
	shields = []
	shield_id = 0
	_class_damage = damage        # référence de la courbe de dégâts (GameData.soft_damage)
	# Bonus permanents du forgeron (méta-progression) + déblocage crit. En coop, ils sont PROPRES
	# à chaque joueur : on lit les modificateurs TRANSMIS par le pair (via NetManager.peers),
	# sinon l'hôte appliquerait SA méta à tous (fuite de données entre profils). Repli solo = global.
	var ms: Dictionary = {}
	if _coop and NetManager.peers.has(_net_id):
		ms = NetManager.peers[_net_id].get("mstats", {})
	if ms.is_empty():
		max_health += GameData.meta_bonus("health")
		damage += GameData.meta_bonus("damage")
		max_armor += GameData.meta_bonus("armor")
		speed += GameData.meta_bonus("speed")
		if GameData.is_unlocked("crit"):
			crit_chance += 10
	else:
		max_health += int(ms.get("h", 0))
		damage += int(ms.get("d", 0))
		max_armor += int(ms.get("a", 0))
		speed += int(ms.get("s", 0))
		if int(ms.get("c", 0)) != 0:
			crit_chance += 10
	# Présage de run (boon) : bonus de dégâts / vitesse éventuel.
	damage *= GameData.omen_dmg_mult()
	speed *= GameData.omen_speed_mult()
	# P3 — plafonds de stats : crit jamais garanti, vitesse contrôlable (anti-trivialisation).
	crit_chance = mini(crit_chance, GameData.MAX_CRIT_PCT)
	speed = minf(speed, GameData.MAX_PLAYER_SPEED)
	health = max_health
	armor = max_armor
	if player_class == GameData.PlayerClass.KNIGHT:
		obtain_shield(1)
	else:
		_refresh_shield_sprite()

func _setup_sprite() -> void:
	# Texture de classe (dédiée si présente) via le helper partagé (cf. GameData).
	var path := GameData.class_texture_path(player_class)
	var tex := load(path) as Texture2D
	if tex == null:
		path = "res://assets/textures/player.png"
		tex = load(path) as Texture2D
	_sprite.texture = tex
	_sprite.scale = Vector2(PLAYER_SCALE, PLAYER_SCALE) * Secret.player_scale()   # « Laboratoire » : taille (solo)
	# Bande horizontale de frames carrées (nb = largeur / hauteur).
	var sz := tex.get_size()
	_frame_count = int(sz.x / sz.y) if (sz.y > 0 and sz.x > sz.y) else 1
	_frame_count = max(1, _frame_count)
	_sprite.hframes = _frame_count
	_sprite.frame = 0
	# VRAIE normal map : éclairage par pixel par la torche (si fichier présent + lumières on).
	GameData.apply_normal_map(_sprite, path)
	_setup_hd_anim()

## Vraie animation image-par-image (pack dessiné Soldier). Le Sprite2D d'origine reste
## le porteur logique (frame/facing réseau) mais devient invisible ; _anim affiche l'art.
## Jeu d'animations dessinées par classe (packs LuizMelo CC0). Repli sur "soldier".
func _char_set_for_class() -> String:
	return GameData.class_char_set(player_class)   # source unique (cf. GameData.class_char_set)

func _setup_hd_anim() -> void:
	# ANTI-SUPERPOSITION (changement de classe dans le hub) : `_setup_sprite()` peut être rappelé pour
	# re-skinner le MÊME joueur. On libère d'abord l'ancienne anim HD (sinon la nouvelle classe se
	# dessine PAR-DESSUS l'ancienne, jamais détruite) et on restaure le Sprite porteur par défaut.
	# On masque avant de libérer pour éviter toute image de chevauchement pendant la frame de transition.
	if _anim != null and is_instance_valid(_anim):
		_anim.visible = false
		_anim.queue_free()
	_anim = null
	_sprite.visible = true
	if not GameData.hd_characters:
		return
	var set_name := _char_set_for_class()
	if not GameData.has_char_set(set_name):
		return
	var frames := GameData.build_char_frames(set_name)
	if frames == null:
		return
	_anim = AnimatedSprite2D.new()
	_anim.name = "HDAnim"
	_anim.sprite_frames = frames
	# Échelle par pack (tailles de cellule différentes : soldier 100px, wizard 190px).
	var sc := 1.35
	if set_name == "wizard": sc = 0.58          # cellule 190px (perso grand dans la cellule)
	elif set_name == "huntress": sc = 1.0       # cellule 150px
	elif set_name == "martial_hero": sc = 0.72  # cellule 200px
	elif set_name == "fantasy_warrior": sc = 0.9 # cellule 162px
	elif set_name == "hero_knight": sc = 0.78    # cellule 180px
	_anim.scale = Vector2(sc, sc)
	_anim.offset = Vector2(0, -10)     # cale les pieds près de l'origine du joueur
	_anim.z_index = _sprite.z_index
	_anim.animation = "idle"
	_anim.play("idle")
	add_child(_anim)
	_sprite.visible = false            # conservé pour la logique réseau, masqué visuellement
	_prev_anim_pos = global_position

func can_ever_dash() -> bool:
	# Assassin par défaut, OU déblocage « Bottes lestes » pour toutes les classes.
	return player_class == GameData.PlayerClass.ASSASSIN or GameData.is_unlocked("dash")

func is_invincible() -> bool:
	return _invincible_t > 0.0 or is_dashing

func _physics_process(delta: float) -> void:
	# Joueur distant : on n'exécute pas l'input ; la position vient du réseau.
	if _coop and not is_multiplayer_authority():
		global_position = global_position.lerp(_net_pos, 0.25)
		_sprite.flip_h = _remote_facing
		_sprite.frame = _remote_frame
		facing_left = _remote_facing
		_drive_anim()                 # vraie anim dessinée côté distant (basée position lissée)
		return

	# MORT (solo) : blocage au niveau LOGIQUE — aucune entrée, aucune attaque, aucun déplacement,
	# indépendamment de la pause de l'arbre. Empêche définitivement de « continuer à jouer après la mort ».
	if is_dead:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	# À terre : figé. Si personne ne me porte, je diffuse ma position ; si un allié me
	# porte, c'est LUI qui pilote ma position (net_carried_pos), je ne diffuse pas.
	if _coop and is_downed:
		if carried_by == 0:
			velocity = Vector2.ZERO
			move_and_slide()
			_net_sync.rpc(global_position, facing_left, _frame, false, attack_id, melee_rect, swing_dmg, swing_crit,
				aim_dir, shield_id, block_n, block_kind, weapon_type)
		return

	_tick_timers(delta)
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var moving := dir.length() > 0.01
	if moving:
		dir = dir.normalized()
		_last_move_dir = dir
		if not is_dashing and not is_attacking and not blocking:
			facing_left = dir.x < 0.0
	_update_aim(dir)
	_aim_mark.visible = aim_mark_visible()
	if _aim_mark.visible:
		_aim_mark.position = aim_dir * 54.0
		_aim_mark.rotation = aim_dir.angle()
		_aim_mark.color = aim_mark_color()

	# --- Dash (Assassin) : 0.3s d'invincibilité, recharge 10s ---
	if Input.is_action_just_pressed("dash") and can_ever_dash() and _dash_cd <= 0.0 and not is_dashing:
		is_dashing = true
		_dash_t = 0.3
		_dash_cd = _dash_max_cd * 0.7
		GameData.play_sfx("sfx_dash", -5.0)
		if not moving:
			_last_move_dir = Vector2.LEFT if facing_left else Vector2.RIGHT
		# Passif ASSASSIN « Frappe de l'ombre » : la prochaine attaque après un dash est critique.
		if player_class == GameData.PlayerClass.ASSASSIN:
			_shadow_ready = true
			_shadow_t = 0.7

	if is_dashing:
		_dash_t -= delta
		velocity = _last_move_dir * speed * 3.5
		# Traînée d'images rémanentes (feel du dash de l'Assassin).
		_afterimg_t -= delta
		if _afterimg_t <= 0.0:
			_afterimg_t = 0.04
			_spawn_afterimage()
		if _dash_t <= 0.0:
			is_dashing = false
	else:
		var target_vel := dir * ((block_slow() if blocking else 1.0) * speed * GameData.rfx.mul("speed") * (1.5 if _overdrive_t > 0.0 else 1.0))
		if Secret.slippery():
			velocity = velocity.lerp(target_vel, 0.06)   # « Laboratoire » : inertie glissante (solo)
		else:
			velocity = target_vel
		_animate(delta, moving)

	move_and_slide()
	_clamp_to_room()
	_update_visual()
	_update_camera_room()   # suit le joueur s'il change de salle (ex. salle de boss)
	_update_shake(delta)
	_flicker_torch(delta)
	_update_familiar(delta)
	if GameData.footprints and moving and not is_dashing:
		_footprint_t -= delta
		if _footprint_t <= 0.0:
			_footprint_t = 0.2
			_spawn_footprint()

	# Les coups partent vers la SOURIS (ou le stick, ou le pad tactile), lue au moment où ils sont lancés.
	var target := aim_point if aim_point != Vector2.INF else global_position + aim_dir * 200.0
	var touch_aim: bool = is_multiplayer_authority() and GameData.touch_aim_active
	var want_attack: bool = Input.is_action_pressed("attack")
	var want_shoot: bool = Input.is_action_pressed("shoot")
	var want_block: bool = Input.is_action_pressed("block")
	# Tactile actif : attaque/tir viennent UNIQUEMENT des pads. Android émule un clic souris à chaque
	# toucher (nécessaire aux menus) et « attack » est lié au clic gauche -> sans ce filtre, appuyer
	# sur « esquive » attaquerait aussi en direction du bouton.
	if GameData.touch_live:
		want_attack = GameData.touch_attack
		want_shoot = GameData.touch_shoot
	_update_guard(delta, want_block or (want_shoot and not has_ranged))
	if want_attack and not blocking:
		attack(target)
	# Tir : gâchette/bouton, OU au stick droit pour les classes à distance (twin-stick).
	if (want_shoot or (_aim_pad and has_ranged)) and not blocking:
		shoot(_aim_assist(target) if touch_aim or aim_point == Vector2.INF else target)
	if Input.is_action_just_pressed("active_item"):
		use_active_item()
	if not weapons.is_empty():           # plusieurs armes : changement à la volée
		if Input.is_action_just_pressed("weapon_next"):
			cycle_weapon(1)
		elif Input.is_action_just_pressed("weapon_prev"):
			cycle_weapon(-1)
		else:
			var wl := weapon_list()
			for i in mini(5, wl.size()):
				if Input.is_action_just_pressed("weapon_%d" % (i + 1)):
					choose_weapon(wl[i])

	# Dégâts au contact des ennemis (coop) : chaque joueur les subit chez lui
	# (santé propriétaire-autoritaire ; positions des ennemis synchronisées).
	if _coop and not is_invincible():
		for e in get_tree().get_nodes_in_group("enemies"):
			var reach: float = e.contact_dist() if e.has_method("contact_dist") else 46.0
			if global_position.distance_to(e.global_position) < reach:
				take_damage(int(e.damage), (global_position - e.global_position).normalized() * 250.0)
				break

	# Si je porte un allié, je pilote sa position (au-dessus de moi).
	if _coop and carrying != 0:
		var ally := get_parent().get_node_or_null(str(carrying))
		if ally:
			ally.net_carried_pos.rpc(global_position + Vector2(0, -54))

	# Diffuse ma position/état d'attaque aux autres joueurs (l'hôte s'en sert pour
	# résoudre la mêlée contre les ennemis).
	if _coop:
		_net_sync.rpc(global_position, facing_left, _frame, is_attacking, attack_id, melee_rect, swing_dmg, swing_crit,
			_attack_dir if not blocking else aim_dir, shield_id if not blocking else -shield_id, block_n, block_kind, weapon_type)

## Direction des coups et du bouclier : pad tactile > manette (stick droit, sinon déplacement) > souris.
## Au clavier, les touches ne font QUE déplacer : on peut reculer en frappant ou en bloquant devant soi.
func _update_aim(move: Vector2) -> void:
	_aim_pad = false
	aim_point = Vector2.INF
	var st := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if GameData.touch_aim_active:
		var ta: Vector2 = GameData.touch_aim
		if ta.length() < 0.2:           # simple appui : ennemi le plus proche
			var near := _nearest_enemy_pos(520.0)
			ta = (near - global_position) if near != Vector2.INF else _last_move_dir
		aim_dir = ta.normalized()
	elif GameData.touch_live:
		# Au doigt, la garde n'a pas de pad de visée : le bouclier fait face au danger le plus proche.
		var foe := _nearest_enemy_pos(420.0) if blocking or Input.is_action_pressed("block") else Vector2.INF
		if foe != Vector2.INF:
			aim_dir = (foe - global_position).normalized()
		elif move.length() > 0.01:
			aim_dir = move.normalized()
	elif st.length() > maxf(0.3, GameData.stick_deadzone):
		aim_dir = st.normalized()
		_aim_pad = true
	elif GameData.using_gamepad:
		if move.length() > 0.01 and not blocking:
			aim_dir = move.normalized()
	else:
		var m := mouse_world()
		if m.distance_to(global_position) > 10.0:   # curseur SUR le héros : on garde la dernière direction
			aim_point = m
			aim_dir = (m - global_position).normalized()

func aim_mark_visible() -> bool:
	return GameData.aim_marker and not is_dead and not is_downed and not GameData.touch_live \
		and (not _coop or is_multiplayer_authority())

func aim_mark_color() -> Color:
	if _guard_broken > 0.0:
		return Color(1.0, 0.35, 0.3, 0.75)
	return Color(0.6, 0.85, 1.0, 0.9) if blocking else Color(1.0, 0.93, 0.75, 0.6)

## Point du monde sous la souris. En NEXT, la 3D projette le curseur sur le sol (caméra inclinée) ;
## en OG, la caméra 2D suffit.
func mouse_world() -> Vector2:
	if GameData.next_active:
		var st := get_tree().get_first_node_in_group("next_stage")
		if st != null:
			var p: Vector2 = st.mouse_to_world()
			if p != Vector2.INF:
				return p
	return get_global_mouse_position()

# ------------------------------------------------------------------ bouclier
func guard_max() -> float:
	if shield_id == 0:
		return 0.0
	return float(ARS.SHIELDS[shield_id].guard) + GameData.meta_bonus("guard") + 8.0 * mini(relics.count("armor"), 5)

func block_slow() -> float:
	return float(ARS.SHIELDS.get(shield_id, {}).get("slow", 1.0))

func obtain_shield(id: int, equip := true) -> void:
	if not ARS.SHIELDS.has(id):
		return
	if not id in shields:
		shields.append(id)
	if equip:
		equip_shield(id)

## Équipe un bouclier POSSÉDÉ (0 = aucun). Son bonus d'armure suit l'équipement.
func equip_shield(id: int) -> bool:
	if id != 0 and not id in shields:
		return false
	if id != shield_id:
		var d: int = int(ARS.SHIELDS.get(id, {}).get("armor", 0)) - int(ARS.SHIELDS.get(shield_id, {}).get("armor", 0))
		max_armor = maxi(0, max_armor + d)
		armor = clampi(armor + maxi(0, d), 0, max_armor)
		var r := guard / maxf(1.0, guard_max()) if shield_id != 0 else 1.0
		shield_id = id
		guard = guard_max() * r
	blocking = false
	_refresh_shield_sprite()
	return true

func _update_guard(delta: float, want: bool) -> void:
	_riposte_t = maxf(0.0, _riposte_t - delta)
	_guard_broken = maxf(0.0, _guard_broken - delta)
	var on: bool = want and shield_id != 0 and _guard_broken <= 0.0 and not is_dashing and _attack_t <= 0.0
	if on and not blocking:
		_block_t = 0.0
		GameData.play_sfx("sfx_shield", -14.0)
	blocking = on
	_block_t += delta
	if blocking:
		_guard_wait = 0.7
		facing_left = aim_dir.x < 0.0 if absf(aim_dir.x) > 0.1 else facing_left
	else:
		_guard_wait -= delta
		if _guard_wait <= 0.0 and _guard_broken <= 0.0:
			guard = minf(guard_max(), guard + (16.0 + guard_max() * 0.12) * delta)
	_refresh_shield_sprite()

## Nature d'un coup reçu, pour le bouclier. HIT_DIRECT : mêlée, contact, projectile (il a une direction).
## HIT_ZONE : explosion, zone de boss (souvent centrée SOUS le héros). HIT_HEAVY : charge ou coup écrasant.
enum { HIT_DIRECT, HIT_ZONE, HIT_HEAVY }
const ZONE_BLOCK := 0.6              # part du blocage conservée contre une zone
const HEAVY_COST := 1.6              # un coup écrasant use davantage la garde
const EDGE_ARC := 25.0               # au bord du bouclier : coup à demi paré

## Qualité de la couverture (0 à 1) d'un coup poussant vers `knockback` : 1 de face, 0,5 au bord, 0 de
## côté et de dos. Une zone qui éclate sous les pieds n'a pas de direction : on s'abrite dessous.
func block_cover(knockback: Vector2, kind: int, from_center: float = INF) -> float:
	if kind == HIT_ZONE and (knockback.length() < 1.0 or from_center < 70.0):
		return 1.0
	if knockback.length() < 1.0:
		return 0.0                       # poison, pics, pacte : rien à bloquer
	var off := rad_to_deg(absf(aim_dir.angle_to(-knockback)))
	var arc := float(ARS.SHIELDS[shield_id].arc)
	return 1.0 if off <= arc else (0.5 if off <= arc + EDGE_ARC else 0.0)

## Part des dégâts arrêtée par le bouclier équipé (0 à 0,95).
func block_power() -> float:
	var cut := float(ARS.SHIELDS[shield_id].block)
	return minf(0.95, cut + 0.08) if player_class == GameData.PlayerClass.KNIGHT else cut

## Passe le coup par le bouclier levé. Renvoie les dégâts RESTANTS ; `block_n` avance si le coup a été
## paré, même en partie. Ordre complet : parade à l'épée, bouclier, relique d'écu, effet de salle, armure, Garde.
func _block_damage(dmg: int, knockback: Vector2, kind: int, from_center: float) -> int:
	if not blocking or shield_id == 0 or dmg <= 0:
		return dmg
	var cover := block_cover(knockback, kind, from_center)
	if cover <= 0.0:
		return dmg
	var sh: Dictionary = ARS.SHIELDS[shield_id]
	block_n += 1
	var at := global_position + aim_dir * 30.0
	if _block_t <= PERFECT_WINDOW and cover >= 1.0 and kind != HIT_ZONE:
		block_kind = 2
		_riposte_t = 1.2
		guard = minf(guard_max(), guard + 12.0)
		if int(sh.get("heal", 0)) > 0:
			heal(int(sh.heal))
		if bool(sh.get("reflect", false)):
			_shot_crit = false
			_spawn_proj(aim_dir, 620.0, mini(dmg * 3, 400), 0, true)
		GameData.play_sfx("sfx_parry", -2.0)
		GameData.spawn_floating_text(get_parent(), at, GameData.L("shield_perfect"), Color(1.0, 0.9, 0.5), 30)
		if not _coop and GameData.hit_stop:
			GameData.do_hit_stop(0.25, 0.07)
		GameData.rumble(0.2, 0.5, 0.12)
		return 0
	block_kind = 1
	var cut := block_power() * cover * (ZONE_BLOCK if kind == HIT_ZONE else 1.0)
	var left := int(round(dmg * (1.0 - cut)))
	# La garde s'use de ce qu'elle arrête. Pleine, elle encaisse toujours au moins un coup : sinon, aux
	# boucles NG+, tout coup de boss la briserait au premier contact.
	var fresh := guard >= guard_max() * 0.95
	guard -= (dmg - left) * (HEAVY_COST if kind == HIT_HEAVY else 1.0)
	if fresh:
		guard = maxf(guard, 1.0)
	_guard_wait = 1.0
	velocity += knockback * (0.6 if kind == HIT_HEAVY else 0.35)
	shake(7.0 if kind == HIT_HEAVY else 4.0)
	GameData.rumble(0.25, 0.3, 0.1)
	if guard <= 0.0:
		guard = 0.0
		block_kind = 3
		_guard_broken = 2.5
		blocking = false
		GameData.play_sfx("sfx_guard_break", -1.0)
		GameData.spawn_floating_text(get_parent(), at, GameData.L("shield_break"), Color(1.0, 0.4, 0.3), 30)
	else:
		GameData.play_sfx("sfx_block", -3.0)
		GameData.spawn_floating_text(get_parent(), at, "%s -%d" % [GameData.L("shield_block"), dmg - left], Color(0.65, 0.85, 1.0), 24)
	return left

## Bouclier dessiné (OG) : au côté au repos, en avant pendant la garde, éclat à la parade.
func _refresh_shield_sprite() -> void:
	if _shield_spr == null:
		return
	_shield_spr.visible = shield_id != 0 and not is_dead and not is_downed
	if not _shield_spr.visible:
		return
	_shield_spr.texture = GameData.shield_texture(shield_id)
	var side := -1.0 if facing_left else 1.0
	if blocking:
		_shield_spr.position = _shield_spr.position.lerp(aim_dir * 26.0 + Vector2(0, -2), 0.5)
		_shield_spr.scale = _shield_spr.scale.lerp(Vector2(1.25, 1.25), 0.4)
		_shield_spr.show_behind_parent = aim_dir.y < -0.6
	else:
		_shield_spr.position = _shield_spr.position.lerp(Vector2(-11.0 * side, 6.0), 0.3)
		_shield_spr.scale = _shield_spr.scale.lerp(Vector2(0.8, 0.8), 0.3)
		_shield_spr.show_behind_parent = false
	_shield_spr.modulate = Color(1, 1, 1, 0.45) if _guard_broken > 0.0 else Color.WHITE

## Anti-triche (Phase 3). L'hôte reçoit du propriétaire sa position ET son coup de mêlée résolu
## (architecture de parité des passifs). Un client MODIFIÉ peut forger ces valeurs. L'hôte pose
## donc une BORNE de sécurité (très généreuse : jamais atteinte par un build légitime) et
## JOURNALISE l'anomalie — SANS sanction automatique. Ne touche pas le solo (attack() local).
const AC_MAX_SWING := 5000    # coup de mêlée absurde au-delà (reliques empilées restent < ~1000)
const AC_MAX_SPEED := 1400.0  # px/s : course (~250) + dash/recul très au-dessus -> suspect si SOUTENU
var _ac_last_pos := Vector2.ZERO
var _ac_last_t := 0.0
var _ac_move_strikes := 0

## `now` : horodatage en secondes ; -1 = lire l'horloge (le défaut en jeu). Paramétrable pour les tests.
func _ac_check(pos: Vector2, sdmg: int, now: float = -1.0) -> void:
	if sdmg > AC_MAX_SWING or sdmg < 0:
		GameData.sec_log("swing_forged", _net_id, "sdmg=%d" % sdmg)
	if now < 0.0:
		now = float(Time.get_ticks_msec()) / 1000.0
	# Vitesse impossible SOUTENUE : un pic isolé (téléport de porte, dash, lag) est ignoré ;
	# seuls 5 syncs consécutifs au-dessus du plafond déclenchent une trace (anti faux positif).
	if _ac_last_t > 0.0:
		var dt := now - _ac_last_t
		if dt > 0.02 and dt < 1.0:
			var sp := _ac_last_pos.distance_to(pos) / dt
			if sp > AC_MAX_SPEED:
				_ac_move_strikes += 1
				if _ac_move_strikes >= 5:
					GameData.sec_log("speed_anomaly", _net_id, "v=%.0f" % sp)
					_ac_move_strikes = 0
			else:
				_ac_move_strikes = 0
	_ac_last_pos = pos
	_ac_last_t = now

## Zone de mêlée annoncée par un client : la plus grande arme frappe un carré de 128 px centré à
## 50 px du joueur (Arsenal, `reach`/`area`). Au-delà (marge comprise), la zone est ramenée à la
## taille maximale autour du joueur : sinon un client modifié touchait toute la salle d'un coup.
const AC_MELEE_SIDE := 160.0
const AC_MELEE_OFFSET := 110.0
## Cadence de coups : l'Assassin au plus court (0,2 s × 0,6 forge × 0,56 effets de salle) frappe
## ~15 fois par seconde ; au-delà, un identifiant de coup neuf à chaque synchro = coups en rafale.
const AC_SWING_RATE := 20.0
const AC_SWING_BURST := 5.0

func _ac_melee_rect(pos: Vector2, r: Rect2) -> Rect2:
	var ok := pos.is_finite() and r.position.is_finite() and r.size.is_finite() \
		and r.size.x >= 0.0 and r.size.y >= 0.0 and r.size.x <= AC_MELEE_SIDE and r.size.y <= AC_MELEE_SIDE
	if ok and r.get_center().distance_to(pos) <= AC_MELEE_OFFSET:
		return r
	GameData.sec_log("melee_forged", _net_id, "zone %s" % str(r.size))
	if not pos.is_finite():
		return Rect2()
	var off: Vector2 = (r.get_center() - pos) if r.position.is_finite() and r.size.is_finite() else Vector2.ZERO
	var side := clampf(minf(r.size.x, r.size.y) if r.size.is_finite() else 0.0, 0.0, AC_MELEE_SIDE)
	var c: Vector2 = pos + off.limit_length(AC_MELEE_OFFSET)
	return Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side))

@rpc("authority", "unreliable_ordered", "call_remote")
func _net_sync(pos: Vector2, facing: bool, frame: int, attacking: bool, aid: int, mrect: Rect2, sdmg: int = 0, scrit: bool = false,
		adir: Vector2 = Vector2.RIGHT, sh: int = 0, bn: int = 0, bk: int = 0, wt: int = 0) -> void:
	weapon_type = clampi(wt, 0, 9)      # (affichage : arme tenue par ce joueur)
	_attack_dir = adir
	aim_dir = adir
	shield_id = absi(sh) if ARS.SHIELDS.has(absi(sh)) else 0    # signe négatif = garde levée
	blocking = sh < 0 and shield_id != 0
	block_n = bn
	block_kind = bk
	_refresh_shield_sprite()
	var host: bool = NetManager.active and multiplayer.is_server()
	if host:
		_ac_check(pos, sdmg)          # observe + journalise (sans sanction)
	_net_pos = pos
	_remote_facing = facing
	_remote_frame = frame
	if host and aid != attack_id and not NetManager.net_budget(_net_id, "swing", AC_SWING_RATE, AC_SWING_BURST):
		aid = attack_id               # coup trop rapproché : reporté (l'identifiant reste l'ancien)
		if NetManager.net_budget(_net_id, "swing_log", 1.0, 1.0):
			GameData.sec_log("swing_flood", _net_id, "cadence de coups dépassée")
	if host:
		mrect = _ac_melee_rect(pos, mrect)
	is_attacking = attacking
	attack_id = aid
	melee_rect = mrect
	# Coup résolu par le propriétaire -> l'hôte l'applique, mais BORNÉ (barrière dure anti-forge).
	swing_dmg = clampi(sdmg, 0, AC_MAX_SWING) if host else sdmg
	swing_crit = scrit

func _tick_timers(delta: float) -> void:
	if _invincible_t > 0.0: _invincible_t -= delta
	if _hurt_anim_t > 0.0: _hurt_anim_t -= delta
	if _attack_t > 0.0: _attack_t -= delta
	else: is_attacking = false
	if _shoot_t > 0.0: _shoot_t -= delta
	if _dash_cd > 0.0: _dash_cd -= delta
	if _shadow_t > 0.0:
		_shadow_t -= delta
		if _shadow_t <= 0.0: _shadow_ready = false   # fenêtre de Frappe de l'ombre expirée
	if _active_cd > 0.0: _active_cd -= delta / GameData.rfx.mul("cd")   # effet de salle : recharges
	if _dash_cd > 0.0 and GameData.rfx.mul("cd") != 1.0:
		_dash_cd -= delta * (1.0 / GameData.rfx.mul("cd") - 1.0)
	if _shield_t > 0.0: _shield_t -= delta
	if _overdrive_t > 0.0: _overdrive_t -= delta
	# Berserker & Paladin : régénération passive (le Paladin, plus lent mais plus tanky).
	if (player_class == GameData.PlayerClass.BERSERKER or player_class == GameData.PlayerClass.PALADIN) \
			and health > 0 and health < max_health:
		_regen_t += delta
		if _regen_t >= 1.0:
			_regen_t = 0.0
			heal(1 if player_class == GameData.PlayerClass.PALADIN else 2)
	# Relique « Ankh Régénérant » : régén lente pour TOUTE classe (cumulable avec ci-dessus).
	if "regen" in relics and health > 0 and health < max_health:
		_relic_regen_t += delta
		if _relic_regen_t >= 2.0:
			_relic_regen_t = 0.0
			heal(1)

func _animate(delta: float, moving: bool) -> void:
	if moving:
		_anim_t += delta
		if _anim_t >= 0.08:
			_anim_t = 0.0
			_frame = (_frame + 1) % _frame_count
		_sprite.frame = _frame
	else:
		_frame = 0
		_sprite.frame = 0

func _clamp_to_room() -> void:
	var m := GameData.WALL_MARGIN
	var s := GameData.ROOM_SIZE
	var ox := GameData.room_index_at(global_position.x) * GameData.room_stride()
	global_position.x = clampf(global_position.x, ox + m, ox + s.x - m)
	global_position.y = clampf(global_position.y, m, s.y - m)

## Recale les limites de la caméra locale sur la salle courante (suit les changements
## de salle, ex. téléportation vers la salle de boss en coop).
func _update_camera_room() -> void:
	if not _camera.is_current():
		return
	var ox := int(GameData.room_index_at(global_position.x) * GameData.room_stride())
	_camera.limit_left = ox
	_camera.limit_right = ox + int(GameData.ROOM_SIZE.x)

func _update_visual() -> void:
	if is_downed:
		_drive_anim()
		return                     # apparence "à terre" gérée par net_set_downed
	_sprite.flip_h = facing_left
	if is_dashing:
		_sprite.modulate = Color(0.6, 0.6, 1.0, 0.7)
	elif _invincible_t > 0.0:
		_sprite.modulate = Color(1, 0.4, 0.4) if int(_invincible_t * 10) % 2 == 0 else _class_tint
	else:
		_sprite.modulate = _class_tint
	_drive_anim()

## Pilote la vraie animation dessinée à partir de l'état du joueur (local ET distant :
## le "déplacement" est mesuré sur le déplacement réel de position, valable pour la
## position réseau lissée comme pour le mouvement local).
func _drive_anim() -> void:
	if _anim == null:
		return
	_anim.flip_h = facing_left
	_anim.modulate = _sprite.modulate          # reprend teinte classe/dash/invuln
	_anim.rotation = _sprite.rotation          # couché quand à terre
	var moved := global_position.distance_to(_prev_anim_pos)
	_prev_anim_pos = global_position
	var want := "idle"
	if is_downed:
		want = "death"
	elif _hurt_anim_t > 0.0:
		want = "hurt"
	elif is_attacking or _attack_t > 0.0:
		want = "attack"
	elif moved > 0.4:
		want = "walk"
	if _anim.animation != want or not _anim.is_playing():
		_anim.play(want)

func attack(target: Vector2) -> void:
	if is_dead or is_downed or is_dashing or _attack_t > 0.0:
		return
	is_attacking = true
	attack_id += 1
	# Résolution du coup UNE seule fois ici (propriétaire-autoritaire) : passifs + reliques.
	# Frappe de l'ombre (Assassin, après dash) = critique garanti + bonus de dégâts ;
	# Rage (Berserker) via class_atk_mult ; crit normal sinon.
	var shadow: bool = consume_shadow_strike()
	var riposte: bool = _riposte_t > 0.0
	_riposte_t = 0.0
	swing_crit = shadow or riposte or roll_crit()
	var pace := _pace(true)
	var smult: float = GameData.SHADOW_MULT if shadow else (GameData.CRIT_MULT if swing_crit else 1.0)
	smult *= class_atk_mult()
	# Maîtrise/rune d'arme (forgeron) : multiplicateur de dégâts propre au type d'arme.
	var wpn: Dictionary = ARS.wpn(weapon_type)
	var melee_wpn: bool = bool(wpn.get("melee", false))
	# Une arme de TIR n'alourdit pas la frappe de mêlée de son porteur (comportement d'origine).
	var wmult: float = GameData.weapon_dmg_mult(weapon_type) / (1.0 if melee_wpn else float(wpn.get("dmg", 1.0)))
	swing_dmg = int(eff_damage() * smult * pace * wmult * _synergy())
	# Identité sonore par classe (mêlée lourde / taillade vive) + proc « Frappe de l'ombre ».
	GameData.play_sfx(_melee_sfx())
	if shadow:
		GameData.play_sfx("sfx_shadow", -3.0)
	if "lifesteal" in relics:            # Amulette Vampirique : soin à chaque coup
		_leech_heal(2.0 * pace)
	if GameData.weapon_leech(weapon_type) > 0:   # Rune Vampirique : soin par attaque
		_leech_heal(GameData.weapon_leech(weapon_type) * pace * (2.0 if weapon_type == Weapon.REAPER and "lifesteal" in relics else 1.0))
	var spd := 0.2 if player_class == GameData.PlayerClass.ASSASSIN else 0.4
	spd *= GameData.weapon_cooldown_mult(weapon_type) / (1.0 if melee_wpn else float(wpn.get("cd", 1.0))) * GameData.rfx.mul("cd")   # forge + effet de salle
	_parry_pad = spd * (pace - 1.0)
	spd *= pace
	_swing_len = spd
	_attack_t = spd
	var dir := (target - global_position).normalized()
	_attack_dir = dir
	if absf(dir.x) > 0.1:
		facing_left = dir.x < 0.0
	# Zone de frappe : devant soi, dans la direction choisie, selon l'arme (ou la classe).
	var ra := melee_reach()
	var center := global_position + dir * ra.x
	melee_rect = Rect2(center - Vector2(ra.y, ra.y) * 0.5, Vector2(ra.y, ra.y))
	if bool(wpn.get("wave", false)):     # onde maudite
		_shot_crit = swing_crit
		_spawn_proj(dir, 520.0, maxi(1, int(swing_dmg * 0.4)), 0, true)
	if bool(wpn.get("stagger", false)):
		shake(6.0)
	_play_slash(dir, spd)

## (distance du centre du coup, côté de la zone touchée) en pixels.
func melee_reach() -> Vector2:
	var w: Dictionary = ARS.wpn(weapon_type)
	if w.has("reach"):
		return Vector2(float(w.reach), float(w.area))
	match player_class:
		GameData.PlayerClass.ASSASSIN: return Vector2(30, 46)
		GameData.PlayerClass.BERSERKER, GameData.PlayerClass.PALADIN: return Vector2(38, 64)
		GameData.PlayerClass.KNIGHT: return Vector2(36, 56)
	return Vector2(30, 46)

## Accords entre armes, boucliers et reliques.
func _synergy() -> float:
	match weapon_type:
		Weapon.HAMMER: return 1.0 + 0.1 * mini(3, relics.count("armor"))
		Weapon.CURSEBLADE: return 1.15 if shield_id == 6 else 1.0
	return 1.0

## Animation de slash : le croissant balaie dans la direction visée puis s'estompe.
func _play_slash(dir: Vector2, dur: float) -> void:
	if _slash == null or not is_instance_valid(_slash):
		return
	var a := dir.angle()
	_slash.position = dir * 30.0
	_slash.rotation = a - 0.6
	var ks := melee_reach().y / 46.0
	_slash.scale = Vector2(0.9, 0.9) * ks
	var wc: Color = ARS.wpn(weapon_type).get("col", _class_tint) if ARS.is_melee(weapon_type) else _class_tint
	_slash.modulate = Color(wc.r, wc.g, wc.b, 0.95)
	_slash.visible = true
	var tw := _slash.create_tween()
	tw.tween_property(_slash, "rotation", a + 0.6, dur)
	tw.parallel().tween_property(_slash, "scale", Vector2(1.35, 1.35) * ks, dur)
	tw.parallel().tween_property(_slash, "modulate:a", 0.0, dur)
	tw.tween_callback(func(): _slash.visible = false)

func can_shoot() -> bool:
	return has_ranged and _shoot_t <= 0.0

## Coup critique : selon crit_chance (%). Vrai = dégâts doublés + feedback (gros nombre orange).
func roll_crit() -> bool:
	if Secret.always_crit():
		return true
	# Maîtrise/rune d'arme du forgeron : bonus de critique propre au type d'arme équipé.
	var c: int = mini(crit_chance + GameData.weapon_crit_bonus(weapon_type), GameData.MAX_CRIT_PCT)
	return c > 0 and randi() % 100 < c

var _shot_crit := false        # le tir courant est-il critique (propagé au projectile)

func shoot(target: Vector2) -> void:
	if is_dead or is_downed or is_dashing or not can_shoot():
		return
	var dir := (target - global_position).normalized()
	_muzzle_flash(dir)                    # éclat de départ au canon (feel du tir)
	GameData.play_sfx(_shoot_sfx(), -4.0) # identité sonore du tir par classe
	var pace := _pace(false)
	if GameData.weapon_leech(weapon_type) > 0:   # Rune Vampirique : soin par salve
		_leech_heal(GameData.weapon_leech(weapon_type) * pace)
	# Maîtrise/rune d'arme (forgeron) : multiplicateur de dégâts propre au type d'arme.
	var native: bool = player_class == GameData.PlayerClass.MAGE or player_class == GameData.PlayerClass.RANGER
	var dmg := int(pace * eff_damage() * (1.3 if _overdrive_t > 0.0 else 1.0) * (1.0 if native else GameData.FOUND_WEAPON_MULT) * class_atk_mult() * GameData.weapon_dmg_mult(weapon_type))
	_shot_crit = roll_crit()
	# Passif MAGE « Canalisation » : chaque 4e projectile est un critique garanti (rythme).
	if player_class == GameData.PlayerClass.MAGE:
		_mage_charge += 1
		if _mage_charge >= 4:
			_mage_charge = 0
			_shot_crit = true
	if _shot_crit:
		dmg = int(dmg * GameData.CRIT_MULT)
	var cooldown := 0.5
	# Relique Œil Multiple : 2 projectiles latéraux en plus PAR exemplaire (cumulable). Les paires
	# s'écartent davantage à chaque copie (éventail), de sorte qu'un 2e/3e exemplaire compte vraiment.
	var ms_copies: int = mini(relics.count("multishot"), GameData.MULTISHOT_MAX)
	var side_dmg: int = maxi(1, int(dmg * GameData.MULTISHOT_SIDE))
	for i in ms_copies:
		var spread: float = 0.22 + 0.16 * i
		_spawn_proj(dir.rotated(spread), 400.0, side_dmg)
		_spawn_proj(dir.rotated(-spread), 400.0, side_dmg)
	# Rôdeur : volée de 3 flèches rapide (arme de base). Équilibrage (sim moteur : le Rôdeur
	# sortait à +114 % du DPS médian avec 3 flèches à PLEIN dégât) -> chaque flèche à 50 % des
	# dégâts : la volée reste gratifiante (~1,5× une frappe) sans écraser les autres classes.
	if player_class == GameData.PlayerClass.RANGER and weapon_type == Weapon.BASIC:
		var arrow_dmg: int = maxi(1, int(dmg * 0.5))
		for a in [-0.13, 0.0, 0.13]:
			_spawn_proj(dir.rotated(a), 480.0, arrow_dmg, 0, false, true)
		cooldown = 0.35
		if _overdrive_t > 0.0:
			cooldown *= 0.65
		cooldown *= GameData.weapon_cooldown_mult(weapon_type) * GameData.rfx.mul("cd") * pace
		_shot_len = cooldown
		_shoot_t = cooldown
		return
	match weapon_type:
		Weapon.SHOTGUN:
			# P4 anti-domination : la shotgun ressortait au-dessus des autres à bout portant
			# (~2,5× la BASIC, tous plombs au contact). On garde la gerbe de 4 plombs (identité /
			# ressenti) mais on ralentit la cadence 0,8→1,0 s -> ~2,0× : meilleur burst rapproché
			# du jeu, récompense la prise de risque au contact, sans écraser les autres armes.
			cooldown = 1.0
			for i in 4:
				var spread := randf_range(-0.25, 0.25)
				_spawn_proj(dir.rotated(spread), 380.0, dmg)
		Weapon.LASER:
			cooldown = 0.3
			_spawn_proj(dir, 800.0, dmg)
		Weapon.BOOMERANG:
			cooldown = 0.6
			_spawn_proj(dir, 320.0, dmg, 4)
		Weapon.PIERCER:
			# Trait perforant : rapide, traverse les ennemis.
			cooldown = 0.45
			_spawn_proj(dir, 700.0, dmg, 0, true)
		Weapon.VOIDBOW:
			cooldown = 1.0          # (× 0,6 de l'arme, cf. Arsenal)
			for a in [-0.16, 0.0, 0.16]:
				_spawn_proj(dir.rotated(a), 640.0, dmg, 0, true)
		Weapon.STARSTAFF:
			cooldown = 1.0
			var n := 5 + mini(3, relics.count("multishot"))
			for i in n:
				_spawn_proj(dir.rotated((i - (n - 1) * 0.5) * 0.17), 430.0, maxi(1, int(dmg * 0.75)), 2)
		_:
			_spawn_proj(dir, 400.0, dmg)
	if _overdrive_t > 0.0:
		cooldown *= 0.65
	cooldown *= GameData.weapon_cooldown_mult(weapon_type) * GameData.rfx.mul("cd") * pace
	_shot_len = cooldown
	_shoot_t = cooldown

## En solo : spawn local. En coop : demande à l'hôte de spawner (host-autoritaire).
func _spawn_proj(dir: Vector2, spd: float, dmg: int, bounces: int = 0, piercing := false, arrow := false) -> void:
	if _coop:
		var cw := get_tree().get_first_node_in_group("coop_world")
		if cw:
			if multiplayer.is_server():
				cw.request_projectile(global_position, dir, spd, dmg, bounces, _net_id, arrow, _shot_crit, weapon_type)   # hôte : direct
			else:
				cw.rpc_id(1, "request_projectile", global_position, dir, spd, dmg, bounces, _net_id, arrow, _shot_crit, weapon_type)
		return
	var proj := PROJECTILE_SCENE.instantiate()
	proj.setup(global_position, dir, spd, dmg, true)
	proj.bounces_left = bounces
	proj.piercing = piercing
	proj.arrow = arrow
	proj.crit = _shot_crit
	proj.set_meta("wpn", weapon_type)     # apparence du tir (jamais lu par la simulation)
	if projectile_parent:
		projectile_parent.add_child(proj)
	else:
		get_parent().add_child(proj)

## Obtient une arme (coffre, marchand…) et l'équipe. Les armes déjà trouvées restent disponibles.
func set_weapon_type(t: int) -> void:
	if t > 0 and not t in weapons:
		weapons.append(t)
	equip_weapon(t)

## Équipe une arme POSSÉDÉE (0 = arme de classe). Renvoie faux si elle n'a pas été trouvée.
func equip_weapon(t: int) -> bool:
	if t != 0 and not t in weapons:
		return false
	weapon_type = t
	has_ranged = (t > 0 and not ARS.is_melee(t)) or _class_ranged
	return true

## Armes disponibles, dans l'ordre : arme de classe puis armes trouvées.
func weapon_list() -> Array:
	return [0] + weapons

## Arme suivante / précédente (touche, molette, manette, tactile).
func cycle_weapon(step: int) -> void:
	var l := weapon_list()
	if l.size() < 2:
		return
	choose_weapon(l[posmod(l.find(weapon_type) + step, l.size())])

func choose_weapon(t: int) -> void:
	if t == weapon_type or is_dead or is_downed or not equip_weapon(t):
		return
	GameData.play_ui()
	GameData.spawn_floating_text(get_parent(), global_position + Vector2(0, -60), GameData.weapon_label(t), Color(1.0, 0.88, 0.5), 26)

func set_active_item(t: int) -> void:
	active_item = t
	_active_cd = 0.0

## Reliques dont l'effet serait NUL pour ce joueur car la stat est déjà au plafond P3
## (vitesse MAX_PLAYER_SPEED, critique MAX_CRIT_PCT) : écartées du tirage (ramassage « mort »).
func capped_relics() -> Array:
	var out: Array = []
	if speed >= GameData.MAX_PLAYER_SPEED:
		out.append("speed")
	if crit_chance >= GameData.MAX_CRIT_PCT:
		out.append("crit")
	return out

## Reçoit une relique passive : effet appliqué immédiatement (les stats se cumulent).
## `restore` = ré-application d'une relique DÉJÀ obtenue (stuff conservé entre mondes, reprise de
## run) : effet rejoué, mais ni comptée à nouveau pour le succès « collection », ni SFX.
## Équipement de la descente, tel qu'il passe au monde suivant (solo et coop).
func loadout() -> Dictionary:
	return {"relics": relics.duplicate(), "weapon": weapon_type, "weapons": weapons.duplicate(),
		"shields": shields.duplicate(), "shield": shield_id, "item": active_item, "bombs": bombs, "gold": gold}

func grant_relic(id: String, restore := false) -> void:
	relics.append(id)
	if not restore:
		GameData.meta_add("relics_collected")    # succès collection
		GameData.play_sfx("sfx_powerup", -3.0)   # SFX d'obtention de relique (généré)
	match id:
		"speed": speed = minf(speed + 40.0, GameData.MAX_PLAYER_SPEED)   # P3 : borné (jouabilité)
		"health": max_health += 40; health += 40; health_changed.emit(health, max_health)
		"damage": damage += 8.0
		"crit": crit_chance = mini(crit_chance + 15, GameData.MAX_CRIT_PCT)  # P3 : crit jamais garanti
		"armor": max_armor += 8; armor += 8
		# "multishot"/"lifesteal" : drapeaux lus dans shoot()/attack()

## Assistance de visée (manette) : si un ennemi est proche et grossièrement dans l'axe
## visé, oriente légèrement la cible vers lui (tir/mêlée plus permissifs au stick).
func _aim_assist(target: Vector2) -> Vector2:
	var aim_dir := (target - global_position)
	if aim_dir.length() < 1.0:
		return target
	aim_dir = aim_dir.normalized()
	var best: Node2D = null
	var best_dot := 0.62                         # ~52° de tolérance
	for e in get_tree().get_nodes_in_group("enemies"):
		var to_e: Vector2 = e.global_position - global_position
		var d := to_e.length()
		if d < 24.0 or d > 700.0:
			continue
		var dot := aim_dir.dot(to_e / d)
		if dot > best_dot:
			best_dot = dot
			best = e
	if best:
		return target.lerp(best.global_position, 0.55)
	return target

## Position de l'ennemi vivant le plus proche dans `max_d` (Vector2.INF si aucun) : visée auto
## du « tap » tactile (sur mobile, viser précisément au doigt pendant un combat est peu fiable).
func _nearest_enemy_pos(max_d: float) -> Vector2:
	var best := Vector2.INF
	var best_d := max_d
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		var d: float = global_position.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e.global_position
	return best

## Objet actif prêt à l'emploi (pour l'indicateur HUD).
func active_item_ready() -> bool:
	return active_item != ActiveItem.NONE and _active_cd <= 0.0

## Secondes de recharge restantes (arrondi haut).
func active_item_cooldown() -> int:
	return int(ceil(_active_cd))

func use_active_item() -> void:
	if is_dead or is_downed or active_item == ActiveItem.NONE or _active_cd > 0.0:
		return
	match active_item:
		ActiveItem.MEDKIT: heal(40); _active_max_cd = 20.0; GameData.play_sfx("sfx_holy", -2.0)
		ActiveItem.SHIELD: _shield_t = 5.0; _active_max_cd = 15.0; GameData.play_sfx("sfx_shield", -2.0)
		ActiveItem.OVERDRIVE: _overdrive_t = 4.0; _active_max_cd = 25.0; GameData.play_sfx("sfx_powerup", -3.0)
		ActiveItem.BLINK:
			# Clignotement : téléportation dans la direction de visée + brève invincibilité.
			global_position += _last_move_dir * 260.0
			_clamp_to_room()
			_invincible_t = 0.6
			_active_max_cd = 8.0
	_active_cd = _active_max_cd

## Trace de pas éphémère (réglage « Traces de pas ») : petite marque qui s'estompe.
func _spawn_footprint() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var fp := Sprite2D.new()
	fp.texture = GameData.light_texture()
	fp.global_position = global_position + Vector2(randf_range(-4, 4), 14)
	fp.scale = Vector2(0.35, 0.22)
	fp.modulate = Color(0.15, 0.12, 0.1, 0.5)
	fp.z_index = -2
	parent.add_child(fp)
	var tw := fp.create_tween()
	tw.tween_property(fp, "modulate:a", 0.0, 0.9)
	tw.tween_callback(fp.queue_free)

## Image rémanente pendant le dash : un fantôme du sprite qui s'estompe (traînée).
func _spawn_afterimage() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var g := Sprite2D.new()
	g.texture = _sprite.texture
	g.hframes = _sprite.hframes
	g.frame = _sprite.frame
	g.flip_h = _sprite.flip_h
	g.scale = _sprite.scale
	g.global_position = global_position
	g.modulate = Color(0.6, 0.7, 1.0, 0.5)
	g.z_index = -1
	parent.add_child(g)
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.25)
	tw.tween_callback(g.queue_free)

## Éclat lumineux bref au canon quand on tire (feel du tir, classes à distance).
func _muzzle_flash(dir: Vector2) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var f := Sprite2D.new()
	f.texture = GameData.light_texture()
	f.modulate = Color(1.0, 0.9, 0.6, 0.9)
	f.scale = Vector2(0.8, 0.8)
	f.global_position = global_position + dir * 34.0
	f.z_index = 4
	parent.add_child(f)
	var tw := f.create_tween()
	tw.tween_property(f, "scale", Vector2(1.4, 1.4), 0.08)
	tw.parallel().tween_property(f, "modulate:a", 0.0, 0.12)
	tw.tween_callback(f.queue_free)

## Vacillement de la torche : légère variation d'énergie (flamme vivante).
func _flicker_torch(delta: float) -> void:
	if _torch == null or not is_instance_valid(_torch):
		return
	_torch_t += delta
	var f := 0.88 + 0.12 * (0.6 * sin(_torch_t * 11.0) + 0.4 * sin(_torch_t * 23.0 + 1.3))
	_torch.energy = TORCH_ENERGY * f

## Secousse de la caméra (réglage « Secousses écran »), déclenchée sur dégât/explosion.
func shake(amp: float) -> void:
	if GameData.screen_shake:
		_shake_amp = maxf(_shake_amp, amp * GameData.shake_intensity / 100.0)   # intensité réglable

func _update_shake(delta: float) -> void:
	if _camera == null:
		return
	if _shake_amp > 0.05:
		_camera.offset = Vector2(randf_range(-_shake_amp, _shake_amp), randf_range(-_shake_amp, _shake_amp))
		_shake_amp = move_toward(_shake_amp, 0.0, delta * 55.0)
	elif _camera.offset != Vector2.ZERO:
		_camera.offset = Vector2.ZERO

## `kind` : nature du coup (HIT_*). `from_center` : distance au centre de la zone, pour HIT_ZONE.
func take_damage(dmg: int, knockback: Vector2, kind: int = HIT_DIRECT, from_center: float = INF) -> void:
	if is_invincible() or is_downed or is_dead:   # un joueur mort/à terre ne subit plus rien
		return
	if is_attacking and _attack_t > 0.2 + _parry_pad:  # parry en plein swing
		GameData.play_sfx("sfx_shield", -6.0)   # cliquetis de parade
		return
	var blocked := block_n
	if kind == HIT_DIRECT and dmg >= int(max_health * 0.35):
		kind = HIT_HEAVY                   # tout coup qui emporte un tiers de la vie pèse sur la garde
	var left := _block_damage(dmg, knockback, kind, from_center)
	if block_n != blocked:                 # arrêté (en tout ou partie) par le bouclier tenu
		_invincible_t = 0.45 if block_kind != 2 else 0.6
		if left <= 0:
			return
		dmg = left
		knockback *= 0.3
	if _shield_t > 0.0:                    # bouclier : encaisse un coup
		_shield_t = 0.0
		_invincible_t = 1.0
		GameData.play_sfx("sfx_shield", -1.0)   # bouclier qui encaisse
		return
	var final_dmg := maxi(1, int(round(dmg * GameData.rfx.mul("taken")))) if dmg > 0 else 0   # effet de salle
	if armor > 0:
		var mitigated: int = min(final_dmg, armor * 5)
		armor -= max(1, mitigated / 5)
		final_dmg -= mitigated
	# Passif GUERRIER « Garde » : dégâts réduits sous 40 % de PV (dernier rempart).
	if player_class == GameData.PlayerClass.KNIGHT and health < max_health * 0.4:
		final_dmg = int(final_dmg * 0.65)
	if final_dmg > 0:
		health -= final_dmg
		# Berserker : grondement de Rage au passage sous 50 % de PV (le passif s'intensifie).
		if player_class == GameData.PlayerClass.BERSERKER and not _rage_announced \
				and health > 0 and health < max_health * 0.5:
			_rage_announced = true
			GameData.play_sfx("sfx_rage", -3.0)
		velocity += knockback
		shake(9.0)
		GameData.rumble(0.3, 0.6, 0.22)      # vibration manette sur dégât
		GameData.break_combo()               # se faire toucher casse le combo de kills
		GameData.boss_no_hit = false         # dégât subi → le combat de boss n'est plus « sans dégât »
		GameData.spawn_floating_text(get_parent(), global_position, "-%d" % final_dmg, Color(1.0, 0.35, 0.3), 26)
		_hurt_anim_t = 0.3                   # déclenche l'anim "hurt" dessinée
	_invincible_t = 1.0 if block_n == blocked else 0.45
	health_changed.emit(health, max_health)
	if health <= 0:
		if _coop:
			health = 0
			net_set_downed.rpc(true)     # coop : à terre (pas mort) ; un allié peut réanimer
		elif _revive_ready:
			# Déblocage « Amulette de renaissance » : une résurrection par run (solo).
			_revive_ready = false
			health = int(max_health * 0.5)
			_invincible_t = 2.0
			shake(16.0)
			GameData.play_sfx("collect")
			health_changed.emit(health, max_health)
		elif not is_dead:                 # anti double-déclenchement de la mort
			_enter_dead_state()
			died.emit()

## Entrée dans l'état MORT (solo) : neutralise le joueur au niveau LOGIQUE (pas qu'un visuel).
## Appelé une seule fois. Fige la vélocité, coupe attaque/dash/effets, désactive la collision du
## corps (ne bloque plus, ne subit plus), et pose un visuel de mort (corps à terre désaturé).
func _enter_dead_state() -> void:
	is_dead = true
	velocity = Vector2.ZERO
	is_attacking = false
	is_dashing = false
	blocking = false
	_shield_t = 0.0
	_overdrive_t = 0.0
	_shadow_ready = false
	_sprite.modulate = Color(0.4, 0.4, 0.45, 0.9)
	_sprite.rotation = PI / 2.0            # couché
	if _anim != null:
		_anim.modulate = _sprite.modulate
		_anim.rotation = _sprite.rotation
	if has_node("Collision"):
		$Collision.set_deferred("disabled", true)   # différé : sûr hors phase physique

# --- À terre / réanimation (coop) ---
@rpc("authority", "reliable", "call_local")
func net_set_downed(state: bool) -> void:
	is_downed = state
	if state:
		_sprite.modulate = Color(0.45, 0.45, 0.5, 0.85)
		_sprite.rotation = PI / 2.0            # couché
	else:
		_sprite.modulate = Color.WHITE
		_sprite.rotation = 0.0
	if _anim != null:
		_anim.modulate = _sprite.modulate
		_anim.rotation = _sprite.rotation

## Vrai si l'appel RPC courant vient de l'hôte (id 1) ou est local (id 0). Sécurise
## les RPC pilotés par l'hôte : sans ça, tout client pourrait les appeler (ex. net_hit
## avec des dégâts arbitraires sur n'importe quel joueur → triche/instakill).
func _from_host() -> bool:
	return multiplayer.get_remote_sender_id() <= 1

## Appelé par l'hôte (rpc_id) sur le propriétaire du joueur à terre pour le relever.
## Dégât infligé via le réseau (tir ami résolu par l'hôte) : appliqué chez le propriétaire.
@rpc("any_peer", "reliable")
func net_hit(dmg: int, kb: Vector2, kind: int = HIT_DIRECT, from_center: float = INF) -> void:
	if not _from_host():                 # seul l'hôte résout les dégâts réseau
		return
	take_damage(clampi(dmg, 0, 500), kb, clampi(kind, HIT_DIRECT, HIT_HEAVY), from_center) # borne : anti-valeur absurde (proj forgé)

## Soin réseau (repos au nettoyage d'une salle en coop). Piloté par l'hôte ; la valeur
## est bornée à max_health par heal() chez le propriétaire.
@rpc("any_peer", "reliable")
func net_heal(amount: int) -> void:
	if not _from_host():
		return
	heal(clampi(amount, 0, 500))

## Repositionne le joueur (changement de salle en coop). Piloté par l'hôte.
@rpc("any_peer", "reliable")
func net_teleport(pos: Vector2) -> void:
	if not _from_host():
		return
	global_position = pos
	_net_pos = pos

@rpc("any_peer", "reliable")
func net_revive() -> void:
	if not _from_host() or not is_downed:
		return
	health = maxi(1, int(max_health * 0.5))
	_invincible_t = 1.5
	net_set_downed.rpc(false)
	health_changed.emit(health, max_health)

# --- Porter un allié (coop) ---
@rpc("any_peer", "unreliable_ordered", "call_local")
func net_carried_pos(pos: Vector2) -> void:
	# Seul mon porteur (ou moi en local) peut piloter ma position.
	var s := multiplayer.get_remote_sender_id()
	if s != 0 and s != carried_by:
		return
	global_position = pos
	_net_pos = pos

@rpc("any_peer", "reliable", "call_local")
func net_set_carried_by(cid: int) -> void:
	if not _from_host():
		return
	carried_by = cid

@rpc("any_peer", "reliable", "call_local")
func net_set_carrying(tid: int) -> void:
	if not _from_host():
		return
	carrying = tid

## Relique offerte par l'hôte (salle trésor/défi/maudite en coop). Piloté par l'hôte.
## Équipement trouvé en coop : l'hôte déclenche, le propriétaire tire SA pièce (qu'il n'a pas encore).
@rpc("any_peer", "reliable")
func net_find_gear() -> void:
	if not _from_host():
		return
	var g: Dictionary = ARS.pick(ARS.pool(weapons, shields, GameData.ngplus_tier(), GameData.current_world()))
	if g.is_empty():
		return
	var txt := ""
	if g.kind == "weapon":
		set_weapon_type(int(g.id))
		txt = GameData.weapon_name(g.id)
	else:
		obtain_shield(int(g.id))
		txt = GameData.shield_name(g.id)
	GameData.play_sfx("sfx_powerup", -2.0)
	GameData.spawn_floating_text(get_parent(), global_position + Vector2(0, -50), "✦ " + txt,
		GameData.rarity_color(ARS.rarity(int(g.id), g.kind == "shield")), 26)

@rpc("any_peer", "reliable")
func net_grant_relic(id: String) -> void:
	if not _from_host():
		return
	grant_relic(id)

## Or offert par l'hôte (événements de salle coop : cache / salle dorée / marchand).
## Piloté par l'hôte ; appliqué chez le propriétaire (l'or est une ressource locale au joueur).
@rpc("any_peer", "reliable")
func net_add_gold(amount: int) -> void:
	if not _from_host():
		return
	add_gold(clampi(amount, 0, 500))

func heal(amount: int) -> void:
	# Modificateur NG+ « Soins réduits ».
	if GameData.has_ng_mod("scarce"):
		amount = int(amount * 0.7)
	var hm: float = GameData.rfx.mul("heal")
	if hm != 1.0 and amount > 0:
		amount = maxi(1, int(round(amount * hm)))   # effet de salle (Flétrissure, Pacte)
	health = min(health + amount, max_health)
	health_changed.emit(health, max_health)

func add_gold(amount: int) -> void:
	# Relique « Bourse du Gredin » : +50% sur les gains d'or.
	if amount > 0 and "greed" in relics:
		amount = int(amount * 1.5)
	if amount > 0:
		amount = int(amount * GameData.omen_gold_mult() * GameData.rfx.mul("gold"))   # présage + effet de salle
	gold = max(0, gold + amount)

func add_keys(amount: int) -> void:
	keys += amount

func add_bomb() -> void:
	bombs += 1

func try_use_bomb() -> bool:
	if bombs > 0:
		bombs -= 1
		return true
	return false
