extends SceneTree
## Test de la MÉCANIQUE SIGNATURE des boss : une zone télégraphiée inflige bien des dégâts
## au joueur présent dans le rayon (et pas hors du rayon) après le délai, puis que chaque
## boss déclenche sa mécanique distinctive sans erreur (solo).
class Dummy extends Node2D:
	var HIT_ZONE := 1
	var hits := 0
	func is_invincible() -> bool: return false
	func take_damage(_d: int, _kb: Vector2, _kind := 0, _from := 0.0) -> void: hits += 1

func _initialize() -> void:
	var fails := 0
	var room := Node2D.new()
	get_root().add_child(room)
	var dummy := Dummy.new()
	dummy.global_position = Vector2(600, 400)
	room.add_child(dummy)
	await _wait(0.1)      # laisse la boucle principale démarrer (get_tree()/create_timer valides)

	# Boss isolé (IA désactivée) : seules les zones EXPLICITES agissent.
	var b = load("res://scenes/enemies/Boss.tscn").instantiate()
	b.world_idx = 1
	b.target = dummy
	room.add_child(b)
	b.active = true; b._in_intro = false
	b.set_physics_process(false); b.set_process(false)

	# 1) Zone centrée sur le joueur : touché après le délai.
	dummy.hits = 0
	b._hazard(dummy.global_position, 160.0, 0.2, 25)
	await _wait(0.45)
	var in_ok: bool = dummy.hits >= 1
	print("[Zone -> joueur dedans] touches=%d (attendu >=1) -> %s" % [dummy.hits, in_ok])
	if not in_ok: fails += 1

	# 2) Zone loin du joueur : non touché.
	dummy.hits = 0
	b._hazard(dummy.global_position + Vector2(700, 0), 120.0, 0.2, 25)
	await _wait(0.45)
	var out_ok: bool = dummy.hits == 0
	print("[Zone -> joueur dehors] touches=%d (attendu 0) -> %s" % [dummy.hits, out_ok])
	if not out_ok: fails += 1
	b.queue_free()

	# 3) Chaque boss : sa mécanique signature s'exécute sans erreur (smoke test, sans attente).
	var dummy2 := Dummy.new()
	dummy2.global_position = Vector2(9000, 9000)   # loin : ses zones ne polluent rien
	room.add_child(dummy2)
	for w in range(0, 7):
		var bw = load("res://scenes/enemies/Boss.tscn").instantiate()
		bw.world_idx = w
		bw.target = dummy2
		room.add_child(bw)
		bw.active = true; bw._in_intro = false
		bw.global_position = Vector2(9000, 8900)
		bw._sig_t = 0.0; bw.phase = 2
		bw._boss_signature(0.1)
		print("[Boss %d %s] signature OK" % [w, bw.boss_name])
		bw.set_physics_process(false)

	print("---------------------------------------------")
	print("FAILS: %d" % fails)
	quit()

func _wait(s: float) -> void:
	await create_timer(s).timeout
