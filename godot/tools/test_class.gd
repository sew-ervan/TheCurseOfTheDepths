extends SceneTree
## Passifs de classe : Rage (Berserker), Frappe de l'ombre (Assassin), Garde (Guerrier).
## Les dégâts infligés par les deux premiers sont couverts par test_passives.gd.
## Lancer : godot --headless --path . --script res://tools/test_class.gd  -> « FAILS: 0 »

var fails := 0

func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL " + what)

## PV perdus sur un coup de `dmg`, sans invincibilité, armure ni bouclier.
func _hit(p, cls: int, hp: int, dmg: int) -> int:
	p.player_class = cls
	p.max_health = 100
	p.health = hp
	p.armor = 0
	p._invincible_t = 0.0
	p._shield_t = 0.0
	p.is_attacking = false
	p.take_damage(dmg, Vector2.ZERO)
	return hp - p.health

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	var p = load("res://scenes/Player.tscn").instantiate()
	get_root().add_child(p)

	# Berserker : +0 % à PV pleins, +45 % à 10 % de PV. Les autres classes n'ont pas ce bonus.
	p.player_class = gd.PlayerClass.BERSERKER
	p.max_health = 100
	p.health = 100
	var full: float = p.class_atk_mult()
	p.health = 10
	var low: float = p.class_atk_mult()
	print("[Rage] PV pleins x%.2f | 10 %% de PV x%.2f" % [full, low])
	_check(is_equal_approx(full, 1.0), "Rage active à PV pleins : %.2f" % full)
	_check(is_equal_approx(low, 1.45), "Rage à 10 %% de PV : %.2f au lieu de 1.45" % low)
	p.player_class = gd.PlayerClass.KNIGHT
	_check(is_equal_approx(p.class_atk_mult(), 1.0), "le Guerrier profite de la Rage")

	# Assassin : la frappe préparée ne sert qu'une fois.
	p.player_class = gd.PlayerClass.ASSASSIN
	p._shadow_ready = true
	var s1: bool = p.consume_shadow_strike()
	var s2: bool = p.consume_shadow_strike()
	print("[Ombre] 1er=%s 2e=%s" % [s1, s2])
	_check(s1 and not s2, "Frappe de l'ombre : %s puis %s au lieu de true puis false" % [s1, s2])

	# Guerrier : 35 % de dégâts en moins sous 40 % de PV, rien au-dessus ni pour une autre classe.
	var high := _hit(p, gd.PlayerClass.KNIGHT, 100, 20)
	var guarded := _hit(p, gd.PlayerClass.KNIGHT, 39, 20)
	var edge := _hit(p, gd.PlayerClass.KNIGHT, 40, 20)
	var other := _hit(p, gd.PlayerClass.MAGE, 39, 20)
	print("[Garde] coup de 20 : 100 PV -%d | 40 PV -%d | 39 PV -%d | Mage 39 PV -%d" % [high, edge, guarded, other])
	_check(high == 20 and edge == 20, "Garde active au-dessus du seuil : %d et %d" % [high, edge])
	_check(guarded == 13, "Garde : -%d au lieu de -13" % guarded)
	_check(other == 20, "le Mage profite de la Garde : -%d" % other)

	p.free()
	print("FAILS: %d" % fails)
	quit(fails)
