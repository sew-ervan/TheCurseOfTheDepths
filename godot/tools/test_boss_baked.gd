extends SceneTree
## Test des animations CUITES des boss 2-6 : SpriteFrames (idle/attack/hurt), intégration dans
## Boss (carrier préservé pour le hitbox mais invisible, _banim animé), stature correcte (hitbox
## bien plus petit que le portrait 1500 px brut), et états hurt/attack.
var _fails := 0

func _initialize() -> void:
	await process_frame
	var GameData = get_root().get_node("GameData")
	print("=== TEST animations cuites boss 2-6 ===")

	# 1. SpriteFrames pour chaque boss 2..6.
	for wi in [2, 3, 4, 5, 6]:
		var sf: SpriteFrames = GameData.boss_baked_frames(wi)
		_check("boss %d : SpriteFrames cuit" % wi, sf != null)
		if sf == null: continue
		_check("boss %d : idle 8 frames" % wi, sf.get_frame_count("idle") == 8)
		_check("boss %d : attack 8 frames" % wi, sf.get_frame_count("attack") == 8)
		_check("boss %d : hurt 4 frames" % wi, sf.get_frame_count("hurt") == 4)
		_check("boss %d : idle boucle, attack non" % wi, sf.get_animation_loop("idle") and not sf.get_animation_loop("attack"))
		_check("boss %d : cache" % wi, GameData.boss_baked_frames(wi) == sf)

	# 2. Boss 2 (Reine) instancié : rig cuit monté, carrier préservé+invisible, hitbox raisonnable.
	var scene := load("res://scenes/enemies/Boss.tscn") as PackedScene
	var b = scene.instantiate()
	b.world_idx = 2
	b.reflection = false
	get_root().add_child(b)
	await process_frame
	await process_frame
	_check("boss 2 : _banim créé", b.get("_banim") != null)
	_check("boss 2 : anim cuite active (_baked_anim)", b.get("_baked_anim") == true)
	var carrier = b.get("_sprite")
	_check("boss 2 : carrier invisible", carrier != null and not carrier.visible)
	_check("boss 2 : carrier = frame cuite (pas le portrait 1500px)", carrier != null and carrier.texture != null and carrier.texture.get_width() < 700)
	var bounds: Rect2 = b.get_bounds()
	_check("boss 2 : hitbox collé au corps (<340px, pas le cadre entier)", bounds.size.x < 340 and bounds.size.y < 360)
	_check("boss 2 : hitbox non dégénéré (>120px)", bounds.size.x > 120 and bounds.size.y > 120)

	# 3. États : hurt quand touché, attack en salve.
	b.set("_hurt_flash", 0.1)
	b.call("_drive_boss_anim", 0.016)
	_check("boss 2 : touché -> anim 'hurt'", b.get("_banim").animation == "hurt")
	b.set("_hurt_flash", 0.0)
	b.set("_atk_anim_t", 0.5)
	b.call("_drive_boss_anim", 0.016)
	_check("boss 2 : salve -> anim 'attack'", b.get("_banim").animation == "attack")
	b.queue_free()
	await process_frame

	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()

func _check(label: String, ok: bool) -> void:
	print(("  [OK]  " if ok else "  [FAIL] ") + label)
	if not ok: _fails += 1
