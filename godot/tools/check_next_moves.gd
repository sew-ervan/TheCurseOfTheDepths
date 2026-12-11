extends SceneTree
## Vérifie les gestes de boss, les modèles sculptés et la réaction du décor du NEXT Mode (headless).
var _fails := 0
func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	gd.dev_run = true
	gd.next_quality = 2
	var Moves = load("res://scripts/next/NextBossMoves.gd")
	var A = load("res://scripts/next/NextActor.gd")
	var Fx = load("res://scripts/next/NextFx.gd")
	var bad := []
	var seen := {}
	for w in 8:
		for act in ["spread", "ring", "charge", "dash", "summon", "sig", "sig0", "sig1", "sig2", "sig3"]:
			var m: Dictionary = Moves.get_move(w, act)
			if m.has("style"):
				continue
			var prev := 0.0
			for q in m["keys"]:
				if float(q[0]) <= prev or float(q[0]) >= 1.0:
					bad.append("%d/%s" % [w, act])
				prev = q[0]
			if float(m.hit) <= 0.0 or float(m.hit) >= 1.0 or float(m.dur) <= 0.0:
				bad.append("%d/%s" % [w, act])
			if act in ["spread", "ring", "charge", "sig"] and w < 7:
				seen[hash(m["keys"])] = true
	_check("poses-clés valides %s" % str(bad), bad.is_empty())
	_check("4 gestes distincts par boss (%d/28)" % seen.size(), seen.size() >= 24)
	# Chaque boss joue chaque geste, puis revient au repos.
	var root := Node3D.new()
	get_root().add_child(root)
	var sculpted := 0
	for w in 7:
		var e := {"kind": "boss", "key": "b", "world": w, "hp": 1.0, "hpv": 100, "pos": Vector2.ZERO, "act": "", "act_n": 0, "act_dir": Vector2.RIGHT}
		var a = A.create(e)
		root.add_child(a)
		for mi in a.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh != null and mi.mesh.resource_path.begins_with("res://assets/next/sculpt.res"):
				sculpted += 1
		a.apply(e, 0.016)
		for act in ["spread", "ring", "charge", "dash", "summon", "sig"]:
			e.act = act
			e.act_n += 1
			a.apply(e, 0.016)
			var moved: bool = a._act_t > 0.0
			Fx.shocks.clear()
			for f in 120:
				a.apply(e, 0.016)
			if not moved or a._act_t != 0.0 or not a._act_hit:
				_check("boss %d : geste %s" % [w, act], false)
		e.act = "shift"
		e.act_n += 1
		a.apply(e, 0.016)
		_check("boss %d : gestes joués, aucun pendant un changement de phase" % w, a._act_t == 0.0)
		a.free()
	_check("modèles de boss sculptés (%d maillages)" % sculpted, sculpted > 40)
	# La simulation annonce bien ses attaques, et le décor réagit.
	gd.render_mode = 1
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	main._dev_cfg["world"] = 5
	main._dev_launch(true, false)
	for i in 30:
		await process_frame
	var boss = null
	for x in get_nodes_in_group("enemies"):
		if x.has_method("_set_guard"):
			boss = x
	var got := []
	for fn in [func(): boss._p_ring(4, 100.0), func(): boss._p_spread(3, 0.5, 100.0), func(): boss._p_summon(), func(): boss._sig_createur(5)]:
		for i in 3:
			await physics_frame
		fn.call()
		got.append(boss.act)
	_check("attaques annoncées par la simulation %s" % str(got), got[0] == "ring" and got[1] == "spread" and got[2] == "summon" and str(got[3]).begins_with("sig"))
	var stage = null
	for c in main.get_children():
		if c.get_script() != null and str(c.get_script().resource_path).ends_with("NextStage.gd"):
			stage = c
	var n0 := get_nodes_in_group("next_fx").size()
	Fx.shock(Vector3(4, 0, 4), 1.0)
	stage._sync_shocks(Vector3(4, 0, 4), 0.016)
	_check("le décor réagit au choc (effets %d -> %d, ondes %d)" % [n0, get_nodes_in_group("next_fx").size(), stage._waves.size()], get_nodes_in_group("next_fx").size() > n0 and stage._waves.size() >= 1 and Fx.shocks.is_empty())
	stage._room3d.chip(Vector3(4, 0, 4))
	print("FAILS: %d" % _fails)
	quit()
func _check(l: String, ok: bool) -> void:
	if not ok: _fails += 1
	print("  ", "OK   " if ok else "FAIL ", l)
