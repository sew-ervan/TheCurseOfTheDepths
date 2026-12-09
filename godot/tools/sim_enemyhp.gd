extends SceneTree
## SIM P5 — TTK des monstres ORDINAIRES par monde. Lit les VRAIS PV (Enemy._configure_type,
## MEDIUM) et calcule le TTK = PV / DPS, au DPS médian de base et équipé (le joueur monte en
## puissance avec la profondeur). Objectif : monstres ni one-shot, ni éponges.
## NB : estimation (PV / DPS), pas un combat joué.
const DPS_MED := 78.0
const GEAR_BY_WORLD := [1.1, 1.3, 1.6, 1.9, 2.2, 2.6, 3.0]
const TYPES := {"WALKER": 0, "CHASER": 1, "SHOOTER": 2, "SLIME": 4, "NECRO": 6, "SORCERER": 7}

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	gd.difficulty = gd.Difficulty.MEDIUM
	var scene := load("res://scenes/enemies/Enemy.tscn")
	print("=== SIM TTK monstres ordinaires (PV réels, MEDIUM) — TTK équipé ===")
	print("%-9s %8s %8s %8s" % ["Type", "Monde1", "Monde4", "Monde7"])
	for tn in TYPES.keys():
		var line := "%-9s" % tn
		for w in [0, 3, 6]:
			gd.loop_count = w
			var e = scene.instantiate()
			e.enemy_type = TYPES[tn]
			get_root().add_child(e)
			await process_frame
			var hp: int = e.max_health
			var ttk: float = hp / (DPS_MED * GEAR_BY_WORLD[w])
			line += " %6d/%.1fs" % [hp, ttk]
			e.queue_free()
			await process_frame
		print(line)
	print("\nNB : PV / (DPS médian × équipement du stade). Estimation, pas un combat joué.")
	quit()
