extends SceneTree
## Séparation des DONNÉES joueur en coop (section 2, priorité critique) : deux joueurs de MÊME
## classe mais à méta-progression DIFFÉRENTE obtiennent des stats distinctes — l'hôte n'applique
## plus sa propre méta à tous. Vérifie la lecture par-peer des mstats transmis.
var _fails := 0

func _initialize() -> void:
	await process_frame
	var GameData = get_root().get_node("GameData")
	var NetManager = get_root().get_node("NetManager")
	print("=== TEST séparation stats coop (mstats par-peer) ===")

	GameData.selected_class = GameData.PlayerClass.KNIGHT   # base PV 185
	NetManager.active = true
	# Deux pairs, MÊME classe (Chevalier), méta DIFFÉRENTE.
	NetManager.peers = {
		2: {"class": GameData.PlayerClass.KNIGHT, "mstats": {"h": 50, "d": 10, "a": 5, "s": 20, "c": 1}},
		3: {"class": GameData.PlayerClass.KNIGHT, "mstats": {"h": 0, "d": 0, "a": 0, "s": 0, "c": 0}},
	}

	var scene := load("res://scenes/Player.tscn") as PackedScene
	var p2 = scene.instantiate(); p2.set("_coop", true); p2.set("_net_id", 2); p2.call("_apply_class_stats")
	var p3 = scene.instantiate(); p3.set("_coop", true); p3.set("_net_id", 3); p3.call("_apply_class_stats")

	_check("joueur 2 : PV = 185 + 50 (sa méta)", int(p2.max_health) == 235)
	_check("joueur 3 : PV = 185 + 0 (sa méta)", int(p3.max_health) == 185)
	_check("même classe, PV DIFFÉRENTS (pas de fuite méta)", p2.max_health != p3.max_health)
	_check("joueur 2 : dégâts incluent +10", int(p2.damage) == 22 + 10)
	_check("joueur 3 : dégâts de base (22)", int(p3.damage) == 22)
	_check("joueur 2 : crit +10 (déblocage perso)", int(p2.crit_chance) == 5 + 10)
	_check("joueur 3 : crit de base (5, pas le déblocage de l'autre)", int(p3.crit_chance) == 5)
	_check("joueur 2 : armure +5 / vitesse +20", int(p2.max_armor) == 15 + 5 and int(p2.speed) == 165 + 20)

	# Anti-triche : des mstats forgés (énormes) sont bornés côté serveur.
	var clamped = NetManager.call("_clamp_mstats", {"h": 999999, "d": -5, "c": 1})
	_check("mstats bornés (h<=5000, d>=0)", int(clamped["h"]) == 5000 and int(clamped["d"]) == 0)

	p2.free(); p3.free()
	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()

func _check(label: String, ok: bool) -> void:
	print(("  [OK]  " if ok else "  [FAIL] ") + label)
	if not ok: _fails += 1
