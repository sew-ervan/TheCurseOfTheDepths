extends Enemy
class_name Boss
## Boss. Portage de src/Boss.{h,cpp}. Étend Enemy (groupe "enemies", try_melee_hit,
## get_bounds héritent) mais possède sa propre IA : phases, tirs en cercle, invocation,
## et forme finale pour le Créateur (monde 6).

var world_idx: int = 0
var boss_name: String = ""
var phase: int = 1
var active: bool = true          # dormant tant que le joueur ne l'a pas défié (solo)
# « Le Reflet » : boss final du monde nocturne (fin de boucle). C'est le joueur lui-même,
# corrompu ; 3 phases ; plus fort à CHAQUE boucle, jusqu'à l'impossible.
var reflection := false
var reflection_class := 0
signal phase_changed(phase: int)
signal boss_say(bname, text)        # dialogue contextuel (affiché par World)
var _taunt_t := 9.0                 # minuterie de provocation périodique
var _said_low := false              # réplique « PV bas » jouée une fois
var _said_class := false            # réaction à la classe jouée une fois

## Émet une réplique contextuelle (anti-chevauchement, anti-répétition). Bosses 0..6.
func _say(trigger: String, force := false) -> void:
	if reflection or world_idx < 0 or world_idx > 6:
		return
	if _dead or health <= 0:             # mort : plus AUCUNE réplique (règle unique, tous modes)
		return
	if not BossDialogue.can_speak(force):
		return
	var t := BossDialogue.line(world_idx, trigger)
	if t != "":
		boss_say.emit(boss_name, t)

var _dead := false                   # mort confirmée : plus de réplique, plus de dégâts reçus
var _atk_t := 0.0
var _special_t := 0.0
# --- IA de décision (profils Go, Utility-AI + mémoire) ---
const BOSS_PROFILE_NAMES := ["boss_roi_gobelin", "boss_roi_liche", "boss_reine_demoniaque",
	"boss_roi_golem", "boss_aetherax", "boss_le_createur"]
# _ai_cd / _ai_mem / _lunge_t sont hérités d'Enemy (mêmes champs IA ; le boss les pilote
# dans son propre _physics_process).
var _idle_t := 0.0
var _boss_scale := 1.0

# --- FORMES (monde 4 et plus) : à 0 PV le boss se transforme, retrouve TOUTE sa vie, grandit, accélère
# et change de jeu. Mondes 4-5 : 2 formes ; mondes 6-7 et Le Reflet : 3. Chaque forme ne se déclenche
# qu'une fois : elle rend invulnérable dans l'instant, quels que soient les coups simultanés.
const FORM_SHIFT_DUR := 3.0
const FORM_GROW := 1.24
var form := 1
var _shift_len := 1.6
var _refill := false                  # PV en train de remonter pendant la transformation
var _form_t := 0.0                    # délai avant la prochaine attaque propre à la forme
var _seq: Array = []                  # suite d'actions programmées : [délai, action]
var _orbit_dir := 1.0
var _form_aura: Sprite2D = null
# Animation dessinée des boss à planche (0 Gobelin / 1 Liche) : AnimatedSprite2D frère, piloté
# par état ; `_sprite` reste le carrier logique INVISIBLE (hitbox = get_bounds via sa texture).
var _banim: AnimatedSprite2D = null
var _banim_prev := Vector2.ZERO
var _atk_anim_t := 0.0        # fenêtre d'anim d'attaque (jouée une fois à chaque salve)
var _baked_anim := false      # boss 2-6 : animation cuite (portrait préservé + VFX)
var _baked_half := Vector2.ZERO   # demi-étendue OPAQUE du corps (px texture) -> hitbox précis
var _spiral_ang := 0.0        # angle courant de la spirale (patterns tournants)
# --- Mécanique SIGNATURE (identité de combat propre à chaque boss) ---
# Chaque boss déclenche périodiquement sa mécanique distinctive (zones télégraphiées,
# appel de horde, sceau, secousse sismique…), qui s'intensifie selon la phase.
var _sig_t := 6.0             # délai avant la 1re mécanique signature (l'ouverture reste « lisible »)
var _echo_i := 0              # Créateur : index du boss dont il rejoue la mécanique

# Cinématique d'entrée : à l'activation, le boss "se réveille" (grandit + rugit) et
# reste INVULNÉRABLE tant qu'elle dure — évite de le tuer avant qu'il puisse agir.
const INTRO_DUR := 2.6
var _in_intro := false
var _intro_t := 0.0

# Enrage : après un temps de combat, le boss accélère ses attaques (anti-cheese, tension).
const ENRAGE_TIME := 35.0
var _fight_t := 0.0
var _enraged := false

# --- PROFONDEUR MÉCANIQUE des boss FINAUX (Créateur, Ombre) + Reflet ---
# La difficulté des finals vient des MÉCANIQUES, pas d'une barre de vie : fenêtres de GARDE
# télégraphiées (dès la phase 2) où les dégâts sont RÉDUITS — jamais nuls (killable, pas de
# softlock) — alternées avec des OUVERTURES à punir ; puis une phase de DÉSESPOIR sous 15 % de
# PV (patterns bien plus denses ET garde désactivée = dernière ligne droite en DPS pur).
const GUARD_DR := 0.4            # dégâts reçus pendant la garde (40 % ; jamais 0)
const GUARD_ON := 1.4            # durée d'une garde (s)
const GUARD_OFF_P2 := 2.4        # ouverture en phase 2 (s)
const GUARD_OFF_P3 := 1.7        # ouverture en phase 3 (plus courte = plus exigeant)
const DESPERATE_HP_PCT := 0.15   # seuil de la phase de désespoir
var _guarding := false
var _guard_t := 0.0
var _desperate := false
var _guard_aura: Sprite2D = null

# Renseigné AVANT add_child : détermine le boss.
func _configure_type() -> void:
	if reflection:
		_configure_reflection()
		return
	match world_idx:
		# PV rééquilibrés (P2) : hausse NON uniforme, croissante par palier, forte sur les finals,
		# pour qu'un personnage bien équipé ne tue plus un boss final en ~15 s (TTK équipé visé
		# ~8 s début → ~47 s final médian ; cf. tools/sim_bosshp.gd). La difficulté reste portée
		# par les PHASES/patterns (fenêtres d'opportunité), pas par une barre de vie interminable.
		# (Refonte équilibrage 2026-12) Durées de combat VISÉES, joueur équipé du palier, ~60 % de
		# temps passé à frapper : 50 s / 60 s / 75 s / 95 s / 110 s / 2×70 s / 180 s. cf. BALANCE.md.
		0: boss_name = "Le Roi Gobelin";      max_health = 2400;  damage = 15
		1: boss_name = "Le Roi Liche";        max_health = 4200;  damage = 20
		2: boss_name = "La Reine Demoniaque"; max_health = 6800;  damage = 25
		# (à partir d'ici : PV PAR FORME, cf. form_count)
		3: boss_name = "Le Roi Golem";        max_health = 6000;  damage = 30
		4: boss_name = "Aetherax l'Infini";   max_health = 8600;  damage = 36
		5: boss_name = "Le Createur";         max_health = 8400;  damage = 38
		6: boss_name = "L'Ombre Primordiale"; max_health = 10800; damage = 42
		_: boss_name = "Anomalie";            max_health = 900;   damage = 20
	speed = 80.0
	# Difficulté.
	match GameData.difficulty:
		GameData.Difficulty.EASY:
			max_health = int(max_health * 0.75); damage = int(damage * 0.7); speed *= 0.9
		GameData.Difficulty.HARD:
			max_health = int(max_health * 1.35); damage = int(damage * 1.3); speed *= 1.25
	# Boucle NG+ : par PALIER de cycle complet (loop_count/WORLD_COUNT), pas par monde —
	# sinon la mise à l'échelle est exponentielle dès la 1re descente (bug d'équilibrage).
	var ng_tier: int = int(GameData.loop_count / GameData.WORLD_COUNT)
	for i in ng_tier:
		max_health = int(max_health * 1.4); damage = int(damage * 1.25); speed *= 1.1
	# Coop : boss plus coriace selon le nombre de joueurs (fixé par SharedWorld au spawn).
	if hp_scale != 1.0:
		max_health = maxi(1, int(max_health * hp_scale))
	health = max_health

	# Boss 1 & 2 = spritesheets 8×4 → GameData extrait UNE frame propre (fond noir retiré) ;
	# 3-6 = portraits uniques. Fini l'affichage de toute la planche.
	var tex := GameData.boss_texture(world_idx)
	if tex:
		_sprite.texture = tex
		_sprite.hframes = 1
		_sprite.vframes = 1
		var big: float = maxf(tex.get_size().x, tex.get_size().y)
		_boss_scale = 230.0 / big if big > 0 else 2.2
		_sprite.scale = Vector2(_boss_scale, _boss_scale)
		if world_idx == 6:                       # L'Ombre Primordiale : la texture est DÉJÀ une
			# forme d'ombre dérivée (silhouette sombre + liseré violet), plus un simple tint du
			# Créateur. Teinte de repos quasi neutre pour ne pas écraser les couleurs bakées.
			_base_tint = Color(0.92, 0.86, 1.0)
			_sprite.modulate = _base_tint
		_setup_boss_anim()

## « Le Reflet » : stats qui grimpent à chaque boucle (jusqu'à l'impossible), apparence =
## la classe du joueur, teintée de corruption. 3 phases (gérées dans take_damage).
func _configure_reflection() -> void:
	boss_name = GameData.reflet_name()
	var loops: int = maxi(1, GameData.ngplus_tier())     # nb de boucles complétées (>=1 ici)
	# « Le Reflet » = l'épreuve ultime : résistance alignée sur les boss finaux rééquilibrés (P2),
	# et montée par boucle renforcée (« jusqu'à l'impossible »).
	max_health = 10000 + 3600 * (loops - 1)      # par forme (3)
	damage = 38 + 12 * (loops - 1)
	speed = 100.0 + 6.0 * (loops - 1)
	match GameData.difficulty:
		GameData.Difficulty.EASY:
			max_health = int(max_health * 0.8); damage = int(damage * 0.85)
		GameData.Difficulty.HARD:
			max_health = int(max_health * 1.4); damage = int(damage * 1.25); speed *= 1.15
	if hp_scale != 1.0:
		max_health = maxi(1, int(max_health * hp_scale))
	health = max_health
	# Apparence : le reflet du joueur — sa propre classe, corrompue (violet sombre).
	var tex := load(GameData.class_texture_path(reflection_class)) as Texture2D
	if tex == null:
		tex = load("res://assets/textures/player.png") as Texture2D
	if tex:
		_sprite.texture = tex
		var sz := tex.get_size()
		var fc := int(sz.x / sz.y) if (sz.y > 0 and sz.x > sz.y) else 1
		_sprite.hframes = maxi(1, fc)
		_sprite.frame = 0
		_boss_scale = 150.0 / sz.y if sz.y > 0 else 3.0
		_sprite.scale = Vector2(_boss_scale, _boss_scale)
	_base_tint = Color(0.55, 0.2, 0.95)
	_sprite.modulate = _base_tint

func _texture_name() -> String:
	var names := [
		"Boss_1_Le_Roi_Gobelin.png", "Boss_2_Le_Roi_Liche.png",
		"Boss_3_La_Reine_Demoniaque.png", "Boss_4_Le_Roi_Golem.png",
		"Boss_5_Aetherax.png", "Boss_6_Le_Createur.png",
	]
	return names[world_idx] if world_idx >= 0 and world_idx < 6 else names[5]

func _physics_process(delta: float) -> void:
	_idle_t += delta
	# Client coop : le boss est simulé par l'hôte ; on interpole + petite lévitation.
	if _coop and not is_multiplayer_authority():
		global_position = global_position.lerp(_net_pos, 0.2)
		_sprite.position.y = sin(_idle_t * 2.2) * 6.0
		_shift_t = maxf(0.0, _shift_t - delta)      # (client) états visuels reçus de l'hôte
		_expose_t = maxf(0.0, _expose_t - delta)
		if _hurt_flash > 0.0:
			_hurt_flash -= delta
			_sprite.modulate = Color(1, 0.4, 0.4) if _hurt_flash > 0.0 else _base_tint
		_drive_boss_anim(delta)
		return

	# En coop, l'hôte cible le joueur le plus proche (de la salle de boss).
	if _coop:
		target = _nearest_player()
	if target == null or not is_instance_valid(target):
		return
	# Dormant (pas encore défié) : lévitation seulement, aucune IA ni attaque.
	if not active:
		_procedural_anim()
		_drive_boss_anim(delta)
		if _coop:
			_enemy_sync.rpc(global_position, health)
		return
	# Cinématique d'entrée : le boss se réveille (invulnérable), pas encore d'attaque.
	if _in_intro:
		_intro_t -= delta
		_intro_anim()
		_drive_boss_anim(delta)
		if _coop:
			_enemy_sync.rpc(global_position, health)
		if _intro_t <= 0.0:
			_in_intro = false          # le combat commence vraiment
			GameData.hide_letterbox(_letterbox)
			_letterbox = null
		return
	_immune_txt_cd -= delta
	_burst = maxf(0.0, _burst - float(max_health) * _free_rate() * delta)   # réserve anti-burst qui se vide
	# Transition de phase : le boss se redresse, rugit et n'attaque pas ; à la fin -> attaque signature.
	if _shift_t > 0.0:
		_shift_t -= delta
		if _refill:
			health = clampi(int(max_health * (1.0 - _shift_t / _shift_len)), 1, max_health)
			if _shift_t <= 0.0:
				health = max_health
				_refill = false
		velocity = Vector2.ZERO
		_sprite.position.y = sin(_idle_t * 34.0) * 4.0
		_sprite.modulate = _base_tint.lerp(Color.WHITE, 0.5 + 0.5 * sin(_idle_t * 22.0))
		_drive_boss_anim(delta)
		if _shift_t <= 0.0:
			_sprite.modulate = _base_tint
			_sig_t = 0.0                      # la nouvelle phase S'OUVRE sur sa mécanique
		if _coop:
			_enemy_sync.rpc(global_position, health)
		return
	if _expose_t > 0.0:
		_expose_t -= delta
		if _expose_t <= 0.0:
			_expose_fx(false)
	_atk_t += delta
	_special_t += delta
	# Réaction à la classe du joueur (une fois, en début de combat).
	if not _said_class:
		_said_class = true
		var cl := BossDialogue.class_line(GameData.selected_class)
		if not reflection and world_idx >= 0 and world_idx <= 6 and cl != "" and BossDialogue.can_speak():
			boss_say.emit(boss_name, cl)
	# Provocations périodiques pendant le combat.
	_taunt_t -= delta
	if _taunt_t <= 0.0:
		_taunt_t = randf_range(13.0, 19.0)
		_say("taunt")
	_fight_t += delta
	AIBrain.tick_cooldowns(_ai_cd, delta)
	if not _enraged and _fight_t > enrage_time():
		_enrage()
	_update_guard(delta)         # finals : fenêtres de garde télégraphiées (dès la phase 2)
	_form_tick(delta)

	var to_player := target.global_position - global_position
	var dist := maxf(to_player.length(), 0.001)
	if _lunge_t > 0.0:
		# Charge : fonce sur le joueur bien plus vite qu'en déplacement normal.
		_lunge_t -= delta
		velocity = (to_player / dist) * speed * 4.0
		move_and_slide()
		_clamp_to_room()
	elif _expose_t > 0.0:
		velocity = Vector2.ZERO          # ouverture : le boss reprend son souffle, immobile
	elif form >= 2 and _circles():
		# Formes évoluées mobiles : elles tournent autour du héros à distance de tir au lieu de
		# marcher droit sur lui, et changent de sens sans prévenir.
		if randf() < delta * 0.25:
			_orbit_dir = -_orbit_dir
		var dirp := to_player / dist
		var want := dirp.orthogonal() * _orbit_dir + dirp * clampf((dist - 290.0) / 110.0, -1.0, 1.0)
		velocity = want.normalized() * speed
		move_and_slide()
		_clamp_to_room()
	elif dist > 200.0:
		velocity = (to_player / dist) * speed
		move_and_slide()
		_clamp_to_room()
	else:
		velocity = Vector2.ZERO

	_run_patterns()              # coop-aware (projectiles/invocations routés vers l'hôte)
	_boss_signature(delta)       # mécanique distinctive du boss (zones télégraphiées, etc.)
	_procedural_anim()
	_drive_boss_anim(delta)

	if _coop:
		_enemy_sync.rpc(global_position, health)

## Tir d'un projectile de boss (route solo/coop de façon transparente).
func _fire(d: Vector2, spd: float) -> void:
	if _coop:
		var cw := get_tree().get_first_node_in_group("coop_world")
		if cw:
			cw.spawn_enemy_projectile(global_position, d, spd, damage, false, 7 if reflection else world_idx)
		return
	var proj := PROJECTILE_SCENE.instantiate()
	proj.setup(global_position, d, spd, damage, false)
	# Étiquette PUREMENT visuelle (lue par le rendu NEXT pour le projectile propre au boss ; la
	# simulation ne la lit jamais) : 0-6 = monde du boss, 7 = Le Reflet.
	proj.set_meta("boss_style", 7 if reflection else world_idx)
	if projectile_parent:
		projectile_parent.add_child(proj)
	else:
		get_parent().add_child(proj)

## GESTE en cours — purement VISUEL (rendu NEXT ; la simulation ne le lit jamais) : nom de l'attaque,
## compteur (chaque incrément = nouveau geste) et direction. L'hôte l'annonce aux clients coop.
var act := ""
var act_n := 0
var act_dir := Vector2.ZERO
var _act_frame := -1

func _act(name: String, force := false) -> void:
	var f := Engine.get_physics_frames()
	if f == _act_frame and not force:
		return                          # une salve composée (anneau + éventail) = un seul geste
	_act_frame = f
	act = name
	act_n += 1
	act_dir = _aim_dir()
	if _coop and is_multiplayer_authority():
		_net_act.rpc(name, act_dir)

@rpc("authority", "reliable", "call_remote")
func _net_act(name: String, dir: Vector2) -> void:
	act = name
	act_n += 1
	act_dir = dir
	if name == "shift":
		_shift_t = _shift_len
		_expose_t = 0.0

func _aim_dir() -> Vector2:
	if target == null or not is_instance_valid(target):
		return Vector2.RIGHT
	return (target.global_position - global_position).normalized()

# --- Briques de patterns ---
func _p_ring(count: int, spd: float, offset := 0.0) -> void:
	_act("ring")
	for i in count:
		var ang := TAU * i / count + offset
		_fire(Vector2(cos(ang), sin(ang)), spd)

func _p_spread(count: int, spread: float, spd: float) -> void:
	_act("spread")
	var base := _aim_dir().angle()
	for i in count:
		var t := 0.0 if count == 1 else (float(i) / (count - 1) - 0.5)
		_fire(Vector2.from_angle(base + t * spread), spd)

## Les combats durent plus longtemps : on borne le nombre de sbires VIVANTS (pas de marée sans fin).
func _minion_room() -> int:
	var alive := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and not e.is_queued_for_deletion():
			alive += 1
	return maxi(0, 6 - alive)

func _p_summon() -> void:
	if _minion_room() < 2:
		return
	_act("summon")
	_spawn_sibling(Enemy.Type.CHASER, global_position + Vector2(100, 0))
	_spawn_sibling(Enemy.Type.CHASER, global_position + Vector2(-100, 0))

## Patterns d'attaque — SIGNATURE distincte par boss (monde).
## Déclenche l'enrage : patterns plus rapides, déplacement accéléré, teinte rouge + bannière.
func _enrage() -> void:
	_enraged = true
	speed *= 1.35
	_base_tint = Color(1.0, 0.35, 0.3)
	GameData.spawn_floating_text(get_parent(), global_position + Vector2(0, -70), GameData.L("boss_enraged"), Color(1.0, 0.3, 0.2), 42)

# Les boss FINAUX (Créateur 5, Ombre 6) et le Reflet portent la mécanique de garde + désespoir.
func _has_guard() -> bool:
	return reflection or world_idx >= 5

func _is_en() -> bool:
	return GameData.language == GameData.Language.EN

## Fenêtres de GARDE télégraphiées (finals, phase 2+). Cycle ouverture <-> garde. Pendant la
## garde, take_damage réduit les dégâts (jamais à 0). Désactivée en phase de désespoir (DPS pur).
func _update_guard(delta: float) -> void:
	if not _has_guard() or phase < 2 or _desperate:
		if _guarding:
			_set_guard(false)
		return
	_guard_t -= delta
	if _guard_t <= 0.0:
		_set_guard(not _guarding)

func _set_guard(on: bool) -> void:
	_guarding = on
	if on:
		_guard_t = GUARD_ON
	else:
		_guard_t = GUARD_OFF_P3 if phase >= 3 else GUARD_OFF_P2
	_guard_fx(on)
	# Coop : la garde n'est SIMULÉE que chez l'hôte (autorité du boss). Sans cette réplication,
	# les clients ne voyaient ni halo ni « GARDE » : le télégraphe — cœur de la mécanique — leur
	# était invisible (ils frappaient la garde à l'aveugle).
	if _coop and is_multiplayer_authority():
		_net_guard_fx.rpc(on)

## Partie VISUELLE/SONORE de la garde (locale ; rejouée chez les clients via _net_guard_fx).
func _guard_fx(on: bool) -> void:
	if on:
		_ensure_guard_aura()
		if _guard_aura: _guard_aura.visible = true
		GameData.spawn_floating_text(get_parent(), global_position + Vector2(0, -80),
			"GARDE" if not _is_en() else "GUARD", Color(0.45, 0.72, 1.0), 34)
		GameData.play_sfx("sfx_shield", -6.0)
	elif _guard_aura:
		_guard_aura.visible = false

@rpc("authority", "reliable", "call_remote")
func _net_guard_fx(on: bool) -> void:
	_guarding = on               # état miroir (affichage seulement ; les dégâts restent chez l'hôte)
	_guard_fx(on)

## Halo de garde (nœud indépendant : non écrasé par le pilote d'animation).
func _ensure_guard_aura() -> void:
	if _guard_aura != null or _sprite == null:
		return
	_guard_aura = Sprite2D.new()
	_guard_aura.texture = GameData.light_texture()
	_guard_aura.modulate = Color(0.4, 0.7, 1.0, 0.5)
	var vis: Vector2 = (_sprite.texture.get_size() if _sprite.texture != null else Vector2(128, 128)) * absf(_boss_scale)
	var r: float = maxf(vis.x, vis.y) * 0.9
	_guard_aura.scale = Vector2(r / 128.0, r / 128.0)
	_guard_aura.z_index = -2
	_guard_aura.visible = false
	add_child(_guard_aura)

## Phase de DÉSESPOIR (finals) : sous 15 % de PV, patterns bien plus denses + garde coupée.
func _trigger_desperation() -> void:
	_desperate = true
	_set_guard(false)
	_desperation_fx()
	if _coop and is_multiplayer_authority():
		_net_desperation_fx.rpc()   # clients : teinte + bannière DÉSESPOIR (sinon invisibles)

@rpc("authority", "reliable", "call_remote")
func _net_desperation_fx() -> void:
	_desperate = true
	_guarding = false
	_guard_fx(false)
	_desperation_fx()

func _desperation_fx() -> void:
	_base_tint = Color(1.0, 0.25, 0.2)
	GameData.spawn_floating_text(get_parent(), global_position + Vector2(0, -80),
		"DÉSESPOIR" if not _is_en() else "DESPERATE", Color(1.0, 0.3, 0.2), 42)
	GameData.play_sfx("sfx_rage", -4.0)

## Patterns du Reflet : il combat comme un joueur poussé à l'extrême — volées visées + anneaux,
## de plus en plus denses selon la phase, avec invocations d'échos en phases avancées.
func _reflection_patterns() -> void:
	var period := 2.0
	if phase == 2: period = 1.3
	if phase == 3: period = 0.8
	if _enraged: period *= 0.7
	if _desperate: period *= 0.5     # désespoir : dernière ligne droite, salves très denses
	if _atk_t > period:
		_atk_t = 0.0
		_spiral_ang += 0.4
		match phase:
			1:
				_p_spread(5 if _enraged else 3, deg_to_rad(30), 320.0)
			2:
				_p_ring(10, 260.0, _spiral_ang)
				_p_spread(3, deg_to_rad(35), 340.0)
			_:
				_p_ring(16, 300.0, _spiral_ang)
				_p_spread(5, deg_to_rad(45), 360.0)
	# Échos : le reflet s'appelle lui-même en renfort (phases 2+).
	if _special_t > 6.0 and phase >= 2:
		_special_t = 0.0
		_p_summon()
	# Charge en phase 3 (il fond sur toi comme tu fondrais sur lui).
	if _lunge_t <= 0.0 and phase >= 2 and _special_t > 2.5 and randf() < 0.03:
		_lunge_t = 0.6
		_act("charge", true)

func _run_patterns() -> void:
	if reflection:
		_reflection_patterns()
		return
	var period := 3.0 if phase == 1 else 1.5
	if form >= 2:
		period = 1.9 - 0.25 * form    # une forme évoluée attaque plus vite (et a ses attaques propres)
	if _enraged:
		period *= 0.6                 # attaques ~40 % plus fréquentes
	if _desperate:
		period *= 0.5                 # désespoir (finals) : salves ~2× plus fréquentes
	# --- Sélection pilotée par l'IA (profil Go) : attaque variée selon distance/phase + mémoire ---
	var prof: String = BOSS_PROFILE_NAMES[world_idx] if world_idx >= 0 and world_idx < BOSS_PROFILE_NAMES.size() else ""
	if prof != "" and AIBrain.has_profile(prof) and target != null and is_instance_valid(target):
		if _atk_t > period:
			_atk_t = 0.0
			_atk_anim_t = 0.6                 # joue l'anim d'attaque dessinée (boss 0/1)
			var dist := global_position.distance_to(target.global_position)
			var action := AIBrain.pick_action(prof, dist, phase, _ai_cd, _ai_mem)
			if not action.is_empty():
				_execute_boss_action(action)
		return
	if _atk_t > period:
		_atk_t = 0.0
		_atk_anim_t = 0.6                     # joue l'anim d'attaque dessinée (boss 0/1)
		match world_idx:
			0:   # Roi Gobelin : simple triple tir visé.
				_p_spread(3 if phase == 1 else 5, deg_to_rad(30), 300.0)
			1:   # Roi Liche : anneau dense.
				_p_ring(8 if phase == 1 else 16, 250.0)
			2:   # Reine Démoniaque : spirale tournante.
				_spiral_ang += 0.5
				_p_ring(6 if phase == 1 else 10, 260.0, _spiral_ang)
			3:   # Roi Golem : anneau lent + charge périodique (brute au corps-à-corps).
				_p_ring(10 if phase == 2 else 6, 200.0)
			4:   # Aetherax : anneaux jumeaux décalés (mur en expansion).
				_p_ring(12, 220.0)
				_p_ring(12, 300.0, deg_to_rad(15))
			5:   # Le Créateur : alterne spirale et rafale visée.
				_spiral_ang += 0.4
				if form >= 2:
					_p_ring(14, 280.0, _spiral_ang)
					_p_spread(5, deg_to_rad(40), 340.0)
				elif int(_idle_t) % 2 == 0:
					_p_ring(10, 260.0, _spiral_ang)
				else:
					_p_spread(5, deg_to_rad(40), 320.0)
			6:   # L'Ombre Primordiale : tout, plus vite.
				_spiral_ang += 0.6
				_p_ring(12 if phase == 1 else 18, 300.0, _spiral_ang)
				_p_spread(3, deg_to_rad(25), 360.0)
			_:
				_p_ring(8, 250.0)
	# Invocations : Liche & Aetherax (& Ombre).
	if _special_t > 7.0:
		_special_t = 0.0
		if world_idx == 1 or world_idx == 4 or world_idx == 6:
			_p_summon()
	# Charge : Golem & Ombre foncent sur le joueur en phase 2.
	if _lunge_t <= 0.0 and phase == 2 and (world_idx == 3 or world_idx == 6):
		if _special_t > 3.5 and randf() < 0.02:
			_lunge_t = 0.6
			_act("charge", true)

# ------------------------------------------------------------------ mécanique SIGNATURE
## Couleur de zone propre au boss (identité visuelle de la mécanique).
func _hazard_color() -> Color:
	if reflection:
		return Color(0.8, 0.25, 0.95)
	match world_idx:
		0: return Color(0.55, 0.8, 0.3)      # gobelin : vert sauvage
		1: return Color(0.4, 0.9, 0.5)       # liche : vert nécrotique
		2: return Color(1.0, 0.45, 0.15)     # démone : feu
		3: return Color(0.82, 0.6, 0.25)     # golem : terre/ambre
		4: return Color(0.5, 0.72, 1.0)      # aetherax : éther
		5: return Color(1.0, 0.4, 1.0)       # créateur : magenta
		6: return Color(0.72, 0.4, 0.95)     # ombre : violet
		_: return Color(0.95, 0.25, 0.2)

## Zone dangereuse TÉLÉGRAPHIÉE : disque d'alerte qui grandit `delay` s puis détone.
## Lisible et esquivable (fenêtre de réaction nette). Dégâts résolus par l'autorité :
## la salle en solo (contre `target`), l'hôte en coop (contre tous les joueurs du rayon).
func _hazard(pos: Vector2, radius: float, delay: float, dmg: int) -> void:
	if _coop:
		if multiplayer.is_server():
			var cw := get_tree().get_first_node_in_group("coop_world")
			if cw and cw.has_method("boss_hazard"):
				cw.boss_hazard(pos, radius, delay, dmg, _hazard_color())
		return
	GameData.spawn_hazard_telegraph(get_parent(), pos, radius, delay, _hazard_color())
	var tgt := target
	get_tree().create_timer(delay).timeout.connect(func() -> void:
		if tgt == null or not is_instance_valid(tgt):
			return
		if tgt.has_method("is_invincible") and tgt.is_invincible():
			return
		if tgt.global_position.distance_to(pos) <= radius:
			tgt.take_damage(dmg, (tgt.global_position - pos).normalized() * 320.0, tgt.HIT_ZONE, tgt.global_position.distance_to(pos)))

func _arena_center() -> Vector2:
	var ox: float = GameData.room_index_at(global_position.x) * GameData.room_stride()
	return Vector2(ox + GameData.ROOM_SIZE.x * 0.5, GameData.ROOM_SIZE.y * 0.5)

func _player_pos() -> Vector2:
	return target.global_position if (target and is_instance_valid(target)) else _arena_center()

## Appel de renforts en éventail autour du boss (identité « commandant de horde »).
func _warband(n: int) -> void:
	n = mini(n, _minion_room())
	for i in n:
		var off := Vector2.from_angle(TAU * i / maxi(1, n)) * 120.0
		_spawn_sibling(Enemy.Type.CHASER, global_position + off)

## Déclenche la mécanique distinctive selon le boss, sur une cadence qui s'accélère par phase.
func _boss_signature(delta: float) -> void:
	_sig_t -= delta
	if _sig_t > 0.0:
		return
	var base := 9.0 - 1.6 * (phase - 1)
	if _enraged:
		base *= 0.7
	_sig_t = maxf(3.0, base)
	var hdmg: int = maxi(8, int(damage * 0.8))
	# Coop : la signature menace TOUTE l'équipe (avant : seul le joueur le plus proche était visé,
	# les autres frappaient sans risque).
	if _coop:
		for p in get_tree().get_nodes_in_group("players"):
			if p != target and not p.is_downed \
					and p.global_position.distance_to(global_position) < GameData.ROOM_SIZE.x:
				_hazard(p.global_position, 130.0, 1.1, hdmg)
	_open_window()
	if world_idx != 5 or reflection:
		_act("sig", true)
	if reflection:
		_sig_reflection(hdmg)
		return
	match world_idx:
		0: _sig_gobelin(hdmg)
		1: _sig_liche(hdmg)
		2: _sig_demon(hdmg)
		3: _sig_golem(hdmg)
		4: _sig_aetherax(hdmg)
		5: _sig_createur(hdmg)
		6: _sig_ombre(hdmg)
		_: _sig_liche(hdmg)

## 0 — Roi Gobelin : appel de la horde (renforts) + écrasement télégraphié en phase 2+.
func _sig_gobelin(hdmg: int) -> void:
	GameData.play_sfx("sfx_boss_roar", -7.0)
	_warband(2 + phase)
	if phase >= 2:
		_hazard(_player_pos(), 150.0, 0.9, hdmg)

## 1 — Roi Liche : champs nécrotiques télégraphiés sous le joueur + invocation de morts.
func _sig_liche(hdmg: int) -> void:
	var pp := _player_pos()
	_hazard(pp, 140.0, 1.0, hdmg)
	_hazard(pp + Vector2.from_angle(randf() * TAU) * 180.0, 140.0, 1.1, hdmg)
	if phase >= 2:
		_p_summon()

## 2 — Reine Démoniaque : sceau infernal — anneau de zones qui enferme, force vers le centre.
func _sig_demon(hdmg: int) -> void:
	var c := _arena_center()
	var count: int = 5 + 2 * phase
	for i in count:
		var p := c + Vector2.from_angle(TAU * i / count + _spiral_ang) * 320.0
		_hazard(p, 130.0, 1.0, hdmg)
	_spiral_ang += 0.6

## 3 — Roi Golem : secousse sismique (grande onde centrée sur lui) + chutes de rochers + charge.
func _sig_golem(hdmg: int) -> void:
	_hazard(global_position, 260.0, 1.1, hdmg)
	var c := _arena_center()
	for i in (2 + phase):
		var p := c + Vector2(randf_range(-500, 500), randf_range(-320, 320))
		_hazard(p, 120.0, 1.0, maxi(6, hdmg - 4))
	if phase >= 2 and _lunge_t <= 0.0:
		_lunge_t = 0.6

## 4 — Aetherax : convergence — zones aux quatre coins (géométrie cosmique) + sous le joueur.
func _sig_aetherax(hdmg: int) -> void:
	var c := _arena_center()
	var ex := GameData.ROOM_SIZE.x * 0.33
	var ey := GameData.ROOM_SIZE.y * 0.28
	for off in [Vector2(-ex, -ey), Vector2(ex, -ey), Vector2(-ex, ey), Vector2(ex, ey)]:
		_hazard(c + off, 150.0, 1.0, hdmg)
	if phase >= 2:
		_hazard(_player_pos(), 150.0, 0.9, hdmg)

## 5 — Le Créateur : « écho des anciens » — rejoue en rotation la mécanique d'un boss créé par lui.
func _sig_createur(hdmg: int) -> void:
	_echo_i = (_echo_i + 1) % 4
	_act("sig%d" % _echo_i, true)        # rejoue le geste du boss qu'il imite
	match _echo_i:
		0: _sig_gobelin(hdmg)
		1: _sig_liche(hdmg)
		2: _sig_demon(hdmg)
		_: _sig_golem(hdmg)

## 6 — L'Ombre Primordiale : alterne sceau et champs, plus dense (synthèse de tous les boss).
func _sig_ombre(hdmg: int) -> void:
	if int(_idle_t) % 2 == 0:
		_sig_demon(hdmg)
	else:
		_sig_liche(hdmg)
		_hazard(_player_pos(), 150.0, 0.85, hdmg)

## Reflet : zones de corruption sous le joueur, densité croissante par phase.
func _sig_reflection(hdmg: int) -> void:
	var pp := _player_pos()
	_hazard(pp, 150.0, 0.9, hdmg)
	if phase >= 2:
		_hazard(pp + Vector2.from_angle(randf() * TAU) * 160.0, 140.0, 1.0, hdmg)
	if phase >= 3:
		_hazard(_arena_center(), 240.0, 1.1, hdmg)

## Exécute l'attaque choisie par l'IA via les patterns existants (type -> pattern).
## L'animation suit le type d'attaque (pas de coup d'épée sur un sort).
func _execute_boss_action(action: Dictionary) -> void:
	var t := String(action.get("type", "ranged"))
	match t:
		"ranged":
			_p_spread(3 if phase == 1 else 5, deg_to_rad(28 + 6 * phase), 300.0 + 20.0 * phase)
		"aoe":
			_spiral_ang += 0.45
			_p_ring(8 + 4 * phase, 230.0 + 20.0 * phase, _spiral_ang)
		"charge":
			if _lunge_t <= 0.0:
				_lunge_t = 0.6
				_act("charge", true)
		"dash":
			# repositionnement court vers une nouvelle position près du joueur
			if _lunge_t <= 0.0:
				_lunge_t = 0.35
				_act("dash", true)
		"summon":
			_p_summon()
		_:
			_p_spread(4, deg_to_rad(32), 310.0)

## Démarre la cinématique d'entrée (appelée par la salle quand le joueur défie le boss).
var _letterbox: CanvasLayer
func start_intro() -> void:
	_in_intro = true
	_intro_t = INTRO_DUR
	GameData.play_sfx("sfx_boss_roar", -2.0)   # rugissement d'éveil (SFX généré)
	_sprite.scale = Vector2(_boss_scale * 0.45, _boss_scale * 0.45)
	_sprite.modulate = Color(1, 1, 1)
	_letterbox = GameData.show_letterbox(get_tree().root)   # bandes ciné pendant l'éveil
	# Présentation DISCRÈTE à l'éveil : petit portrait encadré + NOM du boss, en bas à gauche.
	# NE couvre PAS l'arène et NE remplace PAS le sprite du boss (qui joue sa montée au centre).
	if _letterbox != null:
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 14)
		box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		box.offset_left = 44; box.offset_top = -150; box.offset_bottom = -50
		box.grow_vertical = Control.GROW_DIRECTION_BEGIN
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.modulate.a = 0.0
		if GameData.has_boss_portrait(world_idx):
			var frame := PanelContainer.new()
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.05, 0.04, 0.08, 0.92)
			sb.border_color = Color(0.85, 0.3, 0.3)
			sb.set_border_width_all(2); sb.set_corner_radius_all(6)
			frame.add_theme_stylebox_override("panel", sb)
			var tr := TextureRect.new()
			tr.texture = load(GameData.boss_portrait_path(world_idx))
			tr.custom_minimum_size = Vector2(96, 96)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE        # (PB1) sinon taille = image 512² -> carte démesurée
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR   # portrait lisse 512² réduit -> anti-crénelage
			frame.add_child(tr)
			box.add_child(frame)
		if boss_name != "":
			var nm := Label.new()
			nm.text = boss_name
			nm.add_theme_font_size_override("font_size", 32)
			nm.add_theme_color_override("font_color", Color(0.96, 0.32, 0.3))
			nm.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
			nm.add_theme_constant_override("outline_size", 6)
			nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			box.add_child(nm)
		_letterbox.add_child(box)
		create_tween().tween_property(box, "modulate:a", 1.0, 0.6)

## Animation d'éveil : le boss surgit (montée + grossissement avec rebond) et rugit
## (pulsations lumineuses + tremblement) sur toute la durée de la cinématique.
func _intro_anim() -> void:
	var p := clampf(1.0 - _intro_t / INTRO_DUR, 0.0, 1.0)   # progression 0 -> 1
	var eased := 1.0 - pow(1.0 - p, 3.0)                    # ease-out cubique
	var s: float = _boss_scale * lerp(0.45, 1.0, eased)
	var face := -1.0 if (target and target.global_position.x < global_position.x) else 1.0
	var shudder := sin(p * 42.0) * (1.0 - p) * 5.0          # tremblement décroissant
	_sprite.position.y = lerp(30.0, 0.0, eased) + shudder
	_sprite.scale = Vector2(face * s, s)
	# Rugissement : éclats lumineux qui s'atténuent quand la forme se stabilise.
	var glow := (0.5 + 0.5 * sin(p * 20.0)) * (1.0 - eased) * 0.6
	_sprite.modulate = Color(1, 1, 1).lerp(_base_tint, eased) + Color(glow, glow, glow, 0.0)

## Installe l'animation dessinée des boss à planche (0 Gobelin / 1 Liche). `_sprite` devient le
## carrier logique invisible (get_bounds lit toujours sa texture -> hitbox inchangé) ; `_banim`
## joue les vraies frames. Désactivé si HD off ou boss sans planche (portraits 2-6) -> sprite normal.
func _setup_boss_anim() -> void:
	if reflection or not GameData.hd_characters:
		return
	# Boss 0/1 : planches 8×4 ; boss 2-6 : animations cuites (portrait préservé + VFX d'identité).
	var frames: SpriteFrames = GameData.boss_anim_frames(world_idx)
	if frames == null:
		frames = GameData.boss_baked_frames(world_idx)
		_baked_anim = frames != null
	if frames == null:
		return
	if _baked_anim:
		# Le carrier adopte une frame cuite (même taille que _banim -> recouvrement) ; l'échelle
		# se base sur la HAUTEUR DU PERSO (pas la frame paddée) pour garder la stature d'origine.
		var f0: Texture2D = frames.get_frame_texture("idle", 0)
		if f0 != null:
			_sprite.texture = f0
			_sprite.hframes = 1
			_sprite.vframes = 1
			_boss_scale = 230.0 / GameData.BOSS_BAKED_H
			_sprite.scale = Vector2(_boss_scale, _boss_scale)
			_baked_half = _opaque_half(f0)      # hitbox calé sur le CORPS opaque (aura exclue)
	_banim = AnimatedSprite2D.new()
	_banim.name = "BossAnim"
	_banim.sprite_frames = frames
	_banim.z_index = _sprite.z_index
	# Filtrage : les boss 2-6 sont de l'art LISSE (rig VFX) -> LINEAR pour rester net à toutes les
	# résolutions d'écran (pas de blocs à l'agrandissement). Les boss 0/1 sont du PIXEL-ART dessiné
	# -> on garde NEAREST (défaut du projet) pour préserver des bords francs.
	if _baked_anim:
		_banim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	else:
		# Boss 0/1 (planches dessinées) : le perso n'occupe qu'une partie de la frame -> on cale
		# aussi le hitbox sur la boîte OPAQUE du corps (comme les boss cuits), pas sur la frame
		# entière avec ses marges transparentes. Mesuré sur la frame IDLE réellement affichée.
		var ref: Texture2D = frames.get_frame_texture("idle", 0) if frames.has_animation("idle") else _sprite.texture
		if ref != null:
			# Demi-BOÎTE opaque (et non la distance au centre) : le perso 0/1 est décadré dans sa
			# frame, donc on cale le hitbox sur la vraie boîte englobante du corps.
			_baked_half = _opaque_bbox_half(ref)
	_banim.animation = "dormant" if frames.has_animation("dormant") else "idle"
	_banim.play(_banim.animation)
	add_child(_banim)
	_sprite.visible = false            # conservé pour la logique/hitbox, masqué visuellement
	_banim_prev = global_position

## Synchronise l'AnimatedSprite2D du boss sur le carrier `_sprite` (échelle, position/bob, teinte,
## orientation) et choisit l'état (dormant/attack/walk/idle). Appelé dans toutes les branches.
func _drive_boss_anim(delta: float) -> void:
	if _banim == null:
		return
	if _atk_anim_t > 0.0:
		_atk_anim_t -= delta
	# Recouvre exactement le carrier : même taille de frame -> scale identique (flip via scale.x<0),
	# même décalage de lévitation, même teinte (flash dégât / phase / enrage / éveil).
	_banim.scale = _sprite.scale
	_banim.position = _sprite.position
	_banim.modulate = _sprite.modulate
	var moved := global_position.distance_to(_banim_prev)
	_banim_prev = global_position
	var sf := _banim.sprite_frames
	var want := "idle"
	if not active and sf.has_animation("dormant"):
		want = "dormant"                                  # pas encore défié : trône
	elif _hurt_flash > 0.0 and sf.has_animation("hurt"):
		want = "hurt"                                     # flinch au coup (boss 2-6)
	elif _atk_anim_t > 0.0 and sf.has_animation("attack"):
		want = "attack"                                   # salve en cours (jouée une fois)
	elif moved > 0.4 and sf.has_animation("walk"):
		want = "walk"
	if _banim.animation != want or not _banim.is_playing():
		_banim.play(want)

func _procedural_anim() -> void:
	# Image unique animée : lévitation + respiration + regard vers le joueur.
	var rage := 1.8 if phase >= 2 else 1.0
	var bob := sin(_idle_t * 2.2 * rage) * 6.0 * rage
	var breath := 1.0 + sin(_idle_t * 1.6 * rage) * 0.035
	var face := -1.0 if target.global_position.x < global_position.x else 1.0
	_sprite.position.y = bob
	_sprite.scale = Vector2(face * _boss_scale * breath, _boss_scale * breath)

## Demi-étendue (px) de la zone OPAQUE (alpha>0.5, donc corps sans l'aura) d'une texture, autour
## de son centre — pour caler le hitbox sur la silhouette réelle du boss cuit.
func _opaque_half(tex: Texture2D) -> Vector2:
	var im := tex.get_image()
	if im == null:
		return Vector2.ZERO
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_RGBA8)
	var w := im.get_width(); var h := im.get_height()
	var minx := w; var miny := h; var maxx := -1; var maxy := -1
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			if im.get_pixelv(Vector2i(x, y)).a > 0.5:
				minx = mini(minx, x); maxx = maxi(maxx, x)
				miny = mini(miny, y); maxy = maxi(maxy, y)
	if maxx < minx:
		return Vector2(w, h) * 0.3
	# demi-étendue = max de la distance au centre de la texture (hitbox centré sur le boss).
	var cx := w * 0.5; var cy := h * 0.5
	return Vector2(maxf(cx - minx, maxx - cx), maxf(cy - miny, maxy - cy))

## Demi-taille de la BOÎTE englobante opaque (largeur/2, hauteur/2), pour un perso décadré dans
## sa frame (planches 0/1) : cale le hitbox sur la silhouette réelle sans surévaluer un axe.
func _opaque_bbox_half(tex: Texture2D) -> Vector2:
	var im := tex.get_image()
	if im == null:
		return Vector2.ZERO
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_RGBA8)
	var w := im.get_width(); var h := im.get_height()
	var minx := w; var miny := h; var maxx := -1; var maxy := -1
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			if im.get_pixelv(Vector2i(x, y)).a > 0.5:
				minx = mini(minx, x); maxx = maxi(maxx, x)
				miny = mini(miny, y); maxy = maxi(maxy, y)
	if maxx < minx:
		return Vector2(w, h) * 0.3
	return Vector2(maxx - minx, maxy - miny) * 0.5

func get_bounds() -> Rect2:
	# Le Reflet a la stature d'un joueur (humanoïde), pas d'un colosse -> hitbox plus fine.
	if reflection:
		var rhalf := Vector2(60, 90)
		return Rect2(global_position - rhalf, rhalf * 2.0)
	# Hitbox CALÉE sur le sprite réellement rendu (taille de frame × échelle de base), avec un
	# léger retrait pour coller au CORPS visible (les portraits ont des marges transparentes).
	# Correction : l'ancien `115 * _boss_scale` donnait un hitbox ~2× trop large (on touchait le
	# boss à une distance incohérente ; cf. mission « audit des hitbox »).
	# Boss cuits (2-6) : hitbox calé sur la boîte OPAQUE du corps (aura/padding exclus) -> précis
	# quelle que soit la forme (idols étroits ou larges). Sinon ~90 % du sprite.
	if _baked_half.x > 0.0:
		var bh := _baked_half * absf(_boss_scale) * 0.92
		bh.x = maxf(bh.x, 44.0); bh.y = maxf(bh.y, 44.0)
		return Rect2(global_position - bh, bh * 2.0)
	var ts: Vector2 = _sprite.texture.get_size() if (_sprite != null and _sprite.texture != null) else Vector2(128, 128)
	var vis := ts * absf(_boss_scale)          # taille visuelle réelle (px)
	var half := vis * 0.45
	half.x = maxf(half.x, 44.0); half.y = maxf(half.y, 44.0)
	return Rect2(global_position - half, half * 2.0)

func take_damage(dmg: int, knockback: Vector2, crit: bool = false) -> void:
	# INVULNÉRABLE tant que le boss n'est pas réveillé (dormant) ou pendant sa
	# cinématique d'entrée : impossible de le tuer avant qu'il puisse riposter.
	if not active or _in_intro or _dead:
		return
	# TRANSITION DE PHASE : invulnérable le temps du rugissement (le joueur VOIT la phase changer).
	if _shift_t > 0.0:
		if _immune_txt_cd <= 0.0:
			_immune_txt_cd = 0.5
			GameData.spawn_floating_text(get_parent(), global_position + Vector2(0, -80),
				"IMMUNE" if _is_en() else "IMMUNISÉ", Color(0.75, 0.75, 0.85), 26)
		return
	# FENÊTRE D'OUVERTURE (juste après une attaque signature) : le boss encaisse plus.
	if _expose_t > 0.0:
		dmg = int(dmg * EXPOSE_MULT)
	dmg = _tempered(dmg)
	# Garde (finals) : dégâts réduits mais JAMAIS nuls -> le boss reste tuable (aucun softlock) ;
	# le nombre réduit affiché télégraphie la garde au joueur (frappe plutôt les ouvertures).
	if _guarding:
		dmg = maxi(1, int(dmg * GUARD_DR))
	health -= dmg
	# Un coup ne peut pas SAUTER une phase : les PV s'arrêtent au seuil, l'excédent est perdu.
	if phase < 3 and form_count() == 1:
		var floor_hp: int = int(max_health * (2.0 if phase == 1 else 1.0) / 3.0) - 1
		health = maxi(health, floor_hp)
	_hurt_flash = 0.12
	# Impact sur un boss : thud grave et lourd (identité « on frappe un colosse »).
	GameData.play_sfx("sfx_crit" if crit else "sfx_hit_boss", -4.0 if crit else -7.0)
	var tpos := global_position + Vector2(0, -60.0)   # au-dessus du grand sprite
	if crit:
		GameData.spawn_floating_text(get_parent(), tpos, str(dmg) + " !", Color(1.0, 0.55, 0.15), 38)
	else:
		GameData.spawn_floating_text(get_parent(), tpos, str(dmg), Color(1.0, 0.85, 0.3))
	velocity += knockback * 0.2          # résistance au recul
	if form_count() == 1:
		# Mondes 1 à 3 : 3 phases (2/3 puis 1/3 des PV) — vrais changements (patterns
		# plus denses via `phase` dans _run_patterns) + réplique de phase.
		if phase == 1 and health < max_health * 2 / 3:
			phase = 2
			_base_tint = Color(1, 0.4, 0.4)
			phase_changed.emit(2)
			_say("phase2")
			_begin_shift()
		elif phase == 2 and health < max_health / 3:
			phase = 3
			speed *= 1.15
			_base_tint = Color(1, 0.25, 0.3)
			phase_changed.emit(3)
			_say("phase3")
			_begin_shift()
	# Phase de DÉSESPOIR (finals) : sous 15 % de PV, dernière ligne droite (patterns denses, garde OFF).
	if _has_guard() and not _desperate and phase >= 3 and health > 0 and health < int(max_health * DESPERATE_HP_PCT):
		_trigger_desperation()
	# Réplique « acculé » (une fois, sous 20 % de PV).
	if not _said_low and form == form_count() and health > 0 and health < max_health * 0.2:
		_said_low = true
		_say("low")
	if health <= 0 and form < form_count():
		_next_form()
		return
	if health <= 0:
		_dead = true
		if _letterbox != null:
			GameData.hide_letterbox(_letterbox)
			_letterbox = null
		GameData.spawn_shockwave(get_parent(), global_position)              # onde de choc
		GameData.spawn_dissolve(get_parent(), _sprite, Color(0.85, 0.4, 1.0)) # désagrégation
		spawn_death_particles(40, 6.0)
		died.emit(global_position)
		queue_free()

# ------------------------------------------------------------------ refonte équilibrage (2026-12)
## Le combat est rythmé par des ÉTATS, pas seulement par une barre de vie :
##  - transition de phase : 1,6 s d'invulnérabilité + rugissement, puis attaque signature ;
##  - ouverture : après chaque signature, le boss s'immobilise et encaisse ×1,25 ;
##  - trempe : au-delà d'un débit de dégâts « normal », l'excédent est fortement réduit — une
##    combinaison démesurée reste plus rapide qu'un équipement moyen, mais ne tue plus en secondes.
const SHIFT_DUR := 1.6
const EXPOSE_DUR := 2.0
const EXPOSE_MULT := 1.25
const HIT_CAP_PCT := 0.05         # un coup ne retire jamais plus de 5 % des PV max
const FIGHT_TARGET := [50.0, 60.0, 75.0, 57.0, 65.0, 56.0, 72.0]   # s (dès le monde 4 : par forme)
const BURST_POOL := 0.06          # réserve (salve d'ouverture) avant que la trempe n'agisse
const BURST_DR := 0.25            # part de l'excédent réellement subie
## Rage : proportionnelle à la durée de combat visée (avant : 35 s pour tous -> avec des combats
## plus longs, tous les boss auraient passé l'essentiel du combat enragés).
const ENRAGE_BY_WORLD := [80.0, 90.0, 110.0, 160.0, 180.0, 230.0, 260.0]
var _shift_t := 0.0
var _expose_t := 0.0
var _burst := 0.0
var _immune_txt_cd := 0.0

func enrage_time() -> float:
	if reflection:
		return 250.0
	return ENRAGE_BY_WORLD[clampi(world_idx, 0, ENRAGE_BY_WORLD.size() - 1)]

## Débit (part des PV max par seconde) encaissé SANS réduction : ~1,5 × celui d'un joueur bien équipé
## du palier -> un jeu normal ne rencontre jamais la trempe, seule une combinaison démesurée la subit.
func _free_rate() -> float:
	var t: float = 64.0 if reflection else float(FIGHT_TARGET[clampi(world_idx, 0, FIGHT_TARGET.size() - 1)])
	return 2.5 / t

## Dégâts réellement subis après plafond par coup et trempe (jamais nuls : aucun blocage possible).
func _tempered(dmg: int) -> int:
	var d: float = minf(float(dmg), maxf(1.0, float(max_health) * HIT_CAP_PCT))
	var pool: float = float(max_health) * BURST_POOL
	var free: float = maxf(0.0, pool - _burst)
	var out: float = d if d <= free else free + (d - free) * BURST_DR
	_burst = minf(pool, _burst + out)
	return maxi(1, int(round(out)))

func _begin_shift() -> void:
	if health <= 0:
		return
	_shift_len = FORM_SHIFT_DUR if _refill else SHIFT_DUR
	_shift_t = _shift_len
	_seq.clear()
	_act("shift", true)
	_expose_t = 0.0
	_expose_fx(false)
	_lunge_t = 0.0
	_set_guard(false)
	GameData.play_sfx("sfx_boss_roar", -3.0)
	GameData.spawn_shockwave(get_parent(), global_position)
	# Second souffle : un soin pour l'équipe à chaque changement de phase (combats plus longs).
	phase_reward.emit(global_position)

signal phase_reward(pos: Vector2)

func _open_window() -> void:
	_expose_t = EXPOSE_DUR
	_expose_fx(true)

## Ouverture visible : « OUVERTURE ! » + halo doré (état uniquement visuel côté client coop).
func _expose_fx(on: bool) -> void:
	_exposed_fx = on
	if on:
		GameData.spawn_floating_text(get_parent(), global_position + Vector2(0, -95),
			"OPENING!" if _is_en() else "OUVERTURE !", Color(1.0, 0.9, 0.35), 28)
	if _coop and is_multiplayer_authority() and on:
		_net_expose.rpc()

var _exposed_fx := false
@rpc("authority", "unreliable", "call_remote")
func _net_expose() -> void:
	_expose_t = EXPOSE_DUR
	_expose_fx(true)

# ------------------------------------------------------------------ FORMES (monde 4 et plus)
func form_count() -> int:
	if reflection or world_idx >= 5:
		return 3
	return 2 if world_idx >= 3 else 1

func _circles() -> bool:
	return reflection or world_idx >= 4

const FORM_NAMES := {
	3: [["Cœur en fusion", "Molten Heart"]],
	4: [["Supernova", "Supernova"]],
	5: [["Forme Finale", "Final Form"], ["Dieu déchu", "Fallen God"]],
	6: [["Éclipse", "Eclipse"], ["Fin de toute lumière", "End of All Light"]],
	7: [["Enragé", "Enraged"], ["Ce que tu deviendras", "What You Will Become"]],
}
const FORM_TINT := {
	3: [Color(1.0, 0.62, 0.4)], 4: [Color(1.0, 0.75, 0.95)],
	5: [Color(1.0, 0.55, 0.95), Color(1.0, 0.4, 0.35)],
	6: [Color(0.8, 0.5, 1.0), Color(1.0, 0.3, 0.45)],
	7: [Color(0.85, 0.25, 0.55), Color(1.0, 0.2, 0.25)],
}

func _next_form() -> void:
	health = 1
	_refill = true                       # la vie remonte sous les yeux du joueur, jusqu'au maximum
	_desperate = false
	_fight_t = minf(_fight_t, enrage_time() * 0.5)
	speed *= 1.16
	damage = int(damage * 1.12)
	_apply_form(form + 1)
	phase = form
	_form_t = 3.0
	_begin_shift()
	phase_changed.emit(form)
	_said_low = false
	_say("phase%d" % form, true)
	if _coop and is_multiplayer_authority():
		_net_form.rpc(form)

## Apparence et gabarit d'une forme (hôte ET clients) : taille réelle, corps touchable, teinte, aura.
func _apply_form(n: int) -> void:
	if n <= form:
		return
	_boss_scale *= pow(FORM_GROW, n - form)
	_scale *= pow(FORM_GROW, n - form)
	var col: CollisionShape2D = get_node_or_null("Collision")
	if col != null:
		col.scale *= pow(1.12, n - form)
	form = n
	phase = maxi(phase, n)
	var k := 7 if reflection else world_idx
	_base_tint = FORM_TINT[k][n - 2]
	var base := boss_name.get_slice(" — ", 0)
	boss_name = "%s — %s" % [base, FORM_NAMES[k][n - 2][1 if _is_en() else 0]]
	if _form_aura == null:
		_form_aura = Sprite2D.new()
		_form_aura.texture = GameData.light_texture()
		_form_aura.z_index = -1
		add_child(_form_aura)
	_form_aura.modulate = Color(_base_tint.r, _base_tint.g, _base_tint.b, 0.4)
	_form_aura.scale = Vector2.ONE * (1.1 + 0.4 * n)
	var tw := _form_aura.create_tween().set_loops()
	tw.tween_property(_form_aura, "modulate:a", 0.7, 0.5)
	tw.tween_property(_form_aura, "modulate:a", 0.35, 0.5)
	# Transformation spectaculaire : éclair, ondes en chaîne, secousse.
	for i in 3:
		get_tree().create_timer(0.1 + 0.55 * i).timeout.connect(_form_burst)
	for p in get_tree().get_nodes_in_group("players"):
		if p.has_method("shake"):
			p.shake(16.0)
	GameData.rumble(0.8, 1.0, 0.8)
	GameData.play_sfx("sfx_transform", -1.0)

func _form_burst() -> void:
	if not is_instance_valid(self) or _dead or get_parent() == null:
		return
	GameData.spawn_shockwave(get_parent(), global_position)
	spawn_death_particles(18, 5.0)

@rpc("authority", "reliable", "call_remote")
func _net_form(n: int) -> void:
	_shift_len = FORM_SHIFT_DUR
	_shift_t = FORM_SHIFT_DUR
	_apply_form(n)
	phase = n

## Attaques PROPRES aux formes évoluées : jouées en plus des attaques ordinaires.
func _form_tick(delta: float) -> void:
	for s in _seq:
		s[0] -= delta
	var due := _seq.filter(func(s): return s[0] <= 0.0)
	_seq = _seq.filter(func(s): return s[0] > 0.0)
	for s in due:
		(s[1] as Callable).call()
	if form < 2 or _expose_t > 0.0:
		return
	_form_t -= delta
	if _form_t > 0.0:
		return
	_form_t = (8.5 if form == 2 else 6.0) * (0.75 if _enraged else 1.0)
	_act("sig", true)
	GameData.play_sfx("sfx_boss_roar", -9.0)
	var d: int = maxi(8, int(damage * 0.75))
	match 7 if reflection else world_idx:
		3: _form_golem(d)
		4: _form_aetherax(d)
		5: _form_creator(d)
		6: _form_shadow(d)
		_: _form_reflet(d)

func _later(t: float, c: Callable) -> void:
	_seq.append([t, c])

## Golem en fusion : une faille de lave court du boss vers le joueur, puis une gerbe de roche.
func _form_golem(d: int) -> void:
	var from := global_position
	var dir := _aim_dir()
	for lane in [-0.38, 0.0, 0.38]:
		for i in 7:
			var p := from + dir.rotated(lane) * (150.0 + 125.0 * i)
			_later(0.09 * i, func(): _hazard(p, 78.0, 0.8, d))
	_later(1.6, func(): _p_ring(14, 240.0, randf()))

## Aetherax, supernova : double spirale qui s'ouvre, puis couronne d'étoiles qui tombe.
func _form_aetherax(d: int) -> void:
	for i in 14:
		_later(0.13 * i, func():
			for k in 2:
				_fire(Vector2.from_angle(0.42 * i * _orbit_dir + PI * k), 270.0))
	var c := _player_pos()
	for i in 6:
		_later(0.5 + 0.12 * i, func(): _hazard(c + Vector2.from_angle(TAU * i / 6.0) * 170.0, 90.0, 0.9, d))

## Créateur : croix du jugement sur le joueur ; déchu, il quadrille toute la salle.
func _form_creator(d: int) -> void:
	var c := _player_pos()
	for i in range(-3, 4):
		_hazard(c + Vector2(145.0 * i, 0), 74.0, 1.0, d)
		if i != 0:
			_hazard(c + Vector2(0, 145.0 * i), 74.0, 1.0, d)
	if form >= 3:
		var s := GameData.ROOM_SIZE
		var o := _arena_center() - s * 0.5
		var odd := randi() % 2
		_later(1.5, func():
			for x in 6:
				for y in 4:
					if (x + y) % 2 == odd:
						_hazard(o + Vector2(s.x * (x + 0.5) / 6.0, s.y * (y + 0.5) / 4.0), 95.0, 1.15, d))
	else:
		_later(1.2, func(): _p_ring(18, 260.0, randf()))

## Ombre : elle plonge et surgit dans le dos du joueur ; à la fin, une éclipse se referme sur lui.
func _form_shadow(d: int) -> void:
	_blink(d, 0.0)
	if form >= 3:
		var c := _player_pos()
		for r in 3:
			_later(1.4 + 0.55 * r, func():
				for i in 10 - 2 * r:
					_hazard(c + Vector2.from_angle(TAU * i / (10 - 2 * r)) * (420.0 - 130.0 * r), 85.0, 0.8, d))

## Reflet : enchaînement d'esquives et de frappes, comme le joueur ; puis mille échos.
func _form_reflet(d: int) -> void:
	for i in form:
		_blink(d, 0.85 * i)
	if form >= 3:
		for i in 10:
			_later(2.6 + 0.16 * i, func(): _p_spread(3, deg_to_rad(16), 400.0))

## Disparition puis réapparition ANNONCÉE (zone au sol) près du joueur, suivie d'une salve.
func _blink(d: int, at: float) -> void:
	_later(at, func():
		var to := _player_pos() - _aim_dir() * -150.0
		var o := _arena_center() - GameData.ROOM_SIZE * 0.5
		to = to.clamp(o + Vector2(110, 110), o + GameData.ROOM_SIZE - Vector2(110, 110))
		_hazard(to, 120.0, 0.65, d)
		_later(0.65, func():
			global_position = to
			velocity = Vector2.ZERO
			_act("charge", true)
			_p_ring(8 + 2 * form, 280.0, randf())))
