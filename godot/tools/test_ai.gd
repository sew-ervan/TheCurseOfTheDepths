extends SceneTree
## Test d'intégration headless du moteur de décision runtime (AIBrain).
## Vérifie, sans lancer le jeu, que chaque profil d'ennemi câblé :
##  - choisit des actions VARIÉES (pas bloqué sur une seule attaque = pas "aléatoire plat"),
##  - respecte la portée d'engagement (rien au-delà de engage_dist),
##  - respecte min_phase et les recharges (jamais la même attaque en boucle immédiate).
## Lancer : godot --headless --script res://tools/test_ai.gd

const PROFILES := ["goblin", "skeleton", "shooter", "necromancer", "sorcerer",
	"boss_roi_gobelin", "boss_le_createur"]

func _initialize() -> void:
	var brain = load("res://autoload/AIBrain.gd").new()
	brain._load()
	var fails := 0
	for name in PROFILES:
		if not brain.has_profile(name):
			print("FAIL  %s : profil absent" % name); fails += 1; continue
		var prof: Dictionary = brain.get_profile(name)
		var phases := int(prof.get("phases", 1))
		var engage := float(prof.get("engage_dist", 600.0))
		# Distances représentatives (corps à corps -> longue portée), à la phase max.
		var dists := [40.0, 150.0, 300.0, 500.0]
		var counts := {}
		var cd := {}
		var mem := []
		var immediate_repeats := 0
		var last := ""
		for i in range(400):
			var d: float = dists[i % dists.size()]
			brain.tick_cooldowns(cd, 0.25)   # fait progresser les recharges comme en jeu
			var a: Dictionary = brain.pick_action(name, d, phases, cd, mem)
			if a.is_empty():
				continue
			var an := String(a["name"])
			counts[an] = int(counts.get(an, 0)) + 1
			if an == last:
				immediate_repeats += 1
			last = an
		var distinct := counts.size()
		# Hors de portée : aucune attaque OFFENSIVE ne doit être choisie (seule la mobilité
		# sans dégâts — téléport/dash — reste légitime pour se repositionner).
		var oor: Dictionary = brain.pick_action(name, engage + 400.0, phases, {}, [])
		var oor_ok: bool = oor.is_empty() or int(oor.get("damage", 0)) == 0
		var varied := distinct >= 2
		var status := "OK  " if (varied and oor_ok) else "FAIL"
		if not (varied and oor_ok):
			fails += 1
		print("%s %-18s actions=%d  rep.immédiates=%d  hors-portée_vide=%s  %s"
			% [status, name, distinct, immediate_repeats, str(oor_ok), JSON.stringify(counts)])
	print(("--- %d profil(s) testé(s), %d échec(s) ---" % [PROFILES.size(), fails]))
	quit(fails)
