extends SceneTree
## Phase 3 — UI du forgeron : construction, catégories, cartes, états de boutons, fermeture.
## ⚠️ meta.cfg réel sauvegardé/restauré par le shell. N'effectue aucun achat (pas de save).
var _fails := 0
var gd
var hub

func _initialize() -> void:
	await process_frame
	print("=== TEST UI forgeron ===")
	gd = get_root().get_node_or_null("GameData")
	if gd == null:
		_fail("GameData introuvable"); _done(); return
	gd.meta_gold = 500; gd.meta_shards = 10; gd.forge_tier = 1
	for wt in gd.WEAPON_IDS:
		gd.weapon_mastery[wt] = 0; gd.weapon_rune[wt] = ""
	hub = load("res://scenes/Hub.tscn").instantiate()
	get_root().add_child(hub)
	await process_frame
	await process_frame
	hub.call("_open_forge")
	await process_frame
	await process_frame
	# Structure.
	_check("couche forgeron créée", hub._forge_layer != null)
	_check("6 boutons de catégorie", hub._forge_cat_btns.size() == 6)
	_check("arbre en pause", paused)
	# Catégorie Armes (0) : 5 cartes d'arme.
	hub.call("_forge_select_cat", 0)
	await process_frame
	_check("Armes : 5 cartes", _count_cards() == 5)
	_check("Armes : boutons actifs (or+éclats ok)", _enabled_btns() == 5)
	# Ressources à zéro -> boutons désactivés (état « insuffisant »).
	gd.meta_gold = 0; gd.meta_shards = 0
	hub.call("_forge_select_cat", 0)
	await process_frame
	_check("Armes sans ressources : 0 bouton actif", _enabled_btns() == 0)
	# Reforge verrouillée au tier 0.
	gd.meta_gold = 500; gd.meta_shards = 10; gd.forge_tier = 0
	hub.call("_forge_select_cat", 1)
	await process_frame
	_check("Reforge tier 0 : aucune carte (note de verrou)", _count_cards() == 0)
	gd.forge_tier = 1
	hub.call("_forge_select_cat", 1)
	await process_frame
	_check("Reforge tier 1 : 5 cartes", _count_cards() == 5)
	# Forge (paliers) : au moins une carte.
	hub.call("_forge_select_cat", 5)
	await process_frame
	_check("Forge : >= 1 carte", _count_cards() >= 1)
	# Déblocages : autant de cartes que l'arbre.
	hub.call("_forge_select_cat", 4)
	await process_frame
	_check("Déblocages : cartes == arbre", _count_cards() == gd.UNLOCK_ORDER.size())
	# Changement de catégorie cyclique.
	hub.call("_forge_cycle_cat", 1)
	await process_frame
	_check("cycle catégorie : index bougé", hub._forge_cat == 5)
	# Fermeture.
	hub.call("_close_forge")
	await process_frame
	_check("couche retirée à la fermeture", hub._forge_layer == null)
	_check("arbre dé-pausé à la fermeture", not paused)
	_done()

func _count_cards() -> int:
	var n := 0
	for c in hub._forge_content.get_children():
		if c is PanelContainer:
			n += 1
	return n

func _enabled_btns() -> int:
	var n := 0
	for c in hub._forge_content.get_children():
		if c is PanelContainer:
			var b = c.find_child("ActBtn", true, false)
			if b and not b.disabled:
				n += 1
	return n

func _check(label: String, ok: bool) -> void:
	if ok: print("  [OK]  %s" % label)
	else: _fail(label)
func _fail(label: String) -> void:
	print("  [FAIL] %s" % label); _fails += 1
func _done() -> void:
	paused = false
	print("---------------------------------------------")
	print("FAILS: %d" % _fails)
	quit()
