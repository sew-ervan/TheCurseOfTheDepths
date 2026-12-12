extends SceneTree
## Moteur de décision des ennemis (AIBrain), sur TOUS les profils et à chaque phase :
##  - actions variées, aucune attaque du profil inatteignable,
##  - recharge et phase minimale respectées à chaque tirage,
##  - aucune attaque offensive hors de portée,
##  - la mémoire réduit vraiment les répétitions.
## Tirages reproductibles (graine fixe).
## Lancer : godot --headless --path . --script res://tools/test_ai.gd  -> « FAILS: 0 »

const EXPECTED := ["goblin", "skeleton", "flying_eye", "mushroom", "shooter", "necromancer", "sorcerer",
	"boss_roi_gobelin", "boss_roi_liche", "boss_reine_demoniaque", "boss_roi_golem", "boss_aetherax",
	"boss_le_createur"]
const DISTS := [40.0, 150.0, 300.0, 500.0]   # corps à corps -> longue portée
const DRAWS := 600
const REPEAT_DIST := 70.0   # chaque profil y a au moins deux attaques à portée : sinon la répétition est forcée

var fails := 0

func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL " + what)

## Taux de répétition immédiate sans recharge, avec ou sans mémoire : isole l'anti-répétition.
func _repeat_rate(brain, name: String, phase: int, use_mem: bool) -> float:
	var mem := []
	var last := ""
	var rep := 0
	for i in range(4000):
		var a: Dictionary = brain.pick_action(name, REPEAT_DIST, phase, {}, mem if use_mem else [])
		var an := String(a.get("name", ""))
		if an != "" and an == last:
			rep += 1
		last = an
	return float(rep) / 4000.0

func _initialize() -> void:
	await process_frame
	var brain = load("res://autoload/AIBrain.gd").new()
	brain._load()
	seed(34)
	for name in EXPECTED:
		if not brain.has_profile(name):
			_check(false, "%s : profil absent" % name)
			continue
		var prof: Dictionary = brain.get_profile(name)
		var phases := int(prof.get("phases", 1))
		var engage := float(prof.get("engage_dist", 600.0))
		for phase in range(1, phases + 1):
			var counts := {}
			var cd := {}
			var mem := []
			for i in range(DRAWS):
				brain.tick_cooldowns(cd, 0.25)   # les recharges avancent comme en jeu
				var before: Dictionary = cd.duplicate()
				var a: Dictionary = brain.pick_action(name, DISTS[i % DISTS.size()], phase, cd, mem)
				if a.is_empty():
					continue
				var an := String(a["name"])
				counts[an] = int(counts.get(an, 0)) + 1
				if float(before.get(an, 0.0)) > 0.0:
					_check(false, "%s phase %d : %s lancée pendant sa recharge" % [name, phase, an])
					break
				if not is_equal_approx(float(cd.get(an, 0.0)), float(a.get("cooldown", 1.0))):
					_check(false, "%s phase %d : %s ne passe pas en recharge" % [name, phase, an])
					break
			_check(counts.size() >= 2, "%s phase %d : une seule action (%s)" % [name, phase, str(counts)])
			for a in prof.get("attacks", []):
				var an := String(a["name"])
				if int(a.get("min_phase", 1)) > phase:
					_check(not counts.has(an), "%s phase %d : %s réservée à la phase %d" % [name, phase, an, int(a["min_phase"])])
				else:
					_check(counts.has(an), "%s phase %d : %s jamais choisie" % [name, phase, an])
			print("[%s] phase %d/%d %s" % [name, phase, phases, JSON.stringify(counts)])
		# Hors de portée : seule la mobilité sans dégâts (téléport, dash) reste permise.
		for i in range(60):
			var far: Dictionary = brain.pick_action(name, engage + 400.0, phases, {}, [])
			if not far.is_empty() and int(far.get("damage", 0)) > 0:
				_check(false, "%s : %s lancée hors de portée" % [name, far["name"]])
				break
		var with_mem := _repeat_rate(brain, name, phases, true)
		var without := _repeat_rate(brain, name, phases, false)
		_check(with_mem < without, "%s : la mémoire ne réduit pas les répétitions (%.2f contre %.2f)" % [name, with_mem, without])
	brain.free()
	print("FAILS: %d" % fails)
	quit(fails)
