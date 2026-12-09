extends SceneTree
## SIM P2 — TTK par boss. Lit les VRAIS PV (Boss._configure_type, difficulté MEDIUM, boucle 0)
## et calcule le temps-pour-tuer à partir du DPS MESURÉ par classe (sim_balance), au niveau de
## base et avec un facteur d'équipement (reliques + forge) de fin de partie.
## NB : TTK = ESTIMATION (PV / DPS), PAS un combat joué. Sert à calibrer la table de PV.

# DPS de base MESURÉ en moteur (cf. tools/sim_balance.gd). Médiane 78.
const DPS := {"Guerrier": 58.0, "Assassin": 92.0, "Mage": 56.0, "Berserker": 78.0, "Rodeur": 82.0, "Paladin": 54.0}
const DPS_MED := 78.0
# Facteurs d'équipement plausibles au stade du boss (monde 0 ~ peu d'objets ; monde 6 ~ très équipé).
const GEAR_BY_WORLD := [1.1, 1.3, 1.6, 1.9, 2.2, 2.6, 3.0]

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	gd.difficulty = gd.Difficulty.MEDIUM
	gd.loop_count = 0
	var scene := load("res://scenes/enemies/Boss.tscn")
	print("=== SIM TTK boss (PV réels, difficulté MEDIUM, boucle 0) ===")
	print("%-22s %6s %7s %9s %10s" % ["Boss (monde)", "PV", "gear×", "TTK méd.", "TTK éq.méd."])
	for wi in range(7):
		var b = scene.instantiate()
		b.world_idx = wi
		get_root().add_child(b)
		await process_frame
		var hp: int = b.max_health
		var gear: float = GEAR_BY_WORLD[wi]
		var ttk_base: float = hp / DPS_MED
		var ttk_gear: float = hp / (DPS_MED * gear)
		print("%-22s %6d %7.1f %8.0fs %9.0fs" % [b.boss_name + " (" + str(wi + 1) + ")", hp, gear, ttk_base, ttk_gear])
		b.queue_free()
		await process_frame
	print("\n-- Boss FINAL (monde 7) par classe, équipé (×%.1f) --" % GEAR_BY_WORLD[6])
	var bf = scene.instantiate(); bf.world_idx = 6; get_root().add_child(bf); await process_frame
	var hpf: int = bf.max_health
	for n in DPS.keys():
		print("  %-10s TTK éq. = %4.0fs" % [n, hpf / (DPS[n] * GEAR_BY_WORLD[6])])
	bf.queue_free()
	print("\nNB : TTK = ESTIMATION (PV / DPS mesuré × équipement), hors esquive/mécaniques. Pas un combat joué.")
	quit()
