extends SceneTree
## Test des PRIMITIVES ajoutées pour les événements de salle en COOP (donjon partagé).
## Ne simule PAS le réseau (impossible en headless mono-poste) : valide les briques moteur
## réellement sollicitées par SharedWorld._apply_event_reward / _spawn_wave :
##   1. Enemy.dmg_scale augmente bien les dégâts (événement « Fil du rasoir »).
##   2. Player.net_add_gold crédite l'or chez le propriétaire (cache / salle dorée / marchand).
##   3. GameData.event_label renvoie un libellé pour chaque événement de récompense (bandeaux).
## La synchro réseau réelle reste à tester sur 2+ machines.
var _fails := 0

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node_or_null("GameData")
	print("=== TEST événements coop (primitives moteur) ===")

	# 1. dmg_scale : un ennemi « Fil du rasoir » frappe plus fort qu'un ennemi normal.
	var enemy_scene := load("res://scenes/enemies/Enemy.tscn")
	var base = enemy_scene.instantiate()
	base.enemy_type = 0                    # WALKER (dégâts fixes)
	get_root().add_child(base)
	await process_frame
	var base_dmg: int = base.damage

	var glass = enemy_scene.instantiate()
	glass.enemy_type = 0
	glass.dmg_scale = 1.4
	get_root().add_child(glass)
	await process_frame
	var glass_dmg: int = glass.damage
	_check("dmg_scale augmente les dégâts", glass_dmg > base_dmg)
	_check("dmg_scale ~ +40%% (%d -> %d)" % [base_dmg, glass_dmg],
		glass_dmg == maxi(1, int(base_dmg * 1.4)))
	base.queue_free(); glass.queue_free()

	# 2. net_add_gold : crédite l'or chez le propriétaire (appel local = hôte, sender 0).
	var player = load("res://scenes/Player.tscn").instantiate()
	get_root().add_child(player)
	await process_frame
	# Neutralise les multiplicateurs légitimes d'or : le joueur reçoit des reliques de départ
	# ALÉATOIRES selon la forge réelle (dont « Bourse du Gredin » +50 %) et un présage éventuel
	# -> le test échouait ~1 fois sur 3. On mesure ici le crédit réseau brut.
	player.relics.clear()
	get_root().get_node("GameData").run_omen = {}
	var g0: int = player.gold
	player.net_add_gold(30)
	_check("net_add_gold crédite l'or (+30)", player.gold == g0 + 30)
	player.net_add_gold(-999)               # valeur forgée : bornée à [0,500], aucun retrait
	_check("net_add_gold borne les valeurs négatives", player.gold == g0 + 30)
	player.queue_free()

	# 3. Chaque événement de récompense coop a un libellé (bandeau de feedback lisible).
	for ev in ["blessing", "bargain", "gilded", "cache", "merchant", "glass"]:
		_check("libellé présent pour « %s »" % ev, gd.event_label(ev) != "")

	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()

func _check(label: String, ok: bool) -> void:
	if ok:
		print("  [OK]  %s" % label)
	else:
		print("  [FAIL] %s" % label)
		_fails += 1
