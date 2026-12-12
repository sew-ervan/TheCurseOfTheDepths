extends SceneTree
## PB4 — bombes : l'animation ne retarde jamais les dégâts, la zone affichée = la hitbox, tout se
## libère proprement, la couche NEXT reçoit le rayon. Headless, disque verrouillé. Joué dans les DEUX
## rendus : en NEXT le monde 2D est masqué et une particule invisible ne signale jamais sa fin.
var _fails := 0
func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	for mode in [gd.RenderMode.OG, gd.RenderMode.NEXT]:
		print("--- rendu %s" % ("OG" if mode == gd.RenderMode.OG else "NEXT"))
		gd.render_mode = mode
		await _run(gd, main)
	print("FAILS: %d" % _fails)
	quit()

func _run(gd, main) -> void:
	gd.start_new_run()
	gd.run_omen = {}
	main._start_dungeon()
	for f in 4:
		await process_frame
	var w = main._current
	_check("rendu 3D %s" % ("actif" if gd.next_active else "inactif"), gd.next_active == (gd.render_mode == gd.RenderMode.NEXT))
	var r = w._room
	for c in r.get_children():
		if c.is_in_group("enemies"):
			c.free()
	var c0: Vector2 = gd.ROOM_SIZE * 0.5
	w._player.global_position = c0 + Vector2(-400, 0)
	var before: int = r.get_child_count()
	r._place_bomb(c0)
	var b = r._bombs_active[0]
	_check("visuel BombFx (rayon %.0f = BOMB_RADIUS)" % float(b.node.radius), b.node.get("radius") == r.BOMB_RADIUS)
	var props = load("res://scripts/next/NextBridge.gd").room_props(r)
	_check("NEXT : la bombe expose son rayon", props.bombs.size() == 1 and float(props.bombs[0].radius) == r.BOMB_RADIUS)
	# Ennemi factice juste DANS le rayon et un juste DEHORS.
	var hits := {}
	var mk := func(name: String, pos: Vector2):
		var e := Node2D.new()
		e.name = name
		e.add_to_group("enemies")
		e.set_script(load("res://tools/_dummy_enemy.gd"))
		r.add_child(e)
		e.global_position = pos
		return e
	var ein = mk.call("in", c0 + Vector2(r.BOMB_RADIUS - 2.0, 0))
	var eout = mk.call("out", c0 + Vector2(0, r.BOMB_RADIUS + 2.0))
	# Avance la mèche à la main jusqu'à l'explosion : dégâts au frame exact où la mèche atteint 0.
	var frames := 0
	while r._bombs_active.size() > 0 and frames < 400:
		r._handle_bombs(1.0 / 60.0)
		frames += 1
		if r._bombs_active.size() > 0:
			_assert_no_hit(ein, frames)
	_check("explosion après la mèche (%d frames ~ %.2f s)" % [frames, frames / 60.0], absf(frames / 60.0 - r.BOMB_FUSE) < 0.05)
	_check("dégâts appliqués dans le MÊME frame que l'explosion (cible dans le rayon)", int(ein.get_meta("hits", 0)) == 1)
	_check("cible hors du rayon épargnée", int(eout.get_meta("hits", 0)) == 0)
	var blast := false
	for bl in gd.next_blasts:
		if float(bl.get("radius", 0.0)) == r.BOMB_RADIUS and str(bl.get("kind", "")) == "bomb":
			blast = true
	_check("NEXT : explosion enregistrée avec rayon et type", blast)
	ein.free(); eout.free()
	await process_frame
	var fx_peak: int = r.get_child_count() - before
	await create_timer(4.6).timeout
	var left: int = r.get_child_count() - before
	_check("effets libérés après l'animation (%d nœuds d'effet -> %d)" % [fx_peak, left], left <= 0)
	# Mort d'un ennemi et impact d'un tir : mêmes gerbes à usage unique, mêmes exigences.
	var foe = load("res://scenes/enemies/Enemy.tscn").instantiate()
	r.add_child(foe)
	foe.global_position = c0
	var box := Node2D.new()
	r.add_child(box)
	var shot = load("res://scenes/Projectile.tscn").instantiate()
	box.add_child(shot)
	shot.global_position = c0
	var n0 := _one_shots(w)
	foe.spawn_death_particles()
	shot._spawn_impact()
	foe.queue_free()
	shot.queue_free()
	await process_frame
	await process_frame
	var made := _one_shots(w) - n0
	await create_timer(1.6).timeout
	_check("mort et impact : gerbes créées (%d) puis libérées (reste %d)" % [made, _one_shots(w) - n0], made == 2 and _one_shots(w) == n0)
	main._show_menu()
	await process_frame
	await process_frame

func _one_shots(n: Node) -> int:
	return n.find_children("*", "CPUParticles2D", true, false).filter(func(p): return p.one_shot).size()

func _assert_no_hit(e, frame: int) -> void:
	if int(e.get_meta("hits", 0)) > 0:
		_check("pas de dégâts avant la fin de la mèche (frame %d)" % frame, false)

func _check(label: String, cond: bool) -> void:
	print(("  OK   " if cond else "  FAIL ") + label)
	if not cond:
		_fails += 1
