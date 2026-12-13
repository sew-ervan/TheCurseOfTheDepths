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
	print("FAILS: ", fails)
	quit()
