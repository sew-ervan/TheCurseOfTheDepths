extends SceneTree
## NEXT, justesse des mouvements (headless) : pieds au sol, arme tenue en courant, coup des monstres
## calé sur leur tir, aucune pose figée. Planches à regarder : tools/shot_next_motion.gd.
const DT := 1.0 / 60.0
var fails := 0
func ck(l: String, ok: bool) -> void:
	print("  [%s] %s" % ["OK" if ok else "KO", l])
	if not ok: fails += 1

## Point le plus bas des pieds, dans le repère du modèle (m).
func _sole(a) -> float:
	var low := 99.0
	for k in a._knees:
		for mi in k.find_children("*", "MeshInstance3D", true, false):
			var t: Transform3D = a.global_transform.affine_inverse() * mi.global_transform
			var f: PackedVector3Array = mi.mesh.get_faces()
			for i in range(0, f.size(), 7):
				low = minf(low, (t * f[i]).y)
	return low

## Inclinaison de l'arme au-dessus de l'horizontale.
func _pitch(a, axis: Vector3) -> float:
	return asin(clampf((a._weapon.global_transform.basis * axis).normalized().y, -1.0, 1.0))

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	gd.dev_run = true
	gd.next_quality = 2
	var A = load("res://scripts/next/NextActor.gd")
	var root := Node3D.new()
	get_root().add_child(root)
	var names := ["guerrier", "assassin", "mage", "berserker", "rôdeur", "paladin"]
	for c in 6:
		var e := {"kind": "player", "key": "p", "cls": c, "pos": Vector2.ZERO, "hp": 1.0, "hpv": 100, "maxhp": 100, "atk_n": 0, "atk_len": 0.6, "threat": 100.0, "look": Vector2(0, 1)}
		var a = A.create(e)
		root.add_child(a)
		for i in 60: a.apply(e, DT)
		var low := 9.0
		var still := 9.0
		for n in 3:
			a._combo = n
			e.atk_n += 1
			var prev := Vector3.INF
			for i in 36:
				a.apply(e, DT)
				if i % 2 == 0:
					low = minf(low, _sole(a))
				# Entre l'impact et le retour (25 à 60 % du geste), le buste et l'arme vivent encore.
				if i in [16, 21]:
					var h: Vector3 = a._weapon.global_transform * Vector3(0, 0, 0.5) if c != 4 else a._hand_l.global_transform * Vector3(0, 0.4, 0)
					if prev != Vector3.INF:
						still = minf(still, h.distance_to(prev))
					prev = h
			for i in 30: a.apply(e, DT)
		ck("%s : pieds au sol pendant les coups (%.3f m)" % [names[c], low], low > -0.05)
		ck("%s : aucune pose figée après l'impact (%.3f m)" % [names[c], still], still > 0.02)
		var lo := 9.0
		var hi := -9.0
		for i in 120:
			e.pos += Vector2(0, 210.0 * DT)
			a.apply(e, DT)
			if i > 50 and c != 4:
				var p := _pitch(a, Vector3.UP if c == 2 else Vector3.BACK)
				lo = minf(lo, p)
				hi = maxf(hi, p)
		if c != 4:
			ck("%s : arme tenue en courant (balayage %.2f rad)" % [names[c], hi - lo], hi - lo < 0.75)
		if c == 2:
			ck("mage : bâton droit en courant (%.2f)" % lo, lo > 1.0)
		a.free()
	# Monstres : le geste part quand la simulation tire (fin de la préparation), ni avant ni longtemps après.
	for t in 8:
		var e := {"kind": "enemy", "key": "e", "type": t, "pos": Vector2.ZERO, "hp": 1.0, "hpv": 50, "maxhp": 50, "look": Vector2(0, 1)}
		var a = A.create(e)
		root.add_child(a)
		for i in 60: a.apply(e, DT)
		var wind := 0.6
		var at := -1.0
		var low := 9.0
		for i in 90:
			e.tele = i * DT < wind
			e.attacking = i * DT < wind + 0.15
			a.apply(e, DT)
			low = minf(low, _sole(a))
			if at < 0.0 and a._struck:
				at = i * DT
		ck("monstre %d : frappe à la fin de la préparation (%.2f s pour %.2f)" % [t, at, wind], at >= wind - 0.02 and at <= wind + 0.12)
		if not a._knees.is_empty():
			ck("monstre %d : pieds au sol (%.3f m)" % [t, low], low > -0.05)
		a.free()
	for w in [0, 2, 3]:
		var e := {"kind": "boss", "key": "b", "world": w, "hp": 1.0, "hpv": 100, "pos": Vector2.ZERO, "act": "", "act_n": 0, "act_dir": Vector2(0, 1)}
		var a = A.create(e)
		root.add_child(a)
		a.apply(e, DT)
		var rest := _sole(a)
		var low := 9.0
		for act in ["spread", "ring", "charge", "dash", "summon", "sig"]:
			e.act = act
			e.act_n += 1
			for i in 110:
				a.apply(e, DT)
				if i % 5 == 0:
					low = minf(low, _sole(a))
		ck("boss %d : pieds au sol (%.3f m, repos %.3f)" % [w, low, rest], low > minf(rest, 0.0) - 0.12)
		a.free()
	# L'arme d'un boss vise sa cible à l'instant du tir : bâton (axe Y de la main) et trident (axe Z) couchés vers l'avant.
	for q in [[1, "spread", Vector3.UP], [2, "spread", Vector3.BACK], [2, "charge", Vector3.BACK]]:
		var e := {"kind": "boss", "key": "b", "world": q[0], "hp": 1.0, "hpv": 100, "pos": Vector2.ZERO, "look": Vector2(0, 1), "act": "", "act_n": 0, "act_dir": Vector2(0, 1)}
		var a = A.create(e)
		root.add_child(a)
		for i in 60: a.apply(e, DT)
		e.act = q[1]
		e.act_n = 1
		for i in 90:
			a.apply(e, DT)
			if a._act_t >= float(a._move.hit) + 0.04:
				break
		var d: Vector3 = (a._weapon.global_transform.basis * (q[2] as Vector3)).normalized()
		ck("boss %d, %s : arme pointée vers la cible (avant %.2f, haut %.2f)" % [q[0], q[1], d.z, d.y], d.z > 0.7)
		a.free()
	print("FAILS: ", fails)
	quit()
