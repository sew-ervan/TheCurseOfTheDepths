extends SceneTree
## Test polish RELIQUES : (1) random_relic(owned) évite les doublons morts des reliques à effet
## binaire ; (2) l'Œil Multiple (multishot) est désormais CUMULABLE (+2 projectiles par exemplaire).
var _fails := 0

func _initialize() -> void:
	await process_frame
	var gd = get_root().get_node("GameData")
	gd.language = gd.Language.FR
	print("=== TEST polish reliques ===")

	# --- (1) random_relic(owned) : pas de doublon d'une relique binaire déjà possédée ---
	var uniques: Array = gd.RELIC_UNIQUE
	_check("RELIC_UNIQUE = lifesteal/regen/greed", uniques.has("lifesteal") and uniques.has("regen") and uniques.has("greed"))

	# Possède lifesteal : 400 tirages ne doivent JAMAIS re-donner lifesteal.
	var saw_ls := false
	for i in 400:
		if gd.random_relic(["lifesteal"]) == "lifesteal":
			saw_ls = true
			break
	_check("ne re-donne pas une relique binaire possédée (lifesteal)", not saw_ls)

	# Possède les 3 uniques : les tirages ne donnent que des reliques CUMULABLES (jamais une unique).
	var owned_all_uniques := ["lifesteal", "regen", "greed"]
	var saw_unique := false
	for i in 400:
		if gd.random_relic(owned_all_uniques) in uniques:
			saw_unique = true
			break
	_check("avec tous les uniques possédés : n'en re-donne aucun", not saw_unique)

	# Repli : possède TOUT -> renvoie quand même une relique valide (pas de plantage / vide).
	var owned_all: Array = gd.RELICS.duplicate()
	var fb = gd.random_relic(owned_all)
	_check("repli si tout possédé : relique valide", fb in gd.RELICS)

	# Sans argument : comportement historique (relique valide).
	_check("random_relic() sans arg reste valide", gd.random_relic() in gd.RELICS)

	# Une relique cumulable (ex. damage) peut toujours ressortir même si possédée.
	var saw_dmg := false
	for i in 400:
		if gd.random_relic(["damage", "lifesteal"]) == "damage":
			saw_dmg = true
			break
	_check("une relique cumulable possédée peut ressortir (damage)", saw_dmg)

	# --- (2) multishot cumulable : +2 projectiles par exemplaire (comptage réel) ---
	var p = load("res://scenes/Player.tscn").instantiate()
	get_root().add_child(p)
	var par := Node2D.new()
	get_root().add_child(par)
	p.projectile_parent = par
	p.player_class = gd.PlayerClass.MAGE
	p._class_ranged = true
	p.has_ranged = true
	p.set_weapon_type(0)              # BASIC
	p.crit_chance = 0
	var fire := func(copies: int) -> int:
		for c in par.get_children():
			par.remove_child(c)
			c.free()                 # libération IMMÉDIATE (queue_free est différé -> fausserait le compte)
		p.relics = []
		for _i in copies:
			p.relics.append("multishot")
		p._shoot_t = 0.0
		p._mage_charge = 0
		p.shoot(p.global_position + Vector2(100, 0))
		return par.get_child_count()
	var n0 = fire.call(0)
	var n1 = fire.call(1)
	var n2 = fire.call(2)
	_check("multishot 0 -> 1 exemplaire : +2 projectiles (%d -> %d)" % [n0, n1], n1 == n0 + 2)
	_check("multishot cumulable : 2e exemplaire encore +2 (%d -> %d)" % [n1, n2], n2 == n1 + 2)
	par.free()

	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()

func _check(label: String, ok: bool) -> void:
	if ok:
		print("  [OK]  %s" % label)
	else:
		print("  [FAIL] %s" % label)
		_fails += 1
