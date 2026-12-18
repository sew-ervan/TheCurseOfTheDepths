extends SceneTree
## ÉCONOMIE : or réellement produit par monde (vraies salles, vrais butins et coffres), puis nombre de
## descentes pour payer la forge, avec l'or versé UNE fois et tel qu'il l'était avant l'audit (l'or porté
## était reversé à chaque monde). Simulation : tout est vaincu et ramassé, rien n'est dépensé en descente.
func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	gd.render_mode = gd.RenderMode.OG
	gd.tutorial_seen = true
	load("res://tools/sim_profile.gd").apply(gd, 0)
	var main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await process_frame
	seed(7)
	const RUNS := 3
	var per_world: Array = []
	for wi in 7:
		var total := 0
		for r in RUNS:
			gd.start_new_run(); gd.run_omen = {}; gd.loop_count = wi
			main._start_dungeon(); await process_frame
			var w = main._current
			var p = w._player
			for rr in w._world.duplicate():
				w._load_room(Vector2i(rr.gx, rr.gy), gd.ROOM_SIZE * 0.5)
				for _i in 3:
					p.health = p.max_health
					await process_frame
					for e in w._room.get_children():
						if e.is_in_group("enemies") and not e.has_method("form_count"): e.take_damage(9999999, Vector2.ZERO)
				for pk in w._room._pickups:
					if pk.kind == "gold": total += int(pk.value)
				var g0: int = p.gold
				for c in w._room._chests: w._open_chest(c)
				total += p.gold - g0
			total += 80                        # boss : 8 pièces de 5 à 15
		per_world.append(total / RUNS)
	main._show_menu()
	await process_frame
	print("or par monde : ", per_world)
	var unl := 0
	for id in gd.UNLOCK_ORDER: unl += int(gd.UNLOCK_DEFS[id].cost)
	var lv5 := 0
	var lv10 := 0
	for k in gd.meta_upgrades:
		for l in 10:
			gd.meta_upgrades[k] = l
			lv10 += gd.upgrade_cost(k)
			if l < 5: lv5 += gd.upgrade_cost(k)
		gd.meta_upgrades[k] = 0
	print("coûts : déblocages %d, améliorations niv. 5 %d, niv. 10 %d" % [unl, lv5, lv10])
	for reach in [1, 3, 7]:
		var once := 0
		var old := 0
		for i in reach:
			once += int(per_world[i])
			old += once
		print("descente de %d monde(s) : %d or versés (avant l'audit : %d) -> déblocages en %.1f descentes (%.1f), niv. 5 en %.1f (%.1f), niv. 10 en %.1f (%.1f)" % [
			reach, once, old, float(unl) / once, float(unl) / old, float(lv5) / once, float(lv5) / old, float(lv10) / once, float(lv10) / old])
	quit()
