extends SceneTree
## Test P2 (profondeur mécanique des finals) : garde télégraphiée + phase de désespoir.
## Invariants SÛRS : la garde RÉDUIT les dégâts sans jamais les annuler (boss toujours tuable,
## aucun softlock) ; elle ne concerne que les finals ; le désespoir coupe la garde sous 15 % PV.
var _fails := 0

func _initialize() -> void:
	await process_frame
	var scene := load("res://scenes/enemies/Boss.tscn")
	print("=== TEST profondeur mécanique boss finaux (P2) ===")

	# --- Boss FINAL (Ombre, monde 7) : garde active ---
	var b = _spawn(scene, 6)
	_check("boss final : _has_guard() vrai", b._has_guard())
	_check("GUARD_DR > 0 (dégâts jamais nuls)", b.GUARD_DR > 0.0 and b.GUARD_DR < 1.0)
	b.phase = 2
	# Dégâts pendant une OUVERTURE (garde OFF).
	b._set_guard(false)
	var h0: int = b.health
	b.take_damage(200, Vector2.ZERO)
	var loss_open: int = h0 - b.health
	# Dégâts pendant la GARDE.
	b._set_guard(true)
	_check("garde ON -> _guarding vrai", b._guarding)
	var h1: int = b.health
	b.take_damage(200, Vector2.ZERO)
	var loss_guard: int = h1 - b.health
	_check("garde : dégâts RÉDUITS (%d < %d)" % [loss_guard, loss_open], loss_guard < loss_open)
	_check("garde : dégâts JAMAIS nuls (%d > 0)" % loss_guard, loss_guard > 0)
	b.free()

	# --- Boss NON final (Gobelin, monde 1) : pas de garde ---
	var g = _spawn(scene, 0)
	_check("boss début : _has_guard() faux", not g._has_guard())
	g.phase = 2
	g._update_guard(2.0)              # ne doit PAS enclencher de garde
	_check("boss début : jamais en garde", not g._guarding)
	var gh: int = g.health
	g.take_damage(100, Vector2.ZERO)
	_check("boss début : dégâts pleins (100)", gh - g.health == 100)
	g.free()

	# --- Désespoir (final) : sous 15 % PV -> garde coupée, flag actif ---
	var d = _spawn(scene, 6)
	d.phase = 3
	d._set_guard(true)
	d.health = int(d.max_health * 0.1)   # sous le seuil 15 %
	d.take_damage(1, Vector2.ZERO)
	_check("désespoir : _desperate vrai sous 15 % PV", d._desperate)
	_check("désespoir : garde désactivée (DPS pur)", not d._guarding)
	d.free()

	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()

func _spawn(scene, wi: int):
	var b = scene.instantiate()
	b.world_idx = wi
	get_root().add_child(b)
	# _ready -> _configure_type (max_health). On force l'état de combat.
	b.active = true
	b._in_intro = false
	b.health = b.max_health
	return b

func _check(label: String, ok: bool) -> void:
	if ok:
		print("  [OK]  %s" % label)
	else:
		print("  [FAIL] %s" % label)
		_fails += 1
