extends SceneTree
## NEXT : garde, parades, esquive, armes NG+, impacts, caméra (headless).
var fails := 0
func ck(l: String, ok: bool) -> void:
	print("  [%s] %s" % ["OK" if ok else "KO", l])
	if not ok: fails += 1

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	gd.dev_run = true
	gd.next_quality = 2
	var A = load("res://scripts/next/NextActor.gd")
	var Fx = load("res://scripts/next/NextFx.gd")
	var Moves = load("res://scripts/next/NextHeroMoves.gd")
	var root := Node3D.new()
	get_root().add_child(root)
	for q in [[5, "reaper"], [6, "quake"], [9, "cursed"]]:
		var a = A.create({"kind": "player", "key": "p", "cls": 1, "weapon": q[0]})
		ck("arme %d : enchaînement %s" % q, a._style == q[1])
		a.free()
		for n in 3:
			var m: Dictionary = Moves.melee(q[1], n)
			ck("%s coup %d : pose-clés ordonnées, champs complets" % [q[1], n + 1], m.keys.size() >= 3 and (m.fx in ["cross"] or (m.has("mirror") and m.has("tilt"))))
	for sh in range(1, 7):
		var e := {"kind": "player", "key": "p", "cls": 0, "weapon": 0, "shield": sh, "pos": Vector2.ZERO, "hp": 1.0, "hpv": 100, "maxhp": 100, "atk_n": 0, "block_n": 0, "block_kind": 0}
		var a = A.create(e)
		root.add_child(a)
		a.apply(e, 0.016)
		ck("bouclier %d : modèle sur le bras" % sh, a._shield != null and a._shield.get_parent() == a._elbows[0] and a._shield.get_child_count() > 0)
		var rest: Vector3 = a._shield.global_position
		e.block = true
		for i in 30: a.apply(e, 0.016)
		ck("  garde : le bouclier passe devant le buste", a._shield.global_position.z > rest.z + 0.25)
		for k in [1, 2, 3]:
			e.block_n += 1
			e.block_kind = k
			a.apply(e, 0.016)
			ck("  parade %d : %s" % [k, ["bras qui encaisse", "renvoi", "garde brisée"][k - 1]], (a._broken > 0.0) if k == 3 else (a._bash > 0.0 and (a._bash_amp > 0.0) == (k == 1)))
			for i in 20: a.apply(e, 0.016)
		e.block = false
		for i in 60: a.apply(e, 0.016)
		ck("  retour au bras", a._shield.transform.is_equal_approx(a.SHIELD_CARRY))
		a.free()
	# coup reçu, esquive, monstre
	var e2 := {"kind": "player", "key": "p", "cls": 3, "pos": Vector2.ZERO, "hp": 1.0, "hpv": 100, "maxhp": 100, "dashing": true, "atk_n": 0}
	var h = A.create(e2)
	root.add_child(h)
	for i in 8:
		e2.pos = Vector2(i * 12, 0)
		h.apply(e2, 0.016)
	ck("esquive : pose et silhouettes", h._dash_w > 0.9 and get_nodes_in_group("next_fx").size() > 0)
	e2.dashing = false
	for i in 8: h.apply(e2, 0.016)
	ck("réception glissée", h._skid > 0.0)
	e2.hpv = 70
	h.apply(e2, 0.016)
	ck("coup reçu : arrêt sur image et recul", h._stop > 0.0 and h._hurt > 0.2)
	var e3 := {"kind": "enemy", "key": "e", "type": 0, "pos": Vector2.ZERO, "hp": 1.0, "hpv": 50, "maxhp": 50, "tele": true}
	var m = A.create(e3)
	root.add_child(m)
	m.apply(e3, 0.016)
	ck("monstre : surgit du sol", m._spawn > 0.0 and m._body.scale.y < 0.5)
	for i in 40: m.apply(e3, 0.016)
	ck("monstre : prépare son coup", m._tele_w >= 1.0 and m._spawn == 0.0)
	# Toiles : jamais dressées au-dessus de la tête, soulevées par la course, retombées à l'arrêt.
	for c in [0, 1, 4, 5]:
		var ec := {"kind": "player", "key": "c", "cls": c, "pos": Vector2.ZERO, "hp": 1.0, "hpv": 100, "maxhp": 100, "atk_n": 0, "look": Vector2.RIGHT}
		var ac = A.create(ec)
		root.add_child(ac)
		var hem := func() -> Vector3:
			var sk: Skeleton3D = ac._cloths[0]
			var last := sk.get_bone_count() - 1
			return ac.global_transform.affine_inverse() * (sk.global_transform * (sk.get_bone_global_pose(last) * sk.get_bone_rest(last).origin))
		for i in 60: ac.apply(ec, 0.016)
		var still: Vector3 = hem.call()
		var hang: float = still.y - ac.to_local(ac._cloths[0].global_position).y
		ec.dashing = true
		var top := -INF
		var far := 0.0
		for i in 14:
			ec.pos += Vector2(10, 0)
			ac.apply(ec, 0.016)
			top = maxf(top, hem.call().y - ac.to_local(ac._head.global_position).y)
			far = maxf(far, hem.call().y - ac.to_local(ac._cloths[0].global_position).y - hang)      # depuis l'attache : le corps plonge aussi
		ck("toile du héros %d : sous la tête pendant l'esquive (%.2f), soulevée (%.2f)" % [c, top, far], top < 0.0 and far > 0.1)
		for fx in get_nodes_in_group("next_fx"):       # sans image affichée ils s'accumulent jusqu'au plafond
			fx.free()
		Fx.ghost(ac, Color.WHITE)
		var ghosts := get_nodes_in_group("next_fx")
		ck("  silhouette : toile copiée avec son pli", ghosts[-1].find_children("*", "Skeleton3D", true, false).size() == ac._cloths.size())
		ec.dashing = false
		for i in 150: ac.apply(ec, 0.016)
		ck("  retombée à l'arrêt", hem.call().distance_to(still) < 0.08)
		ac.free()
	for fx in get_nodes_in_group("next_fx"):
		fx.free()
	Fx.ring(root, Vector3.ZERO, Color.ORANGE, 3.0, 0.3)
	var wave = get_nodes_in_group("next_fx")[-1]
	ck("onde au sol : front fondu par le shader, carré partagé", wave.material_override is ShaderMaterial and wave.mesh is PlaneMesh)
	for i in 30: await process_frame
	ck("onde au sol : libérée à la fin", not is_instance_valid(wave))
	Fx.burst(root, Vector3.ZERO, Color(0.5, 0.45, 0.4), 10, 4.0, 0.3, 0.1)
	var puff = get_nodes_in_group("next_fx")[-1]
	Fx.burst(root, Vector3.ZERO, Color(0.72, 0.38, 1.0), 10, 4.0, 0.3, 0.1)
	var mote = get_nodes_in_group("next_fx")[-1]
	ck("gerbe : poussière mate, magie lumineuse, points fondus face caméra", puff.material_override.blend_mode == BaseMaterial3D.BLEND_MODE_MIX and mote.material_override.blend_mode == BaseMaterial3D.BLEND_MODE_ADD and mote.mesh is QuadMesh and mote.material_override.billboard_mode == BaseMaterial3D.BILLBOARD_PARTICLES)
	var before := root.get_child_count()
	Fx.pillar(root, Vector3.ZERO, Color.GOLD, 1.0, 4.0, 0.3)
	var beam: Node3D = root.get_child(-1)
	ck("colonne : faisceau fondu (shader)", root.get_child_count() == before + 1 and (beam.get_child(0) as MeshInstance3D).material_override is ShaderMaterial)
	await create_timer(0.9).timeout                 # vrai délai : sans fenêtre, les images défilent bien plus vite
	ck("gerbes et colonne libérées", not is_instance_valid(puff) and not is_instance_valid(mote) and not is_instance_valid(beam))
	for nat in Fx.NATURE:
		Fx.impact(root, Vector3.ZERO, nat, 1.0, Vector3.RIGHT)
	for i in 10: await process_frame
	ck("effets plafonnés (%d)" % get_nodes_in_group("next_fx").size(), get_nodes_in_group("next_fx").size() <= Fx.MAX_LIVE)
	for w in range(0, 10):
		var pr = A.create({"kind": "proj", "key": "j", "friendly": true, "wpn": w, "pos": Vector2.ZERO})
		ck("projectile arme %d" % w, pr._spin.get_child_count() > 0)
		pr.free()
	var shapes := {}                 # chaque lanceur a SA forme : nombre de pièces et de triangles distincts
	for st in [-1, 11, 12, 16, 17, 0, 1, 2, 3, 4, 5, 6, 7]:
		var pr = A.create({"kind": "proj", "key": "j", "style": st, "poison": st == 17, "pos": Vector2.ZERO})
		var sig := ""
		for c in pr._spin.find_children("*", "MeshInstance3D", true, false):
			sig += "%s|%d" % [c.mesh.get_aabb(), c.mesh.get_surface_count()]
		ck("tir hostile %d : forme propre" % st, sig != "" and not shapes.has(sig))
		shapes[sig] = st
		var twin = A.create({"kind": "proj", "key": "k", "style": st, "poison": st == 17, "pos": Vector2.ZERO})
		ck("tir hostile %d : forme réutilisée" % st, twin._spin.get_child(0).mesh == pr._spin.get_child(0).mesh and twin._spin.get_child_count() == 1 and twin._spin_axis == pr._spin_axis)
		twin.free()
		pr.free()
	# Caisses : trois formes, choisies par la clé (même forme chez tous les joueurs).
	var room = load("res://scripts/next/NextRoom.gd").new()
	root.add_child(room)
	var forms := {}
	var same := true
	for i in 12:
		var it := {"key": "cr%d" % i, "pos": Vector2.ZERO}
		var a1: Node3D = room._make_prop("crates", it)
		var a2: Node3D = room._make_prop("crates", it)
		forms[a1.get_child_count()] = true
		same = same and a1.get_child_count() == a2.get_child_count() and is_equal_approx(a1.rotation.y, a2.rotation.y)
		a1.free()
		a2.free()
	ck("caisses : %d formes, identiques pour une même clé" % forms.size(), forms.size() == 3 and same)
	print("FAILS: ", fails)
	quit()
