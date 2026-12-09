extends SceneTree
## Test de non-régression P1 — salle fantôme / blocage de salle.
## Garantit que _clamp_to_room() ramène TOUJOURS un ennemi dans sa salle propriétaire,
## même poussé à x<0 (téléport du nécromancien centrée sur un joueur au mur gauche, ou
## invocation décalée). Avant correctif : room_index_at(x<0) = -1 -> ennemi confiné dans une
## salle fantôme hors écran, inatteignable -> _count_enemies ne retombait jamais à 0.

var _fails := 0

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	gd.loop_count = 0
	var lo: float = gd.WALL_MARGIN
	var hi: float = gd.ROOM_SIZE.x - gd.WALL_MARGIN
	print("=== TEST non-régression : confinement de salle (P1) ===")
	print("  Salle solo : x ∈ [%.0f, %.0f]" % [lo, hi])

	# Chargée AU RUNTIME (pas en preload) pour que l'autoload GameData, référencé par Enemy.gd,
	# soit déjà enregistré au moment où le script s'attache (sinon « Identifier not found: GameData »).
	var scene := load("res://scenes/enemies/Enemy.tscn")
	_check("Enemy.tscn chargée", scene != null)

	# 2) Un ennemi spawné dans la salle a home_room = 0.
	var e = scene.instantiate()
	e.enemy_type = 1   # CHASER
	e.global_position = Vector2(800, 600)
	get_root().add_child(e)
	await process_frame
	_check("home_room déduit du spawn (=0 en solo)", int(e.home_room) == 0)

	# 3) Poussé hors salle (x<0 et x>mur droit), il revient DANS la salle réelle.
	for x in [-30.0, -300.0, -70.0, 1700.0, 1950.0]:
		e.global_position = Vector2(x, 600.0)
		e.call("_clamp_to_room")
		var rx: float = e.global_position.x
		_check("x=%.0f -> ramené dans la salle (x=%.0f)" % [x, rx], rx >= lo - 0.5 and rx <= hi + 0.5)

	# 4) Une invocation dont le x de naissance est négatif, mais home_room hérité = 0,
	#    est elle aussi ramenée dans la salle (pas de sbire fantôme inatteignable).
	var s = scene.instantiate()
	s.enemy_type = 1
	s.home_room = 0                 # hérité de l'invocateur (cf. _spawn_sibling)
	s.global_position = Vector2(-30, 600)   # naissance décalée hors mur gauche
	get_root().add_child(s)
	await process_frame
	_check("invocation : home_room hérité conservé (=0)", int(s.home_room) == 0)
	s.call("_clamp_to_room")
	_check("invocation ramenée dans la salle", s.global_position.x >= lo - 0.5 and s.global_position.x <= hi + 0.5)

	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()

func _check(label: String, ok: bool) -> void:
	if ok:
		print("  [OK]  %s" % label)
	else:
		print("  [FAIL] %s" % label)
		_fails += 1
