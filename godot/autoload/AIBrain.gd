extends Node
## Moteur de décision d'IA à l'exécution (Utility-AI + mémoire court-terme).
## Consomme les profils générés HORS LIGNE par l'outil Go (tools/ai) -> assets/data/ai_profiles.json.
## Mêmes règles que le simulateur Go : score d'attaque situationnel (portée/phase/recharge),
## pénalité anti-répétition (mémoire), roulette pondérée sur les meilleures options.
## Chaque ennemi/boss a ainsi une identité comportementale et des combats variés mais équilibrés.

var _profiles := {}          # name -> Dictionary
var _loaded := false

func _ready() -> void:
	_load()

func _load() -> void:
	var path := "res://assets/data/ai_profiles.json"
	if not FileAccess.file_exists(path):
		push_warning("[AIBrain] ai_profiles.json absent")
		return
	var txt := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(txt)
	if typeof(data) != TYPE_DICTIONARY or not data.has("profiles"):
		push_warning("[AIBrain] profils illisibles")
		return
	for p in data["profiles"]:
		_profiles[p["name"]] = p
	_loaded = true

func has_profile(name: String) -> bool:
	return _profiles.has(name)

func get_profile(name: String) -> Dictionary:
	return _profiles.get(name, {})

## Score d'une attaque selon l'état (renvoie < 0 si inutilisable). Miroir de scoreAttack (Go).
func _score(a: Dictionary, dist: float, phase: int, cd: Dictionary, mem: Array) -> float:
	if int(a.get("min_phase", 1)) > phase:
		return -1.0
	if float(cd.get(a["name"], 0.0)) > 0.0:
		return -1.0
	var rmin := float(a.get("range_min", 0.0))
	var rmax := float(a.get("range_max", 9999.0))
	# Exclusion franche quand la cible est nettement hors de portée utile (>1,3x la portée
	# max). On épargne les attaques à portée "infinie" (mobilité : téléport/dash, rmax>=900)
	# pour ne pas bloquer un repositionnement.
	if rmax < 900.0 and dist > rmax * 1.3:
		return -1.0
	var fit := 1.0
	if dist < rmin:
		fit = maxf(0.1, dist / maxf(1.0, rmin))
	elif dist > rmax:
		fit = maxf(0.05, rmax / maxf(1.0, dist))
	var s := float(a.get("weight", 1.0)) * fit
	for i in range(mem.size()):
		if mem[i] == a["name"]:
			var recency := float(mem.size() - i) / float(mem.size() + 1)
			s *= 1.0 - 0.6 * recency
	return s

## Choisit une attaque : utilité + aléatoire contrôlé (roulette sur les 3 meilleures).
## Renvoie {} si aucune action disponible. `cd` (recharges) est modifié (l'attaque choisie passe en CD).
func pick_action(profile_name: String, dist: float, phase: int, cd: Dictionary, mem: Array) -> Dictionary:
	var p := get_profile(profile_name)
	if p.is_empty():
		return {}
	var opts := []
	for a in p.get("attacks", []):
		var s := _score(a, dist, phase, cd, mem)
		if s > 0.0:
			opts.append({"a": a, "s": s})
	if opts.is_empty():
		return {}
	opts.sort_custom(func(x, y): return x["s"] > y["s"])
	if opts.size() > 3:
		opts = opts.slice(0, 3)
	var total := 0.0
	for o in opts:
		total += o["s"]
	var r := randf() * total
	var chosen: Dictionary = opts[0]["a"]
	for o in opts:
		r -= o["s"]
		if r <= 0.0:
			chosen = o["a"]
			break
	# applique la recharge + met à jour la mémoire anti-répétition
	cd[chosen["name"]] = float(chosen.get("cooldown", 1.0))
	mem.append(chosen["name"])
	var mem_size := int(p.get("memory_size", 2))
	while mem.size() > mem_size:
		mem.pop_front()
	return chosen

## Décrémente les recharges (à appeler chaque frame avec delta).
func tick_cooldowns(cd: Dictionary, delta: float) -> void:
	for k in cd.keys():
		cd[k] = maxf(0.0, cd[k] - delta)
