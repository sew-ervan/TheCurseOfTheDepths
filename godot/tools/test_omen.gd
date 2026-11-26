extends SceneTree
func _initialize() -> void:
	var gd = get_root().get_node_or_null("GameData")
	gd.daily_mode = false; gd.nightmare_mode = false
	gd.loop_count = 0
	# Force « Nuée vorace » (elites + gold)
	gd.run_omen = gd.OMENS[0]
	print("[omen] %s" % gd.omen_text())
	print("  bane dans active_ng_mods: %s (has_ng_mod elites=%s)" % [gd.active_ng_mods(), gd.has_ng_mod("elites")])
	print("  gold x%.2f  dmg x%.2f  speed x%.2f  start_relic=%s" % [gd.omen_gold_mult(), gd.omen_dmg_mult(), gd.omen_speed_mult(), gd.omen_start_relic()])
	gd.run_omen = gd.OMENS[1]  # Chair coriace (tough + dmg)
	print("[omen] %s -> has_ng_mod tough=%s dmg x%.2f" % [gd.omen_text(), gd.has_ng_mod("tough"), gd.omen_dmg_mult()])
	print("[VERDICT] OK = %s" % (gd.has_ng_mod("tough") and gd.omen_dmg_mult() > 1.1))
	quit()
