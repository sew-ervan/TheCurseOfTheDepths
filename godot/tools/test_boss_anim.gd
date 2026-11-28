extends SceneTree
## Test de l'ANIMATION DES BOSS (0 Roi Gobelin / 1 Roi Liche) : les SpriteFrames se construisent
## (dormant/idle/attack/walk), le boss reçoit son AnimatedSprite2D, le carrier `_sprite` reste
## logique+invisible (hitbox get_bounds intact), les portraits (2-6) gardent le sprite statique,
## et l'état d'anim suit (dormant quand pas défié, attack pendant une salve).
var _fails := 0

func _initialize() -> void:
	await process_frame
	var GameData = get_root().get_node("GameData")
	print("=== TEST animation des boss ===")

	# 1. SpriteFrames construits pour 0 et 1, avec les 4 animations et les bons comptes de frames.
	for wi: int in [0, 1]:
		var sf: SpriteFrames = GameData.boss_anim_frames(wi)
		_check("boss %d : SpriteFrames construit" % wi, sf != null)
		if sf == null: continue
		var cfg: Dictionary = GameData.BOSS_ANIM_MAP[wi]
		for an: String in cfg.keys():
			_check("boss %d : anim '%s' présente" % [wi, an], sf.has_animation(an))
			_check("boss %d : '%s' a %d frames" % [wi, an, cfg[an].size()],
				sf.get_frame_count(an) == cfg[an].size())
		_check("boss %d : attaque NE boucle PAS (joue une fois)" % wi, not sf.get_animation_loop("attack"))
		_check("boss %d : idle boucle" % wi, sf.get_animation_loop("idle"))
		_check("boss %d : cache (même instance au 2e appel)" % wi, GameData.boss_anim_frames(wi) == sf)

	# 2. Les portraits uniques (2-6) n'ont pas d'animation de planche.
	_check("boss 2 (portrait) : pas d'anim de planche", GameData.boss_anim_frames(2) == null)

	# 3. Boss 0 instancié : AnimatedSprite2D monté, carrier invisible, hitbox intact.
	var scene := load("res://scenes/enemies/Boss.tscn") as PackedScene
	var b = scene.instantiate()
	b.world_idx = 0
	b.reflection = false
	get_root().add_child(b)
	await process_frame
	await process_frame
	var banim = b.get("_banim")
	var carrier = b.get("_sprite")
	_check("boss 0 : _banim créé", banim != null)
	_check("boss 0 : _banim joue les vraies frames", banim != null and banim.sprite_frames != null)
	_check("boss 0 : carrier invisible (mais conservé)", carrier != null and not carrier.visible)
	_check("boss 0 : carrier garde sa texture (hitbox)", carrier != null and carrier.texture != null)
	var bounds: Rect2 = b.get_bounds()
	_check("boss 0 : hitbox non vide (get_bounds intact)", bounds.size.x > 80.0 and bounds.size.y > 80.0)

	# 4. État : pas défié -> 'dormant' (trône) ; en salve -> 'attack'.
	b.active = false
	b.call("_drive_boss_anim", 0.016)
	_check("boss 0 : dormant -> anim 'dormant' (trône)", banim != null and banim.animation == "dormant")
	b.active = true
	b.set("_atk_anim_t", 0.6)
	b.call("_drive_boss_anim", 0.016)
	_check("boss 0 : salve -> anim 'attack'", banim != null and banim.animation == "attack")
	# Carrier et anim partagent l'échelle (recouvrement) et la teinte (flash/phase).
	_check("boss 0 : _banim suit l'échelle du carrier", banim != null and banim.scale == carrier.scale)
	b.queue_free()
	await process_frame

	# 5. Boss 2 (portrait) : pas de planche 8×4, mais animation CUITE (rig VFX) -> _banim présent,
	# carrier invisible. (L'animation détaillée des boss cuits est couverte par test_boss_baked.gd.)
	_check("boss 2 : pas de planche 8×4 (boss_anim_frames null)", GameData.boss_anim_frames(2) == null)
	var b2 = scene.instantiate()
	b2.world_idx = 2
	b2.reflection = false
	get_root().add_child(b2)
	await process_frame
	await process_frame
	_check("boss 2 : _banim cuit présent (portrait animé, plus statique)", b2.get("_banim") != null)
	_check("boss 2 : carrier invisible (animé par _banim)", not b2.get("_sprite").visible)
	b2.queue_free()
	await process_frame

	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()

func _check(label: String, ok: bool) -> void:
	print(("  [OK]  " if ok else "  [FAIL] ") + label)
	if not ok: _fails += 1
