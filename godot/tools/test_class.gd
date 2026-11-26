extends SceneTree
func _initialize() -> void:
	var gd = get_root().get_node_or_null("GameData")
	var p = load("res://scenes/Player.tscn").instantiate()
	get_root().add_child(p)
	# Berserker Rage : mult à PV pleins vs PV bas.
	p.player_class = gd.PlayerClass.BERSERKER
	p.max_health = 100; p.health = 100
	var full = p.class_atk_mult()
	p.health = 10
	var low = p.class_atk_mult()
	print("[Berserker Rage] PV plein mult=%.2f | PV bas mult=%.2f (attendu ~1.0 et ~1.45)" % [full, low])
	# Assassin Frappe de l'ombre.
	p.player_class = gd.PlayerClass.ASSASSIN
	p._shadow_ready = true
	var s1 = p.consume_shadow_strike()
	var s2 = p.consume_shadow_strike()
	print("[Assassin Ombre] 1er=%s 2e=%s (attendu true puis false)" % [s1, s2])
	# Knight : class présent (le dégât réduit se vérifie en combat).
	print("[VERDICT] passifs OK = %s" % (full < 1.05 and low > 1.3 and s1 and not s2))
	quit()
