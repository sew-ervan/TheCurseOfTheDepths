extends SceneTree
## Formes de boss (monde 4+) : vie entièrement rendue, une seule transformation par seuil même sous
## des coups énormes ou simultanés, boss réellement plus grand / rapide / fort, attaques propres,
## mort normale à la dernière forme. Vérifie aussi la métamorphose du modèle 3D.
var _fails := 0
class Dummy extends Node2D:
	var HIT_ZONE := 1
	var hits := 0
	func is_invincible() -> bool: return false
	func take_damage(_d: int, _kb: Vector2, _kind := 0, _from := 0.0) -> void: hits += 1

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	gd.dev_run = true
	gd.loop_count = 0
	var room := Node2D.new()
	get_root().add_child(room)
	var dummy := Dummy.new()
	dummy.add_to_group("players")
	dummy.global_position = Vector2(700, 500)
	room.add_child(dummy)
	var A = load("res://scripts/next/NextActor.gd")
	var r3 := Node3D.new()
	get_root().add_child(r3)
	Engine.time_scale = 4.0
	for w in 8:
		var b = load("res://scenes/enemies/Boss.tscn").instantiate()
		b.world_idx = mini(w, 6)
		b.reflection = w == 7
		b.target = dummy
		b.position = Vector2(640, 300)
		room.add_child(b)
		b.active = true
		var want: int = [1, 1, 1, 2, 2, 3, 3, 3][w]
		ck("boss %d : %d forme(s)" % [w, want], b.form_count() == want)
		if want == 1:
			b.free()
			continue
		var st := {"shifts": 0, "dead": false}
		b.phase_changed.connect(func(_p): st.shifts += 1)
		b.died.connect(func(_p): st.dead = true)
		var size0: float = b.get_bounds().size.x
		var sp0: float = b.speed
		var dm0: int = b.damage
		for f in range(2, want + 1):
			for i in 3000:
				if b.form >= f:
					break
				b._burst = 0.0
				b.take_damage(999999, Vector2.ZERO)
				b.take_damage(999999, Vector2.RIGHT)     # coups simultanés (bombe + arme, coop)
			ck("boss %d : forme %d, une seule fois" % [w, f], b.form == f and st.shifts == f - 1 and not st.dead)
			for i in 20:
				b.take_damage(999999, Vector2.ZERO)
			ck("boss %d : intouchable pendant la transformation" % w, b.form == f and not st.dead)
			for i in 200:
				await physics_frame
				if b._shift_t <= 0.0:
					break
			ck("boss %d : vie entièrement rendue (%d/%d)" % [w, b.health, b.max_health], b.health == b.max_health)
			b._form_t = 0.0
			b._expose_t = 0.0
			b._sig_t = 99.0
			for i in 90:
				await physics_frame
			ck("boss %d : attaque propre à la forme jouée" % w, b._form_t > 0.0)
		if w != 7:
			ck("boss %d : plus grand (%.0f -> %.0f px)" % [w, size0, b.get_bounds().size.x], b.get_bounds().size.x > size0 * 1.15)
		ck("boss %d : plus rapide et plus fort" % w, b.speed > sp0 and b.damage > dm0)
		for i in 3000:
			if st.dead:
				break
			b._shift_t = 0.0
			b._refill = false
			b._burst = 0.0
			b.take_damage(999999, Vector2.ZERO)
		ck("boss %d : meurt à la dernière forme" % w, st.dead and st.shifts == want - 1)
		await process_frame
		# modèle 3D
		var e := {"kind": "boss", "key": "b", "world": mini(w, 6), "reflection": w == 7, "rcls": 0, "hp": 1.0, "hpv": 100, "pos": Vector2.ZERO, "form": 1, "phase": 1}
		var a = A.create(e)
		r3.add_child(a)
		a.apply(e, 0.016)
		var n0: int = a.find_children("*", "MeshInstance3D", true, false).size()
		var s0: float = a.scale.x
		e.form = want
		e.phase = want
		for i in 160:
			a.apply(e, 0.016)
			await process_frame
		var n1: int = a.find_children("*", "MeshInstance3D", true, false).size()
		ck("boss %d : modèle 3D métamorphosé (%d -> %d pièces, x%.2f)" % [w, n0, n1, a.scale.x / s0], n1 > n0 + 5 and a.scale.x > s0 * 1.15)
		a.free()
	print("FAILS: ", _fails)
	quit()

func ck(l: String, ok: bool) -> void:
	print("  [%s] %s" % ["OK" if ok else "KO", l])
	if not ok:
		_fails += 1
