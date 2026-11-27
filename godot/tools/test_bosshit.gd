extends SceneTree
## Test des HITBOX de boss (Priorité 4.15/16) : la zone de collision doit CORRESPONDRE au
## sprite visible (ni « toucher à distance incohérente », ni « attaque qui traverse »).
## Vérifie sur plusieurs boss que get_bounds() est calé sur la taille rendue du sprite.
var _fails := 0

func _initialize() -> void:
	await process_frame
	print("=== TEST hitbox des boss ===")
	var scene := load("res://scenes/enemies/Boss.tscn")
	for wi in [0, 3, 5]:                     # spritesheet, portrait moyen, grand boss
		var b = scene.instantiate()
		b.world_idx = wi
		b.global_position = Vector2(500, 500)
		get_root().add_child(b)
		await process_frame
		b.set_physics_process(false); b.set_process(false)   # fige l'IA (pas de contamination)
		b.active = true; b._in_intro = false

		var bounds: Rect2 = b.get_bounds()
		var ts: Vector2 = b._sprite.texture.get_size()
		var vis: Vector2 = ts * absf(b._boss_scale)        # taille visuelle réelle
		var half := bounds.size * 0.5
		# 1. Le hitbox est DANS la silhouette du sprite (pas plus large que le visuel).
		_check("boss %d : hitbox <= sprite visible (%.0f <= %.0f)" % [wi, half.x, vis.x * 0.5 + 2.0],
			half.x <= vis.x * 0.5 + 2.0 and half.y <= vis.y * 0.5 + 2.0)
		# 2. Le hitbox reste conséquent (l'attaque ne traverse pas un boss ridiculement petit).
		_check("boss %d : hitbox conséquent (demi >= 40)" % wi, half.x >= 40.0 and half.y >= 40.0)
		# 3. Hitbox CALÉ sur le sprite (demi ~ 0.45 × visuel) et cohérent entre boss de tailles
		# de texture différentes (l'ancien 115*scale donnait 207px pour boss 0, 52px pour boss 5).
		_check("boss %d : centre dans le hitbox" % wi, bounds.has_point(b.global_position))
		var ratio := half.x / (vis.x * 0.5)    # part de la demi-largeur VISIBLE couverte par le hitbox
		_check("boss %d : hitbox calé au sprite (couvre %.0f%% du visible, dans [80,100])" % [wi, ratio * 100.0],
			ratio >= 0.8 and ratio <= 1.0)
		# 4. Une attaque de mêlée sur le corps TOUCHE (try_melee_hit via get_bounds().intersects).
		var body_rect: Rect2 = Rect2(b.global_position - Vector2(20, 20), Vector2(40, 40))
		_check("boss %d : mêlée sur le corps touche" % wi, b.get_bounds().intersects(body_rect))
		b.queue_free()
		await process_frame

	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()

func _check(label: String, ok: bool) -> void:
	if ok:
		print("  [OK]  %s" % label)
	else:
		print("  [FAIL] %s" % label)
		_fails += 1
