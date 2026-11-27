extends SceneTree
## Test du SYSTÈME DE MORT solo (Priorité 6) : un joueur mort ne peut PLUS jouer.
## Vérifie le blocage au niveau LOGIQUE (pas qu'un visuel) : état is_dead, signal died émis
## UNE seule fois, plus d'attaque / tir / dégâts subis, _physics_process figé.
var _fails := 0
var _died_count := 0

func _initialize() -> void:
	await process_frame
	print("=== TEST système de mort (solo) ===")
	var p = load("res://scenes/Player.tscn").instantiate()
	get_root().add_child(p)
	await process_frame
	p.died.connect(func(): _died_count += 1)

	# Vivant au départ.
	p.max_health = 100
	p.health = 10
	p._invincible_t = 0.0
	p._revive_ready = false
	p.is_dead = false
	_check("vivant au départ (is_dead=false)", not p.is_dead)

	# Coup LÉTAL -> mort.
	p.take_damage(999, Vector2.ZERO)
	_check("coup létal -> is_dead=true", p.is_dead)
	_check("signal 'died' émis exactement une fois", _died_count == 1)
	await process_frame   # la désactivation de collision est différée (set_deferred, sûr hors physique)
	_check("collision du corps désactivée", (not p.has_node("Collision")) or p.get_node("Collision").disabled)

	# Un mort ne peut plus attaquer.
	p.is_attacking = false
	p._attack_t = 0.0
	p.attack(p.global_position + Vector2(100, 0))
	_check("attaque bloquée après la mort", not p.is_attacking)

	# Un mort ne subit plus de dégâts ET ne re-déclenche pas la mort.
	p.health = 0
	p.take_damage(999, Vector2.ZERO)
	_check("plus de dégâts subis après la mort (pas de re-déclenchement)", _died_count == 1)

	# _physics_process figé (vélocité nulle, pas de plantée) même si on injecte une vélocité.
	p.velocity = Vector2(500, 0)
	p._physics_process(0.016)
	_check("déplacement figé après la mort (vélocité remise à zéro)", p.velocity == Vector2.ZERO)

	p.queue_free()
	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()

func _check(label: String, ok: bool) -> void:
	if ok:
		print("  [OK]  %s" % label)
	else:
		print("  [FAIL] %s" % label)
		_fails += 1
