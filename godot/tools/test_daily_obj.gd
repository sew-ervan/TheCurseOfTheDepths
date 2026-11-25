extends SceneTree
func _initialize() -> void:
	var gd = get_root().get_node_or_null("GameData")
	var log := []
	var fired := {"v": false, "reward": 0}
	gd.daily_objective_done.connect(func(r): fired.v = true; fired.reward = r)
	gd.load_daily_catalog()
	gd.daily_mode = true
	gd.reset_run_stats()
	gd.reset_daily_objective()
	var gold0 = gd.meta_gold
	log.append("catalogue=%d jours" % gd.daily_days)
	var st = gd.daily_obj_state()
	log.append("objectif: type=%s cible=%s recompense=%s" % [str(st.get("type")), str(st.get("target")), str(st.get("reward"))])
	var t = String(st.get("type"))
	var tgt = int(st.get("target"))
	match t:
		"rooms", "kills", "gold":
			gd.stat_add(t, tgt)                      # atteint le seuil
		"reach_world":
			gd.loop_count = tgt - 1                   # current_world()+1 == tgt
			gd.register_world_reached(tgt - 1)
		"boss", "boss_no_dmg":
			gd.register_boss_beaten(0, true)          # boss vaincu sans dégât
	var st2 = gd.daily_obj_state()
	log.append("après événement: cur=%d done=%s signal=%s or=+%d" % [
		int(st2.get("cur")), st2.get("done"), fired.v, gd.meta_gold - gold0])
	log.append("[VERDICT] objectif validé = %s" % (bool(st2.get("done")) and fired.v))
	gd.daily_mode = false
	for l in log: print(l)
	quit()
