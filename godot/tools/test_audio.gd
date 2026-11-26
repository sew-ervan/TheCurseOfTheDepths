extends SceneTree
## Vérifie l'intégration audio : tous les nouveaux SFX sont chargés (clé présente + flux non nul),
## et le mapping d'identité sonore par classe renvoie le bon son (mêlée / tir).
func _initialize() -> void:
	var gd = get_root().get_node_or_null("GameData")
	var fails := 0
	var expected := ["sfx_melee_heavy", "sfx_slash_light", "sfx_arrow", "sfx_magic", "sfx_holy",
		"sfx_rage", "sfx_shadow", "sfx_shield", "sfx_impact_light", "sfx_impact_heavy",
		"sfx_crit", "sfx_hit_boss", "sfx_kill"]
	for k in expected:
		if not gd.SFX.has(k) or gd.SFX[k] == null:
			print("  !! SFX manquant : %s" % k); fails += 1
	print("[Chargement] %d/%d nouveaux SFX présents et non nuls" % [expected.size() - fails, expected.size()])

	# Mapping identité par classe.
	var p = load("res://scenes/Player.tscn").instantiate()
	get_root().add_child(p)
	var cases := {
		gd.PlayerClass.ASSASSIN: ["sfx_slash_light", "sfx_shoot"],
		gd.PlayerClass.KNIGHT: ["sfx_melee_heavy", "sfx_shoot"],
		gd.PlayerClass.BERSERKER: ["sfx_melee_heavy", "sfx_shoot"],
		gd.PlayerClass.MAGE: ["attack", "sfx_magic"],
		gd.PlayerClass.RANGER: ["attack", "sfx_arrow"],
		gd.PlayerClass.PALADIN: ["sfx_melee_heavy", "sfx_shoot"],
	}
	for cls in cases:
		p.player_class = cls
		var m: String = p._melee_sfx()
		var s: String = p._shoot_sfx()
		var ok: bool = m == cases[cls][0] and s == cases[cls][1]
		print("[Classe %d] mêlée=%s tir=%s -> %s" % [cls, m, s, ok])
		if not ok: fails += 1

	print("---------------------------------------------")
	print("FAILS: %d" % fails)
	quit()
